--!strict
-- Ground vehicles, server authority. Driver gets network ownership of the chassis (client-side arcade physics);
-- the server validates speed/position deltas, owns turret aim, firing, ammo, fuel, component damage, crush damage,
-- crew bonuses, repairs/refuel/resupply, garage spawning and Old Margaret restoration.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local PhysicsService = game:GetService("PhysicsService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Perks = require(Shared.Logic.Perks)
local MapData = require(Shared.Logic.MapData)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local Factory = require(ServerStorage.ModelFactory.Vehicles)
local Market = require(Shared.Logic.Market)
local Threat = require(Shared.Logic.VehicleThreat)

local log = Logger.new("Vehicle")
local Vehicles = {}
Vehicles.Deps = {
	"DataService",
	"EconomyService",
	"CombatService",
	"VitalsService",
	"InventoryService",
	"AmmoService",
	"NoiseService",
	"AntiExploitService",
	"WorldService",
	"InteractService",
	"ProgressionService",
}
Vehicles.Destroyed = Signal.new() -- (vehicle)
Vehicles.Spawned = Signal.new() -- (vehicle)
Vehicles.Winched = Signal.new() -- (operator, targetModel) a rooftop survivor was winched aboard
Vehicles.SupplyPrompt = Signal.new() -- (player, vehicle) E41: the Refuel / Reload prompt was used (SupplyService)

local data, economy, combat, vitals, inv, ammo, noise, anti, interact, prog: any
local folder: Folder
local nextId = 0
local rng = Random.new()

export type Vehicle = {
	uid: number,
	id: string,
	cfg: any,
	model: Model,
	chassis: BasePart,
	owner: Player?,
	hp: number,
	maxHp: number,
	comps: { [string]: { hp: number, max: number } },
	fuel: number,
	mag: number,
	reserve: number,
	shell: string,
	yaw: number,
	pitch: number,
	aimYaw: number,
	emptyWarned: number?,
	fuelWarned: boolean?, -- E31: "out of fuel" told to the crew once per empty tank
	aimPitch: number,
	nextShot: number,
	reloadUntil: number,
	loading: number?, -- E47: number of the reload in progress (nil = none)
	loadNo: number,
	stillFor: number, -- E47 parking brake: seconds an empty vehicle has been standing on the ground
	crushT: { [number]: number },
	lastPos: Vector3,
	lastT: number,
	goodCF: CFrame,
	strikes: number,
	lastUsed: number,
	throttle: number,
	steer: number,
	dead: boolean,
	seats: { Seat },
	rpm: number,
	lastVel: Vector3,
	bornAt: number, -- when it was spawned (os.clock)
	winching: boolean,
	sling: RopeConstraint?,
	slung: any?,
	-- Phase E20: infected attacks
	struck: { [any]: number }, -- attacker -> time of its last hit
	threatT: number, -- start of the current one-second damage budget
	threatSum: number,
	hinderUntil: number,
	hinderKeep: number,
}

local vehicles: { [number]: Vehicle } = {}
local freePad: () -> BasePart?
local spawnAndSeat: (Player, string, any, CFrame, string) -> (boolean, string?)
local nearPad: (Player, number) -> boolean
local nearStrip: (Player) -> boolean
local freeStrip: (any) -> CFrame?
local occupied: { [Player]: Vehicle } = {}

function Vehicles:Init(all)
	prog = all.ProgressionService
	data, economy, combat, vitals, inv, ammo, noise, anti =
		all.DataService,
		all.EconomyService,
		all.CombatService,
		all.VitalsService,
		all.InventoryService,
		all.AmmoService,
		all.NoiseService,
		all.AntiExploitService
	interact = all.InteractService
	pcall(function()
		PhysicsService:RegisterCollisionGroup("Vehicle")
		PhysicsService:RegisterCollisionGroup("Zombie")
	end)
	PhysicsService:CollisionGroupSetCollidable("Vehicle", "Zombie", false)
	folder = Instance.new("Folder")
	folder.Name = "Vehicles"
	folder.Parent = Workspace
end

local function vcfg(): any
	return Config.get("Vehicles")
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function humOf(p: Player): Humanoid?
	return p.Character and p.Character:FindFirstChildOfClass("Humanoid")
end

function Vehicles.of(player: Player): Vehicle?
	return occupied[player]
end

-- admin / test (E31): set the fuel of the vehicle you sit in to a fraction of its tank
function Vehicles.adminFuel(player: Player, frac: number): boolean
	local v = occupied[player]
	if not v then
		return false
	end
	v.fuel = v.cfg.fuel * math.clamp(frac, 0, 1)
	v.fuelWarned = if v.fuel > 0 then nil else v.fuelWarned
	return true
end

function Vehicles.all(): { [number]: Vehicle }
	return vehicles
end

local function crew(v: Vehicle): { [string]: Player }
	local out = {}
	for _, s in v.seats do
		local hum = s.Occupant
		local p = hum and Players:GetPlayerFromCharacter(hum.Parent)
		if p then
			out[s:GetAttribute("Role") :: string] = p
		end
	end
	return out
end

-- Phase E23: world access (WorldProgressionService) puts a vehicle back where it was legally, and travel unseats
Vehicles.occupiedBy = Vehicles.of

-- E47 parking brake: an empty vehicle at rest is anchored, so slopes, bumps and players can't make it creep away
local function release(v: Vehicle)
	v.stillFor = 0
	if v.chassis.Anchored then
		v.chassis.Anchored = false
	end
end

local function park(v: Vehicle, hasDriver: boolean, step: number)
	if hasDriver or v.slung or v.model:GetAttribute("Slung") then
		release(v)
		return
	end
	if v.chassis.Anchored then
		return
	end
	local d = vcfg().drive
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { v.model }
	local reach = v.cfg.size[2] * 0.25 + v.cfg.ride + 1.5
	if not Workspace:Raycast(v.chassis.Position, Vector3.new(0, -reach, 0), params) then
		v.stillFor = 0 -- still in the air
		return
	end
	local vel = v.chassis.AssemblyLinearVelocity
	if vel.Magnitude > d.parkSpeed then
		v.stillFor = 0
		v.chassis.AssemblyLinearVelocity = Vector3.new(vel.X * d.parkBrake, vel.Y, vel.Z * d.parkBrake)
		return
	end
	v.stillFor += step
	if v.stillFor >= d.parkAfter and v.chassis.CFrame.UpVector.Y > 0.5 then
		v.chassis.Anchored = true
	end
end

function Vehicles.relocate(v: Vehicle, cf: CFrame)
	if v.dead then
		return
	end
	local driver = crew(v).Driver
	pcall(function()
		v.chassis:SetNetworkOwner(nil)
	end)
	release(v)
	v.chassis.AssemblyLinearVelocity = Vector3.zero
	v.chassis.AssemblyAngularVelocity = Vector3.zero
	v.model:PivotTo(cf)
	v.goodCF = cf
	task.delay(0.5, function()
		if driver and crew(v).Driver == driver and v.chassis.Parent then
			pcall(function()
				v.chassis:SetNetworkOwner(driver)
			end)
		end
	end)
end
function Vehicles.exit(player: Player)
	local hum = humOf(player)
	if occupied[player] and hum then
		hum.Sit = false
	end
end

local function occupants(v: Vehicle): { Player }
	local out = {}
	for _, s in v.seats do
		local p = s.Occupant and Players:GetPlayerFromCharacter(s.Occupant.Parent)
		if p then
			table.insert(out, p)
		end
	end
	return out
end

local function broken(v: Vehicle, comp: string): boolean
	local c = v.comps[comp]
	return c ~= nil and c.hp <= 0
end

-- `raw` leaves out a temporary stall (the speed check must not punish a car that is still rolling)
local function mobility(v: Vehicle, raw: boolean?): number
	local e = vcfg().effects
	local m = 1
	if broken(v, "wheels") or broken(v, "tracks") then
		m *= e.mobilityBroken
	end
	if broken(v, "engine") then
		m *= e.engineBroken
	end
	if v.fuel <= 0 then
		m = 0.1
	end
	if v.cfg.class == "heli" or v.cfg.class == "plane" then
		m = math.max(m, 0.6) -- an aircraft with a dead engine still autorotates at speed
	end
	if not raw and os.clock() < v.hinderUntil then
		m *= v.hinderKeep
	end
	return m
end

local function publishFlags(v: Vehicle)
	v.model:SetAttribute("Mobility", mobility(v))
	v.model:SetAttribute("NoFuel", v.fuel <= 0)
	v.model:SetAttribute("Health", v.hp / v.maxHp)
	if v.cfg.class == "heli" or v.cfg.class == "plane" then
		v.model:SetAttribute("RotorRPM", math.floor(v.rpm * 100) / 100) -- plane: engine power available (props / jet glow)
	end
	if v.cfg.class == "heli" then
		v.model:SetAttribute("TailRotorBroken", broken(v, "tailRotor"))
	end
end

local function reloadTime(v: Vehicle): number
	local t = v.cfg.turret
	local shell = vcfg().shells[v.shell]
	local c = crew(v)
	local bonus = vcfg().crewBonus
	local mult = (shell and shell.reloadMult or 1)
		* (c.Commander and bonus.commanderReload or 1)
		* (c.Loader and bonus.loaderReload or 1)
	return t.reload * mult
end

local function startReload(v: Vehicle)
	-- E47: one reload at a time. The timer and the delayed refill can end a frame apart; a shot fired in that gap used
	-- to start a second full reload (the cannon "charged" twice).
	if v.loading or v.reserve <= 0 or v.mag >= v.cfg.turret.mag then
		return
	end
	local seconds = reloadTime(v)
	v.loadNo += 1
	local no = v.loadNo
	v.loading = no
	v.reloadUntil = os.clock() + seconds
	task.delay(seconds, function()
		if v.dead or v.loading ~= no then
			return
		end
		v.loading = nil
		local take = math.min(v.cfg.turret.mag - v.mag, v.reserve)
		v.mag += take
		v.reserve -= take
	end)
end

local function destroyVehicle(v: Vehicle, cause: string)
	if v.dead then
		return
	end
	v.dead = true
	if v.sling then
		v.sling:Destroy()
		v.sling = nil
		if v.slung then
			v.slung.model:SetAttribute("Slung", nil)
			v.slung = nil
		end
	end
	local pos = v.chassis.Position
	for _, p in occupants(v) do
		local hum = humOf(p)
		if hum then
			hum.Sit = false
		end
		vitals.damage(p, 40, pos, "explosion")
	end
	combat.area(pos, 14, 300, { weapon = "vehicle_explosion", ignoreLos = false })
	noise.emit(pos, 220, v.model)
	Net.fireAll("VehicleFx", "destroyed", pos)
	release(v)
	v.chassis:SetNetworkOwner(nil)
	for _, d in v.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = d.Color:Lerp(Color3.new(0.05, 0.05, 0.05), 0.75)
		elseif d:IsA("Seat") then
			d.Disabled = true
		end
	end
	Factory.burn(v.model)
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = 12, 10
	fire.Parent = v.chassis
	log:info("vehicle destroyed", v.id, cause)
	Vehicles.Destroyed:Fire(v)
	task.delay(25, function()
		v.model:Destroy()
	end)
	vehicles[v.uid] = nil
end

-- Damage routed to the hull: armor reduces it, a weighted component absorbs part of it.
-- `raw`: the amount already accounts for armour (Logic/VehicleThreat).
function Vehicles.damage(v: Vehicle, amount: number, cause: string, raw: boolean?)
	if v.dead or amount <= 0 then
		return
	end
	local armor = v.cfg.armor
	local pilot = v.cfg.air and crew(v).Driver
	if pilot then
		armor = math.min(0.8, armor + Perks.add(pilot, "AirArmor"))
	end
	local dmg = if raw then amount else amount * (1 - armor)
	v.hp -= dmg
	local total = 0
	local weights: { [string]: number } = {}
	for name, c in v.cfg.components do
		local w = c.weight
		if (cause == "toxic" or cause == "hazard" or cause == "dot") and name == "engine" then
			w *= 3
		elseif cause == "zombie" and (name == "wheels" or name == "tracks") then
			w *= 1.5
		end
		weights[name] = w
		total += w
	end
	local r = rng:NextNumber(0, total)
	for name, w in weights do
		r -= w
		if r <= 0 then
			local comp = v.comps[name]
			local was = comp.hp
			comp.hp = math.max(0, comp.hp - dmg * 0.6)
			if was > 0 and comp.hp <= 0 then
				for _, p in occupants(v) do
					Net.fire(p, "Notify", "veh.broken", { part = "vcomp." .. name })
				end
				if name == "ammoRack" then
					destroyVehicle(v, "ammoRack")
					return
				end
			end
			break
		end
	end
	publishFlags(v)
	if v.hp <= 0 then
		destroyVehicle(v, cause)
	end
end

local function seatPlayer(v: Vehicle, player: Player, seat: Seat): boolean
	local hum = humOf(player)
	if not hum or hum.Health <= 0 or seat.Occupant or seat.Disabled or player:GetAttribute("Downed") then
		return false
	end
	if hum.SeatPart then
		hum.Sit = false
		task.wait(0.1)
	end
	seat:Sit(hum)
	return true
end

local function onSeatChanged(v: Vehicle, seat: Seat, last: { [Seat]: Player? })
	local prev = last[seat]
	if prev then
		occupied[prev] = nil
		prev:SetAttribute("VehicleId", nil)
		prev:SetAttribute("VehicleRole", nil)
		prev:SetAttribute("VehicleSeat", nil)
		if seat:GetAttribute("Role") == "Driver" and v.chassis.Parent then
			v.throttle, v.steer = 0, 0
			v.model:SetAttribute("Braking", nil)
			pcall(function()
				v.chassis:SetNetworkOwner(nil)
			end)
		end
	end
	local hum = seat.Occupant
	local p = hum and Players:GetPlayerFromCharacter(hum.Parent)
	last[seat] = p
	if p then
		occupied[p] = v
		v.lastUsed = os.clock()
		p:SetAttribute("VehicleId", v.uid)
		p:SetAttribute("VehicleRole", seat:GetAttribute("Role"))
		p:SetAttribute("VehicleSeat", seat:GetAttribute("SeatIndex"))
		if seat:GetAttribute("Role") == "Driver" then
			release(v)
			v.lastPos, v.lastT, v.goodCF = v.chassis.Position, os.clock(), v.chassis.CFrame
			pcall(function()
				v.chassis:SetNetworkOwner(p)
			end)
		end
	end
end

local function freeBay(): BasePart?
	for _, bay in CollectionService:GetTagged("VehicleBay") do
		if bay:IsA("BasePart") then
			local clear = true
			for _, v in vehicles do
				if (v.chassis.Position - bay.Position).Magnitude < 12 then
					clear = false
				end
			end
			if clear then
				return bay
			end
		end
	end
	return nil
end

local function nearBay(player: Player, dist: number): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	for _, bay in CollectionService:GetTagged("VehicleBay") do
		if bay:IsA("BasePart") and (bay.Position - root.Position).Magnitude <= dist then
			return true
		end
	end
	return false
end

-- Standing at the Garage counter counts as being at the motor pool / helipad (vehicles are delivered to a bay).
local function nearGarage(player: Player, dist: number?): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	for _, part in CollectionService:GetTagged("Interactable") do
		if
			part:IsA("BasePart")
			and part:GetAttribute("InteractId") == "Garage"
			and (part.Position - root.Position).Magnitude <= (dist or 30)
		then
			return true
		end
	end
	return false
end

-- Phase E5 road parking: id of the lot whose terminal is within reach, a free bay there, and "is this vehicle parked"
local function lotNear(player: Player): string?
	local root = rootOf(player)
	if not root then
		return nil
	end
	for _, part in CollectionService:GetTagged("Interactable") do
		if
			part:IsA("BasePart")
			and part:GetAttribute("InteractId") == "Parking"
			and (part.Position - root.Position).Magnitude <= vcfg().parking.range
		then
			return part:GetAttribute("Lot")
		end
	end
	return nil
end

local function freeParking(lotId: string): BasePart?
	local radius = vcfg().parking.bayRadius
	for _, bay in CollectionService:GetTagged("ParkingBay") do
		if bay:IsA("BasePart") and bay:GetAttribute("Lot") == lotId then
			local clear = true
			for _, v in vehicles do
				local d = v.chassis.Position - bay.Position
				if Vector3.new(d.X, 0, d.Z).Magnitude < radius then
					clear = false
					break
				end
			end
			if clear then
				return bay
			end
		end
	end
	return nil
end

local function onParkingBay(v: Vehicle): boolean
	local radius = vcfg().parking.bayRadius
	for _, bay in CollectionService:GetTagged("ParkingBay") do
		if bay:IsA("BasePart") then
			local d = v.chassis.Position - bay.Position
			if Vector3.new(d.X, 0, d.Z).Magnitude <= radius then
				return true
			end
		end
	end
	return false
end

-- TEST FLEET (Config.Vehicles.testFleet): free test drives, Studio only unless the config says otherwise
-- takes an empty vehicle out of the world (no wreck, no blast)
function Vehicles.remove(v: Vehicle)
	if v.dead then
		return
	end
	v.dead = true
	vehicles[v.uid] = nil
	v.model:Destroy()
end

function Vehicles.testFleet(): { string }?
	local tf = vcfg().testFleet
	if tf and tf.enabled and (RunService:IsStudio() or not tf.studioOnly) then
		return tf.vehicles
	end
	return nil
end

-- spawn spot in front of the player: ground under the point, nose along the player's facing, footprint clear
local function spotInFront(player: Player, vc: any): CFrame?
	local root = rootOf(player)
	if not root then
		return nil
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, -1)
	local dist = vcfg().testFleet.distance + vc.size[3] * 0.5
	local at = root.Position + look * dist
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance, folder }
	local hit = Workspace:Raycast(at + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), params)
	if not hit then
		return nil
	end
	local base = CFrame.lookAt(hit.Position, hit.Position + look)
	local box = Vector3.new(vc.size[1] + 2, vc.size[2] + 4, vc.size[3] + 2)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { player.Character :: Instance, hit.Instance }
	for _, p in Workspace:GetPartBoundsInBox(base * CFrame.new(0, box.Y / 2 + 0.5, 0), box, overlap) do
		if p.CanCollide then
			return nil -- something in the way
		end
	end
	return base * CFrame.new(0, vc.size[2] * 0.5 + vc.ride + 1, 0)
end

-- Phase E5 paint jobs: the colour this player chose for a vehicle type (nil = factory colour)
local function paintColor(player: Player, id: string): Color3?
	local prof = data.get(player)
	local entry = prof and prof.vehiclePaint[id]
	if not entry or entry.current == "factory" then
		return nil
	end
	for _, p in vcfg().paints do
		if p.id == entry.current and p.color then
			return Color3.fromRGB(p.color[1], p.color[2], p.color[3])
		end
	end
	return nil
end

-- E64 free test: this player's vehicle in its current paint
function Vehicles.repaint(player: Player)
	for _, v in vehicles do
		if v.owner == player and not v.dead then
			Factory.paint(v.model, v.cfg, paintColor(player, v.id))
		end
	end
end

local function pads(): { BasePart }
	local out = {}
	for _, m in CollectionService:GetTagged("Helipad") do
		local p = m:IsA("Model") and m.PrimaryPart or (m:IsA("BasePart") and m or nil)
		if p then
			table.insert(out, p :: BasePart)
		end
	end
	return out
end

freePad = function(): BasePart?
	for _, p in pads() do
		local clear = true
		for _, v in vehicles do
			if (v.chassis.Position - p.Position).Magnitude < 18 then
				clear = false
			end
		end
		if clear then
			return p
		end
	end
	return nil
end

local function strip(): BasePart?
	for _, p in CollectionService:GetTagged("Runway") do
		if p:IsA("BasePart") then
			return p
		end
	end
	return nil
end

-- runway threshold slots: aircraft line up on the west end facing east (+X of the strip)
freeStrip = function(vc: any): CFrame?
	local r = strip()
	if not r then
		return nil
	end
	for slot = 0, 3 do
		local at = r.CFrame
			* CFrame.new(-r.Size.X / 2 + 60 + slot * 70, r.Size.Y / 2 + vc.size[2] * 0.25 + 1.2, 0)
		local clear = true
		for _, v in vehicles do
			if (v.chassis.Position - at.Position).Magnitude < 45 then
				clear = false
			end
		end
		if clear then
			return at * CFrame.Angles(0, -math.pi / 2, 0)
		end
	end
	return nil
end

nearStrip = function(player: Player): boolean
	local r, root = strip(), rootOf(player)
	if not r or not root then
		return false
	end
	local rel = r.CFrame:PointToObjectSpace(root.Position)
	return math.abs(rel.X) <= r.Size.X / 2 + 60 and math.abs(rel.Z) <= r.Size.Z / 2 + 120
end

nearPad = function(player: Player, dist: number): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	for _, p in pads() do
		if (p.Position - root.Position).Magnitude <= dist then
			return true
		end
	end
	return false
end

function Vehicles.spawn(id: string, cf: CFrame, owner: Player?): Vehicle?
	local cfg = vcfg().vehicles[id]
	if not cfg then
		return nil
	end
	nextId += 1
	local model = Factory.build(folder, id, cfg, cf)
	model.Name = id .. "_" .. nextId
	model:SetAttribute("VehicleUid", nextId)
	local chassis = model.PrimaryPart :: BasePart
	local comps = {}
	for name, c in cfg.components do
		comps[name] = { hp = c.hp, max = c.hp }
	end
	local seats: { Seat } = {}
	for _, d in model:GetChildren() do
		if d:IsA("Seat") then
			d.CanTouch = false -- seating only through the Enter prompt / seat swap (server)
			table.insert(seats, d)
		end
	end
	table.sort(seats, function(a, b)
		return (a:GetAttribute("SeatIndex") :: number) < (b:GetAttribute("SeatIndex") :: number)
	end)
	local v: Vehicle = {
		uid = nextId,
		id = id,
		cfg = cfg,
		model = model,
		chassis = chassis,
		owner = owner,
		hp = cfg.hp,
		maxHp = cfg.hp,
		comps = comps,
		fuel = cfg.fuel,
		mag = cfg.turret and cfg.turret.mag or 0,
		reserve = cfg.turret and cfg.turret.mag * Config.get("Vehicles").gunnery.turretReserveMags or 0,
		emptyWarned = 0,
		shell = cfg.turret and cfg.turret.shells and cfg.turret.shells[1] or "Standard",
		yaw = 0,
		pitch = 0,
		aimYaw = 0,
		aimPitch = 0,
		nextShot = 0,
		reloadUntil = 0,
		loading = nil,
		loadNo = 0,
		stillFor = 0,
		crushT = {},
		struck = {},
		threatT = 0,
		threatSum = 0,
		hinderUntil = 0,
		hinderKeep = 1,
		lastPos = chassis.Position,
		lastT = os.clock(),
		goodCF = chassis.CFrame,
		strikes = 0,
		lastUsed = os.clock(),
		throttle = 0,
		steer = 0,
		dead = false,
		seats = seats,
		rpm = 0,
		lastVel = Vector3.zero,
		bornAt = os.clock(),
		winching = false,
		sling = nil,
		slung = nil,
	}
	vehicles[nextId] = v
	local last: { [Seat]: Player? } = {}
	for _, s in seats do
		s:GetPropertyChangedSignal("Occupant"):Connect(function()
			onSeatChanged(v, s, last)
		end)
	end
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "EnterPrompt"
	pp.MaxActivationDistance, pp.RequiresLineOfSight, pp.HoldDuration =
		math.max(cfg.size[1], cfg.size[3]) * 0.5 + 6, false, 0.2
	pp.Parent = chassis
	chassis:SetAttribute("LocKey", cfg.nameKey)
	chassis:SetAttribute("ActionKey", "veh.enter")
	pp.Triggered:Connect(function(player)
		if occupied[player] or v.dead then
			return
		end
		-- prefer the driver seat for the owner, otherwise the first free seat
		for _, s in seats do
			if
				not s.Occupant
				and (
					s:GetAttribute("Role") ~= "Driver"
					or player == v.owner
					or not v.owner
					or not v.owner.Parent
					or not crew(v).Driver
				)
			then
				if seatPlayer(v, player, s) then
					return
				end
			end
		end
	end)
	if cfg.trunk then
		-- Phase E5 trunk: rear prompt, owner only (server checks again on every move)
		local att = Instance.new("Attachment")
		att.Name = "Trunk"
		att.Position = Vector3.new(0, 0, cfg.size[3] / 2 + 0.6)
		att:SetAttribute("LocKey", "veh.trunk")
		att:SetAttribute("ActionKey", "trunk.open")
		att.Parent = chassis
		local tp = Instance.new("ProximityPrompt")
		tp.Name = "TrunkPrompt"
		tp.MaxActivationDistance, tp.RequiresLineOfSight, tp.HoldDuration = 7, false, 0.3
		tp.UIOffset = Vector2.new(0, 40)
		tp.Parent = att
		tp.Triggered:Connect(function(player)
			if v.dead then
				return
			end
			if player ~= v.owner then
				Net.fire(player, "Notify", "trunk.notYours")
				return
			end
			Net.fire(player, "OpenScreen", "Warehouse", { trunk = v.uid })
		end)
	end
	do
		-- E41: load a carried supply crate (SupplyService checks the crate, the kind and who may load it)
		local sc = Config.get("Supplies").carry
		local att = Instance.new("Attachment")
		att.Name = "Supply"
		att.Position = Vector3.new(cfg.size[1] / 2 + 0.4, 0, 0)
		att:SetAttribute("LocKey", "veh.supply")
		att:SetAttribute("ActionKey", "supply.load")
		att.Parent = chassis
		local sp = Instance.new("ProximityPrompt")
		sp.Name = "SupplyPrompt"
		sp.MaxActivationDistance, sp.RequiresLineOfSight, sp.HoldDuration =
			sc.promptRange, false, sc.promptHold
		sp.UIOffset = Vector2.new(0, -40)
		-- shown next to the Enter prompt (its own key: Reload, set on the client; guns are away while carrying)
		sp.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
		sp:SetAttribute("OwnKey", true)
		sp.Parent = att
		sp.Triggered:Connect(function(player)
			if not v.dead then
				Vehicles.SupplyPrompt:Fire(player, v)
			end
		end)
	end
	publishFlags(v)
	model:SetAttribute("TurretYaw", 0)
	model:SetAttribute("TurretPitch", 0)
	Vehicles.Spawned:Fire(v)
	return v
end

-- E15b: the Gunner works the turret; with nobody in the gunner seat the driver can (solo tank / APC crews)
local function canGun(v: Vehicle, player: Player): boolean
	local role = player:GetAttribute("VehicleRole")
	if role == "Gunner" then
		return true
	end
	return role == "Driver" and crew(v).Gunner == nil and v.cfg.pilotGun == nil
end

-- E15b pilot weapons (Config/Vehicles pilotGun / rockets): forward-firing, aimed with the camera inside a cone around
-- the nose. Server keeps the magazine, rate and reload; the client only sends intent.
type PilotAmmo = { mag: number, reserve: number, nextShot: number, reloadUntil: number, warned: number }
local pilotAmmo: { [any]: { [string]: PilotAmmo } } = setmetatable({}, { __mode = "k" }) :: any -- gone with the vehicle

-- E22: standing at a captured outpost's flag counts for rearming (Config/Outposts interact ids start with "Outpost")
local function nearOutpost(player: Player, dist: number): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	for _, part in CollectionService:GetTagged("Interactable") do
		local id = part:GetAttribute("InteractId")
		if
			part:IsA("BasePart")
			and type(id) == "string"
			and string.sub(id, 1, 7) == "Outpost"
			and id ~= "OutpostSupply"
			and (part.Position - root.Position).Magnitude <= dist
		then
			return true
		end
	end
	return false
end

-- E22: per-vehicle pilot / hull gun state (magazine + finite reserve), created full on first use
local function pilotWeapon(v: Vehicle, kind: string): any
	if kind == "gun" then
		return v.cfg.pilotGun or v.cfg.hullGun
	end
	return v.cfg.rockets
end
local function pilotState(v: Vehicle, kind: string, w: any): PilotAmmo
	local byKind = pilotAmmo[v] or {}
	pilotAmmo[v] = byKind
	local st = byKind[kind]
	if not st then
		st = {
			mag = w.mag,
			reserve = w.mag * vcfg().gunnery.pilotReserveMags,
			nextShot = 0,
			reloadUntil = 0,
			warned = 0,
		}
		byKind[kind] = st
	end
	return st
end

-- hit marker, kill sound and blood for vehicle gunners, like a hand-held weapon
local function confirmHit(player: Player, e: any, amount: number, info: any, head: boolean?)
	local dealt, killed = combat.damage(e, amount, info)
	if dealt > 0 then
		Net.fire(player, "HitConfirm", dealt, head == true, killed)
	end
end

-- what each of the vehicle's guns is missing (rounds, ammo type) and how to put it back
type Need = { ammo: string, rounds: number, fill: (number) -> () }
local function rearmNeeds(v: Vehicle): { Need }
	local g = vcfg().gunnery
	local out: { Need } = {}
	local t = v.cfg.turret
	if t then
		local cap = t.mag * g.turretReserveMags
		local missing = (t.mag - v.mag) + (cap - v.reserve)
		if missing > 0 then
			table.insert(out, {
				ammo = t.ammo,
				rounds = missing,
				fill = function(n: number)
					local toMag = math.min(n, t.mag - v.mag)
					v.mag += toMag
					v.reserve = math.min(cap, v.reserve + n - toMag)
				end,
			})
		end
	end
	for _, kind in { "gun", "rocket" } do
		local w = pilotWeapon(v, kind)
		if w then
			local st = pilotState(v, kind, w)
			local cap = w.mag * g.pilotReserveMags
			local missing = (w.mag - math.max(st.mag, 0)) + (cap - st.reserve)
			if missing > 0 then
				local attr = kind == "gun" and "PilotGunMag" or "PilotRockets"
				table.insert(out, {
					ammo = g.pilotAmmo[kind],
					rounds = missing,
					fill = function(n: number)
						local toMag = math.min(n, w.mag - math.max(st.mag, 0))
						st.mag = math.max(st.mag, 0) + toMag
						st.reserve = math.min(cap, st.reserve + n - toMag)
						st.reloadUntil = 0
						v.model:SetAttribute(attr, st.mag)
						v.model:SetAttribute(attr .. "Reserve", st.reserve)
					end,
				})
			end
		end
	end
	return out
end

-- E41: what a vehicle is missing of one supply kind ("fuel" | an ammo type), and filling it (SupplyService)
function Vehicles.supplyMissing(v: Vehicle, kind: string): number
	if kind == "fuel" then
		return math.max(0, math.floor(v.cfg.fuel - v.fuel))
	end
	local n = 0
	for _, need in rearmNeeds(v) do
		if need.ammo == kind then
			n += need.rounds
		end
	end
	return n
end

local function pilotFire(v: Vehicle, player: Player, kind: string, target: Vector3)
	local hull = v.cfg.hullGun ~= nil and kind == "gun"
	local w = if kind == "gun" then (v.cfg.pilotGun or v.cfg.hullGun) else v.cfg.rockets
	if not w or v.dead then
		return
	end
	local st = pilotState(v, kind, w)
	local gn = vcfg().gunnery
	local magAttr = kind == "gun" and "PilotGunMag" or "PilotRockets"
	local now = os.clock()
	if now < st.nextShot or now < st.reloadUntil then
		return
	end
	if gn.endless then
		st.reserve = w.mag * gn.pilotReserveMags -- E48
	end
	if st.mag <= 0 then
		-- E22: reloads come out of a finite reserve; when it is gone the gun stays empty until rearmed
		if st.reserve <= 0 then
			v.model:SetAttribute(magAttr, -2) -- -2 = empty
			if now >= st.warned then
				st.warned = now + gn.emptyNoticeSeconds
				Net.fire(player, "Notify", "veh.empty")
			end
			return
		end
		local take = math.min(w.mag, st.reserve)
		st.reserve -= take
		st.mag, st.reloadUntil = take, now + w.reload
		v.model:SetAttribute(magAttr, -1) -- -1 = reloading
		v.model:SetAttribute(magAttr .. "Reserve", st.reserve)
		task.delay(w.reload, function()
			if v.model.Parent and st.mag == take then
				v.model:SetAttribute(magAttr, take)
			end
		end)
		return
	end
	st.mag -= 1
	st.nextShot = now + 60 / w.rpm
	v.model:SetAttribute(magAttr, st.mag)
	v.model:SetAttribute(magAttr .. "Reserve", st.reserve)
	local hullCf = v.chassis.CFrame
	local nose = hullCf.LookVector
	local muzzle = hullCf.Position + nose * (v.cfg.size[3] / 2 + 1.5) - hullCf.UpVector * 0.8
	local mant = v.model:FindFirstChild("Mantlet")
	if hull and mant and mant:IsA("BasePart") then
		muzzle = mant.Position -- coaxial gun sits in the turret
		-- E22: ... so its cone follows the barrel, not the hull's nose
		nose = (hullCf.Rotation * CFrame.Angles(0, v.yaw, 0) * CFrame.Angles(v.pitch, 0, 0)).LookVector
		muzzle += nose * 3
	end
	local to = target - muzzle
	local dir = if to.Magnitude > 0.5 then to.Unit else nose
	-- outside the cone the shot goes straight along the nose
	local aim = if dir:Dot(nose) >= math.cos(math.rad(w.cone)) then dir else nose
	local origin = muzzle + (if hull then aim * 2 else Vector3.zero)
	local params = combat.rayParams({ v.model, player.Character :: Instance })
	if kind == "gun" then
		local spread = math.rad(w.spread)
		aim = (CFrame.lookAt(Vector3.zero, aim) * CFrame.Angles(
			rng:NextNumber(-spread, spread),
			rng:NextNumber(-spread, spread),
			0
		)).LookVector
	end
	local wall = Workspace:Raycast(origin, aim * w.range, params)
	local wallDist = wall and wall.Distance or w.range
	local pad = vcfg().gunnery.hitPad
	local e, dist, head =
		combat.rayEntities(origin, aim, wallDist, 0, nil, if kind == "gun" then pad.mg else pad.cannon)
	local hitPos = origin + aim * (e and dist or wallDist)
	local info = { player = player, weapon = "veh_" .. v.id, headshot = head, pos = origin }
	if kind == "gun" then
		if e then
			confirmHit(player, e, w.damage * (head and 1.5 or 1), info, head)
		end
		noise.emit(origin, 160, v.model)
		Net.fireAll("VehicleFx", "mg", origin, hitPos, e ~= nil)
	else
		(info :: any).explosive = true -- E49: rockets go through a giant's plates
		if e then
			confirmHit(player, e, w.damage, info, false)
		end
		combat.area(hitPos, w.radius, w.damage, info)
		noise.emit(hitPos, 260, v.model)
		Net.fireAll("VehicleFx", "cannon", origin, hitPos, "Standard", e ~= nil)
	end
end

local function fire(v: Vehicle, gunner: Player, target: Vector3?)
	local t = v.cfg.turret
	local now = os.clock()
	if not t or v.dead or now < v.nextShot or now < v.reloadUntil then
		return
	end
	if vcfg().gunnery.endless then
		v.reserve = t.mag * vcfg().gunnery.turretReserveMags -- E48: never runs dry
	end
	if v.mag <= 0 then
		if v.reserve <= 0 and now >= (v.emptyWarned or 0) then
			v.emptyWarned = now + vcfg().gunnery.emptyNoticeSeconds
			Net.fire(gunner, "Notify", "veh.empty")
		end
		startReload(v)
		return
	end
	v.mag -= 1
	v.nextShot = now + 60 / t.rpm
	local mant = v.model:FindFirstChild("Mantlet") :: BasePart?
	local hull = v.chassis.CFrame
	local barrel = (hull.Rotation * CFrame.Angles(0, v.yaw, 0) * CFrame.Angles(v.pitch, 0, 0)).LookVector
	-- E22: the server's mantlet is not rotated (the turret is drawn by each client), so the muzzle is placed along
	-- the barrel from the turret pivot; the shot then goes to the crosshair point when it is inside the aim cone
	local pivot = if mant then mant.Position else hull.Position + hull.UpVector * t.height
	local origin = pivot + barrel * 3
	local aim = barrel
	if target then
		local to = target - origin
		if to.Magnitude > 1 and to.Unit:Dot(barrel) >= math.cos(math.rad(vcfg().gunnery.aimCone)) then
			aim = to.Unit
		end
	end
	local pad = vcfg().gunnery.hitPad
	local params = combat.rayParams({ v.model, gunner.Character :: Instance })
	if t.kind == "mg" then
		local spread = math.rad(t.spread * (broken(v, "turretRing") and 2 or 1))
		local dir = (CFrame.lookAt(Vector3.zero, aim) * CFrame.Angles(
			rng:NextNumber(-spread, spread),
			rng:NextNumber(-spread, spread),
			0
		)).LookVector
		local wall = Workspace:Raycast(origin, dir * t.range, params)
		local wallDist = wall and wall.Distance or t.range
		local e, dist, head = combat.rayEntities(origin, dir, wallDist, 0, nil, pad.mg)
		local hitPos = origin + dir * (e and dist or wallDist)
		if e then
			confirmHit(
				gunner,
				e,
				t.damage * (head and 1.5 or 1),
				{ player = gunner, weapon = "veh_" .. v.id, headshot = head, pos = origin },
				head
			)
		end
		noise.emit(origin, 160, v.model)
		Net.fireAll("VehicleFx", "mg", origin, hitPos, e ~= nil)
	else
		local shell = vcfg().shells[v.shell]
		local wall = Workspace:Raycast(origin, aim * t.range, params)
		local wallDist = wall and wall.Distance or t.range
		local e, dist = combat.rayEntities(origin, aim, wallDist, 0, nil, pad.cannon)
		local point = origin + aim * (e and dist or wallDist)
		if shell.smoke then
			local cloud = Instance.new("Part")
			cloud.Anchored, cloud.CanCollide, cloud.CanQuery, cloud.CanTouch, cloud.Transparency =
				true, false, false, false, 1
			cloud.Size, cloud.Position = Vector3.new(1, 1, 1), point
			local s = Instance.new("Smoke")
			s.Size, s.RiseVelocity, s.Opacity, s.Color = shell.radius, 1, 0.6, Color3.fromRGB(180, 180, 175)
			s.Parent = cloud
			cloud:SetAttribute("SmokeRadius", shell.radius)
			CollectionService:AddTag(cloud, "SmokeCloud")
			cloud.Parent = Workspace
			task.delay(shell.smoke, function()
				cloud:Destroy()
			end)
		else
			if e then
				confirmHit(gunner, e, shell.damage * (t.power or 1), {
					player = gunner,
					weapon = "veh_" .. v.id,
					explosive = true,
					plateBreaker = shell.plateBreaker,
					pos = origin,
				}, false)
			end
			combat.area(point, shell.radius, shell.damage * 0.6 * (t.power or 1), {
				player = gunner,
				weapon = "veh_" .. v.id,
				explosive = true,
				plateBreaker = shell.plateBreaker,
			})
		end
		noise.emit(origin, 300, v.model)
		Net.fireAll("VehicleFx", "cannon", origin, point, v.shell, e ~= nil and not shell.smoke)
		if v.mag <= 0 then
			startReload(v)
		end
	end
end

local function pushState(v: Vehicle)
	local comps = {}
	for name, c in v.comps do
		comps[name] = c.hp / c.max
	end
	local speed = v.chassis.AssemblyLinearVelocity.Magnitude
	local reloading = v.reloadUntil > os.clock()
			and 1 - (v.reloadUntil - os.clock()) / math.max(0.1, reloadTime(v))
		or nil
	for _, s in v.seats do
		local p = s.Occupant and Players:GetPlayerFromCharacter(s.Occupant.Parent)
		if p then
			Net.fire(p, "VehicleState", {
				uid = v.uid,
				id = v.id,
				role = s:GetAttribute("Role"),
				hp = v.hp / v.maxHp,
				fuel = v.fuel / v.cfg.fuel,
				comps = comps,
				mag = v.mag,
				reserve = v.reserve,
				shell = v.shell,
				shells = v.cfg.turret and v.cfg.turret.shells,
				reloading = reloading,
				speed = speed,
				maxSpeed = v.cfg.maxSpeed,
				mobility = mobility(v),
			})
		end
	end
end

local function nearestVehicle(player: Player, range: number): Vehicle?
	local own = occupied[player]
	if own then
		return own
	end
	local root = rootOf(player)
	if not root then
		return nil
	end
	local best, bestD = nil, range
	for _, v in vehicles do
		local d = (v.chassis.Position - root.Position).Magnitude
		if d < bestD and not v.dead then
			best, bestD = v, d
		end
	end
	return best
end

-- class abilities (AbilityService): patch hull / top up fuel on the nearest vehicle without consuming items
function Vehicles.restore(player: Player, range: number, hpFrac: number, fuelFrac: number): boolean
	local v = nearestVehicle(player, range)
	if not v or (v.hp >= v.maxHp and v.fuel >= v.cfg.fuel) then
		return false
	end
	v.hp = math.min(v.maxHp, v.hp + v.maxHp * hpFrac)
	v.fuel = math.min(v.cfg.fuel, v.fuel + v.cfg.fuel * fuelFrac)
	publishFlags(v)
	pushState(v)
	return true
end

local function service(player: Player, what: string): (boolean, string?)
	local cfg = vcfg()
	local v = nearestVehicle(player, cfg.repair.range + 8)
	if not v then
		return false, "range"
	end
	if what == "repair" then
		if v.hp >= v.maxHp or not inv.takeItem(player, "REPAIR_KIT") then
			return false, "stock"
		end
		v.hp = math.min(v.maxHp, v.hp + v.maxHp * cfg.repair.kitFraction * Perks.mult(player, "RepairMult"))
		-- the most damaged component is patched back to half
		local worst, worstF = nil, 2
		for name, c in v.comps do
			if c.hp / c.max < worstF then
				worst, worstF = name, c.hp / c.max
			end
		end
		if worst then
			v.comps[worst].hp = math.max(v.comps[worst].hp, v.comps[worst].max * 0.5)
		end
	elseif (what == "refuel" or what == "resupply") and not Config.get("Supplies").carry.fieldFromReserve then
		return false, "crates" -- E41: vehicles are filled from carried crates only
	elseif (what == "rearm") and not Config.get("Supplies").carry.serviceRearm then
		return false, "crates"
	elseif what == "refuel" then
		local st = ammo.get(player)
		local need = math.floor(v.cfg.fuel - v.fuel)
		local have = st.reserve.fuel or 0
		local take = math.min(need, have)
		if take <= 0 then
			return false, "stock"
		end
		st.reserve.fuel = have - take
		v.fuel += take
		v.fuelWarned = nil
	elseif what == "resupply" then
		-- from the player's own ammo, round for round
		local st = ammo.get(player)
		local moved = 0
		for _, n in rearmNeeds(v) do
			local take = math.min(n.rounds, st.reserve[n.ammo] or 0)
			if take > 0 then
				st.reserve[n.ammo] -= take
				n.fill(take)
				moved += take
			end
		end
		if moved <= 0 then
			return false, "stock"
		end
	elseif what == "rearm" then
		-- E22: buy the vehicle's ammunition back with credits at the Garage, a bay, a pad or an outpost
		local g = cfg.gunnery
		if
			not (
				nearBay(player, g.rearmRange)
				or nearPad(player, g.rearmRange)
				or nearGarage(player, g.rearmRange)
				or nearOutpost(player, g.rearmRange)
			)
		then
			return false, "range"
		end
		local needs, cost = rearmNeeds(v), 0
		for _, n in needs do
			cost += n.rounds * (g.rearmPrice[n.ammo] or 0)
		end
		-- E31: the tank is filled here too, bought per unit
		local fuelNeed = math.max(0, math.floor(v.cfg.fuel - v.fuel))
		cost += fuelNeed * g.fuelPrice
		if #needs == 0 and fuelNeed <= 0 then
			return false, "full"
		end
		if cost > 0 and not economy.spend(player, "credits", math.ceil(cost), "rearm:" .. v.id) then
			return false, "funds"
		end
		for _, n in needs do
			n.fill(n.rounds)
		end
		v.fuel = math.max(v.fuel, v.cfg.fuel)
		v.fuelWarned = nil
	elseif what == "garage" then
		if not (nearBay(player, 60) or nearPad(player, 60) or nearGarage(player)) then
			return false, "range"
		end
		local cost = math.floor((v.maxHp - v.hp) * cfg.repair.garageCostPerHp)
		for _, c in v.comps do
			cost += math.floor((c.max - c.hp) * cfg.repair.garageCostPerHp * 0.5)
		end
		-- E22: a full service also rearms, at the rearm price (E41: only with Supplies.carry.serviceRearm; otherwise
		-- fuel and ammo come from carried crates and the Garage only repairs)
		local refill = Config.get("Supplies").carry.serviceRearm
		local needs = if refill then rearmNeeds(v) else {}
		for _, n in needs do
			cost += math.ceil(n.rounds * (cfg.gunnery.rearmPrice[n.ammo] or 0))
		end
		if refill then
			cost += math.max(0, math.floor(v.cfg.fuel - v.fuel)) * cfg.gunnery.fuelPrice -- E31: fuel is paid for
		end
		if cost > 0 and not economy.spend(player, "credits", cost, "garage:" .. v.id) then
			return false, "funds"
		end
		v.hp = v.maxHp
		for _, c in v.comps do
			c.hp = c.max
		end
		if refill then
			v.fuel = v.cfg.fuel
		end
		for _, n in needs do
			n.fill(n.rounds)
		end
	end
	publishFlags(v)
	pushState(v)
	return true, nil
end

local function validate(v: Vehicle, dt: number)
	local cfg = vcfg()
	local driver = crew(v).Driver
	local pos = v.chassis.Position
	if not driver then
		v.lastPos, v.lastT = pos, os.clock()
		return
	end
	local limit = v.cfg.maxSpeed * cfg.speedTolerance * math.max(mobility(v, true), 0.2) + 12
	local vel = v.chassis.AssemblyLinearVelocity
	local speed = vel.Magnitude
	local delta = pos - v.lastPos
	local moved = delta.Magnitude / math.max(dt, 1 / 30)
	if v.cfg.class == "plane" then
		-- fixed wing: full 3D speed against the airframe limit (set by the flight model), ceiling check only
		if pos.Y > v.cfg.ceiling + 80 + MapData.airBase(pos.X, pos.Z) then
			speed = math.huge
		end
	elseif v.cfg.class == "heli" then
		-- aircraft: horizontal speed against the airframe limit, vertical against a generous fall/climb limit
		speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		moved = Vector3.new(delta.X, 0, delta.Z).Magnitude / math.max(dt, 1 / 30)
		if
			math.abs(vel.Y) > cfg.air.verticalTolerance
			or pos.Y > v.cfg.ceiling + 80 + MapData.airBase(pos.X, pos.Z)
		then
			speed = math.huge
		end
	end
	if speed > limit or moved > limit * 1.6 then
		v.strikes += 1
		if v.strikes >= 3 then
			anti.report(driver, "vehicleSpeed", 2)
			pcall(function()
				v.chassis:SetNetworkOwner(nil)
			end)
			v.chassis.AssemblyLinearVelocity = Vector3.zero
			v.model:PivotTo(v.goodCF)
			v.strikes = 0
			task.delay(1.5, function()
				if crew(v).Driver == driver and v.chassis.Parent then
					pcall(function()
						v.chassis:SetNetworkOwner(driver)
					end)
				end
			end)
		end
	else
		v.strikes = math.max(0, v.strikes - 0.25)
		v.goodCF = v.chassis.CFrame
	end
	v.lastPos, v.lastT = pos, os.clock()
end

local function crushTick(v: Vehicle)
	local driver = crew(v).Driver
	local vel = v.chassis.AssemblyLinearVelocity
	local speed = vel.Magnitude
	if not driver or speed < 6 or v.cfg.air then
		return
	end
	local now = os.clock()
	local reach = math.max(v.cfg.size[1], v.cfg.size[3]) * 0.5 + 2
	local front = v.chassis.Position + vel.Unit * (v.cfg.size[3] * 0.35)
	for _, e in combat.nearby(front, reach) do
		if (e.kind == "zombie" or e.kind == "human") and (v.crushT[e.id] or 0) < now then
			v.crushT[e.id] = now + vcfg().crushCooldown
			local dmg = v.cfg.crush * math.clamp(speed / v.cfg.maxSpeed, 0.2, 1)
			local _, killed =
				combat.damage(e, dmg, { player = driver, weapon = "crush", pos = v.chassis.Position })
			-- heavy infected push back on the hull
			local zt = e.model and e.model:GetAttribute("Kin")
			if not killed and (zt == "Brute" or zt == "Juggernaut" or zt == "Armored") then
				Vehicles.damage(v, dmg * 0.25, "zombie")
			end
		end
	end
end

-- ===== Phase E20: infected attacks on vehicles =====
local function threatDamage(v: Vehicle, cfg: any, mult: number): number
	local t = Config.get("VehicleThreat")
	local armor = v.cfg.armor
	local pilot = v.cfg.air and crew(v).Driver
	if pilot then
		armor = math.min(0.8, armor + Perks.add(pilot, "AirArmor"))
	end
	local amount = Threat.damage(t, cfg, v.cfg.class, v.maxHp, armor, #Players:GetPlayers(), mult)
	-- a crowd shares one budget per second, so a swarm never deletes a tank at once
	local now = os.clock()
	if now - v.threatT >= 1 then
		v.threatT, v.threatSum = now, 0
	end
	amount = math.min(amount, math.max(v.maxHp * t.capPerSecond - v.threatSum, 0))
	v.threatSum += amount
	return amount
end

-- One hit of creature `z` on the hull (mult = the attack's strength). The caller checked the reach; the cooldown per
-- attacker is enforced here. Returns the damage dealt.
function Vehicles.supplyFill(v: Vehicle, kind: string, amount: number)
	if kind == "fuel" then
		v.fuel = math.min(v.cfg.fuel, v.fuel + amount)
		v.fuelWarned = nil
	else
		local left = amount
		for _, need in rearmNeeds(v) do
			if need.ammo == kind and left > 0 then
				local n = math.min(left, need.rounds)
				need.fill(n)
				left -= n
			end
		end
	end
	publishFlags(v)
	pushState(v)
end

function Vehicles.strike(v: Vehicle, z: any, mult: number): number
	local now = os.clock()
	if v.dead or now - (v.struck[z.id] or 0) < Config.get("VehicleThreat").attackerCooldown then
		return 0
	end
	v.struck[z.id] = now
	local amount = threatDamage(v, z.cfg, mult)
	if amount <= 0 then
		return 0
	end
	Vehicles.damage(v, amount, "zombie", true)
	Net.fireAll("EcoFx", "hull", z.root.Position:Lerp(v.chassis.Position, 0.6))
	return amount
end

-- Boss attacks reach the crew through VitalsService ("boss"): scaled by the nearest boss's own vehicle values.
local function bossStrike(v: Vehicle, amount: number)
	local t = Config.get("VehicleThreat").boss
	local now = os.clock()
	if now - (v.struck.boss or 0) < t.cooldown then
		return
	end
	v.struck.boss = now
	local cfg, best = nil, math.huge
	for _, e in combat.all() do
		local id = e.model:GetAttribute("Boss")
		local d = (e.root.Position - v.chassis.Position).Magnitude
		if id and d < best then
			cfg, best = Config.get("Zombies")[id], d
		end
	end
	if cfg then
		local mult = math.clamp(amount / t.reference, t.min, t.max)
		Vehicles.damage(v, threatDamage(v, cfg, mult), "zombie", true)
	end
end

-- Temporary loss of engine power (EMP, chains). keep = share of power left.
function Vehicles.hinder(v: Vehicle, keep: number, seconds: number)
	local t = Config.get("VehicleThreat").hinder
	if v.dead then
		return
	end
	v.hinderKeep = math.max(keep, v.cfg.air and t.airMin or t.min)
	v.hinderUntil = os.clock() + seconds
	publishFlags(v)
	for _, p in occupants(v) do
		Net.fire(p, "Notify", "veh.stalled")
	end
	task.delay(seconds + 0.05, function()
		if not v.dead then
			publishFlags(v)
		end
	end)
end

-- free test drive (TEST FLEET): recycle your empty vehicle, spawn in front of you (planes: the Raven runway), seat you
-- `anyVehicle` (Phase E15, admin/Studio test commands only): any vehicle id, not just the test fleet
function Vehicles.testDrive(player: Player, id: string, anyVehicle: boolean?): (boolean, string?)
	local list = Vehicles.testFleet()
	local vc = vcfg().vehicles[id]
	if not vc or not (anyVehicle or (list and table.find(list, id))) then
		return false, "test"
	end
	if occupied[player] then
		return false, "busy"
	end
	for _, v in vehicles do
		if v.owner == player then
			if #occupants(v) > 0 then
				return false, "busy"
			end
			v.dead = true
			vehicles[v.uid] = nil
			v.model:Destroy()
		end
	end
	local spawnCF: CFrame?
	if vc.class == "plane" then
		spawnCF = freeStrip(vc)
	else
		spawnCF = spotInFront(player, vc)
		if not spawnCF then
			local bay = if vc.air then freePad() else freeBay()
			spawnCF = bay
					and CFrame.new(bay.Position) * bay.CFrame.Rotation * CFrame.new(
						0,
						vc.size[2] * 0.5 + vc.ride + 1,
						0
					)
				or nil
		end
	end
	if not spawnCF then
		return false, "stock"
	end
	return spawnAndSeat(player, id, vc, spawnCF, "TestDrive")
end

-- spawn a free vehicle for `player`, mark it with `tag` and seat them as driver
spawnAndSeat = function(player: Player, id: string, vc: any, spawnCF: CFrame, tag: string): (boolean, string?)
	local v = Vehicles.spawn(id, spawnCF, player)
	if not v then
		return false, "stock"
	end
	v.model:SetAttribute(tag, true)
	local paint = paintColor(player, id)
	if paint then
		Factory.paint(v.model, vc, paint)
	end
	-- seat the tester as driver (a plane on the far runway is a long jump: exempt it from the teleport check)
	task.delay(0.3, function()
		for _, s in v.seats do
			if s:GetAttribute("Role") == "Driver" and not v.dead then
				anti.exempt(player, 8)
				seatPlayer(v, player, s)
				break
			end
		end
	end)
	log:info("%s free %s %s", player.Name, tag, id)
	return true, nil
end

-- Phase E14: VEHICLE TESTING YARD (Config.Vehicles.testYard). Free for everyone: one yard vehicle per player,
-- spawned on its marked pad; a per-player cooldown; the return pad removes it again.
local yardLast: { [Player]: number } = {}

local function yardOrigin(): CFrame?
	local y = vcfg().testYard
	if not require(Shared.Logic.TestYard).open(y) then -- E38: Studio-only for release
		return nil
	end
	local a = Config.get("Zones").A.center
	return CFrame.new(a[1] + y.pos[1], 0, a[2] + y.pos[2])
end

local function yardVehicleOf(player: Player): Vehicle?
	for _, v in vehicles do
		if v.owner == player and v.model:GetAttribute("YardVehicle") and not v.dead then
			return v
		end
	end
	return nil
end

function Vehicles.yardDrive(player: Player, id: string): (boolean, string?)
	local y = vcfg().testYard
	local origin = yardOrigin()
	local pad = nil
	for _, p in (y and y.pads or {}) do
		if p.vehicle == id then
			pad = p
		end
	end
	local vc = vcfg().vehicles[id]
	if not origin or not pad or not vc then
		return false, "test"
	end
	if occupied[player] then
		return false, "busy"
	end
	local now = os.clock()
	if now - (yardLast[player] or -math.huge) < y.cooldown then
		return false, "cooldown"
	end
	local base = origin * CFrame.new(pad.offset[1], 0, pad.offset[2]) * CFrame.Angles(0, math.rad(y.yaw), 0)
	local mine = yardVehicleOf(player)
	if mine and #occupants(mine) > 0 then
		return false, "busy"
	end
	if pad.spawnAt then
		-- E14b: free aircraft spawn where they can take off (helipad / runway threshold), not in the yard
		if mine then
			mine.dead = true
			vehicles[mine.uid] = nil
			mine.model:Destroy()
		end
		local airCF: CFrame?
		if pad.spawnAt == "runway" then
			airCF = freeStrip(vc)
		else
			local hp = freePad()
			airCF = hp
					and CFrame.new(hp.Position) * hp.CFrame.Rotation * CFrame.new(
						0,
						vc.size[2] * 0.5 + vc.ride + 1,
						0
					)
				or nil
		end
		if not airCF then
			return false, "padBusy"
		end
		yardLast[player] = now
		return spawnAndSeat(player, id, vc, airCF, "YardVehicle")
	end
	-- the pad must be clear of every other vehicle (including someone else's yard car still parked on it)
	for _, v in vehicles do
		if v ~= mine and (v.chassis.Position - base.Position).Magnitude < vc.size[3] * 0.6 then
			return false, "padBusy"
		end
	end
	if mine then
		mine.dead = true
		vehicles[mine.uid] = nil
		mine.model:Destroy()
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, player.Character :: Instance }
	local hit = Workspace:Raycast(base.Position + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), params)
	local groundY = hit and hit.Position.Y or 0.4
	local spawnCF = CFrame.new(base.Position.X, groundY, base.Position.Z)
		* base.Rotation
		* CFrame.new(0, vc.size[2] * 0.5 + vc.ride + 1, 0)
	yardLast[player] = now
	return spawnAndSeat(player, id, vc, spawnCF, "YardVehicle")
end

function Vehicles.yardReturn(player: Player): (boolean, string?)
	local y = vcfg().testYard
	local origin = yardOrigin()
	local v = yardVehicleOf(player)
	if not origin or not v then
		return false, "none"
	end
	-- aircraft can be handed back wherever they are parked (stopped); cars and tanks at the yard
	local parkedAir = v.cfg.air and v.chassis.AssemblyLinearVelocity.Magnitude <= (y.airReturnSpeed or 4)
	if not parkedAir and (v.chassis.Position - origin.Position).Magnitude > y.returnRadius then
		return false, "far"
	end
	for _, p in occupants(v) do
		if p ~= player then
			return false, "busy"
		end
	end
	local hum = humOf(player)
	if occupied[player] == v and hum then
		hum.Sit = false
	end
	v.dead = true
	vehicles[v.uid] = nil
	task.delay(0.2, function()
		v.model:Destroy()
	end)
	return true, nil
end

function Vehicles:Start()
	local cfg = vcfg()
	-- E15b: kills with vehicle weapons (turret, cannon splash, pilot / hull guns) and run-overs pay like rifle kills
	combat.Killed:Connect(function(e: any, info: any)
		local player = info and info.player
		if
			typeof(player) ~= "Instance"
			or type(info.weapon) ~= "string"
			or (string.sub(info.weapon, 1, 4) ~= "veh_" and info.weapon ~= "crush")
		then
			return
		end
		local p = data.get(player)
		if p then
			p.stats.kills += 1
		end
		if e.rewards then
			prog.addXp(player, e.rewards.xp, "kill")
			economy.add(player, "credits", e.rewards.credits, "kill")
		end
	end)
	vitals.DamageRedirect = function(player: Player, amount: number, cause: string): boolean
		local v = occupied[player]
		if v and not v.dead and v.cfg.class ~= "bike" and cause ~= "self" and cause ~= "explosion" then
			if cause == "boss" then
				bossStrike(v, amount)
			else
				Vehicles.damage(v, amount, cause)
			end
			return true
		end
		return false
	end
	Net.on("VehicleSpawn", function(player, id: string)
		local prof = data.get(player)
		local vc = cfg.vehicles[id]
		if not prof or not vc or not prof.owned.vehicles[id] then
			return false, "owned"
		end
		if (prof.base.garage or 0) < vc.garageTier then
			return false, "tier"
		end
		if vc.air and not prof.unlocks.airLicense then
			return false, "license"
		end
		local atFort = nearGarage(player)
			or (vc.air and nearPad(player, 80))
			or (not vc.air and nearBay(player, 70))
		local lotId = if vc.parking and not atFort then lotNear(player) else nil
		local atDepot = if vc.class == "plane" then nearStrip(player) else (atFort or lotId ~= nil)
		if not atDepot then
			return false, "range"
		end
		-- one active vehicle per player: recycle the old one if nobody is inside
		for _, v in vehicles do
			if v.owner == player then
				if #occupants(v) > 0 then
					return false, "busy"
				end
				v.dead = true
				vehicles[v.uid] = nil
				v.model:Destroy()
			end
		end
		local spawnCF: CFrame?
		if vc.class == "plane" then
			spawnCF = freeStrip(vc)
		else
			local bay = if lotId then freeParking(lotId) elseif vc.air then freePad() else freeBay()
			spawnCF = bay
					and CFrame.new(bay.Position) * bay.CFrame.Rotation * CFrame.new(
						0,
						vc.size[2] * 0.5 + vc.ride + 1,
						0
					)
				or nil
		end
		if not spawnCF then
			return false, "stock"
		end
		local v = Vehicles.spawn(id, spawnCF, player)
		local paint = v and paintColor(player, id)
		if v and paint then
			Factory.paint(v.model, vc, paint)
		end
		return v ~= nil, nil
	end)
	Net.on("VehicleTestFleet", function()
		return Vehicles.testFleet()
	end)
	Net.on("VehicleTestDrive", function(player, id: string)
		return Vehicles.testDrive(player, id)
	end)
	Net.on("VehicleSeat", function(player, index: number)
		local v = occupied[player]
		local seat = v and v.seats[index]
		if v and seat and not seat.Occupant then
			seatPlayer(v, player, seat)
		end
	end)
	-- Phase E14: Vehicle Testing Yard prompts
	interact.Interacted:Connect(function(player: Player, id: string)
		if string.sub(id, 1, 9) ~= "TestYard_" then
			return
		end
		local what = string.sub(id, 10)
		if what == "Return" then
			local ok, why = Vehicles.yardReturn(player)
			Net.fire(player, "Notify", ok and "yard.returned" or ("yard.err." .. tostring(why)))
		else
			local ok, why = Vehicles.yardDrive(player, what)
			if ok then
				Net.fire(player, "Notify", "yard.spawned", { name = "yard.pad." .. what })
			else
				Net.fire(player, "Notify", "yard.err." .. tostring(why))
			end
		end
	end)
	Net.on("VehicleExit", function(player)
		local v = occupied[player]
		local hum = humOf(player)
		local root = rootOf(player)
		if v and hum then
			hum.Sit = false
			task.defer(function()
				if root then
					root.CFrame = v.chassis.CFrame * CFrame.new(v.cfg.size[1] * 0.5 + 3, 1, 0)
				end
			end)
		end
	end)
	Net.on("VehicleDrive", function(player, throttle: number, steer: number)
		local v = occupied[player]
		if v and player:GetAttribute("VehicleRole") == "Driver" then
			v.throttle, v.steer = throttle, steer
			-- brake lights: pulling against the direction of travel (replicated attribute; clients light the lamps)
			local fwd = v.chassis.AssemblyLinearVelocity:Dot(v.chassis.CFrame.LookVector) -- nose = -Z = LookVector
			local braking = (throttle < -0.1 and fwd > cfg.brakeMinSpeed)
				or (throttle > 0.1 and fwd < -cfg.brakeMinSpeed)
			if (v.model:GetAttribute("Braking") == true) ~= braking then
				v.model:SetAttribute("Braking", braking or nil)
			end
		end
	end)
	Net.on("VehicleAim", function(player, yaw: number, pitch: number)
		local v = occupied[player]
		if v and v.cfg.turret and canGun(v, player) then
			local t = v.cfg.turret
			v.aimYaw = (t.yawMin and t.yawMax) and math.clamp(yaw, math.rad(t.yawMin), math.rad(t.yawMax))
				or yaw
			v.aimPitch = math.clamp(pitch, math.rad(t.pitchMin), math.rad(t.pitchMax))
		end
	end)
	Net.on("VehicleFire", function(player, target: Vector3?)
		local v = occupied[player]
		if v and canGun(v, player) then
			fire(v, player, target)
		end
	end)
	Net.on("VehiclePilotFire", function(player, kind: string, target: Vector3)
		local v = occupied[player]
		local role = player:GetAttribute("VehicleRole")
		if
			v
			and (
				role == "Driver" and v.cfg.pilotGun or (v.cfg.hullGun and kind == "gun" and canGun(v, player))
			)
		then
			pilotFire(v, player, kind, target)
		end
	end)
	Net.on("VehicleShell", function(player, id: string)
		local v = occupied[player]
		local t = v and v.cfg.turret
		if
			v
			and t
			and t.shells
			and table.find(t.shells, id)
			and player:GetAttribute("VehicleRole") ~= "Passenger"
			and v.shell ~= id
		then
			v.shell = id
			-- switching shell type unloads the breech
			v.reserve += v.mag
			v.mag = 0
			v.loading = nil -- E47: a new shell type restarts a reload that was under way
			startReload(v)
		end
	end)
	Net.on("VehicleToggle", function(player, what: string)
		local v = occupied[player]
		if not v then
			return
		end
		if what == "lights" then
			local on = not v.model:GetAttribute("Lights")
			v.model:SetAttribute("Lights", on)
			for _, d in v.model:GetDescendants() do
				if d:IsA("SpotLight") then
					d.Enabled = on
				end
			end
		elseif what == "gear" and v.cfg.gear and player:GetAttribute("VehicleRole") == "Driver" then
			v.model:SetAttribute("GearDown", not (v.model:GetAttribute("GearDown") ~= false))
		elseif what == "horn" then
			noise.emit(v.chassis.Position, 140, v.model)
			Net.fireAll("VehicleFx", "horn", v.chassis.Position)
		end
	end)
	Net.on("VehicleService", function(player: Player, what: string)
		local ok, why = service(player, what)
		-- E22: rearming is also asked from the driver's seat (Reload key), where there is no screen to show the result
		if what == "rearm" then
			if not ok and why == "crates" then
				Net.fire(player, "Notify", "veh.rearm.crates") -- E41: carry a crate to the vehicle instead
				return ok, why
			end
			if not ok and why == "range" then
				-- E31: away from a service point, R pours in your own fuel canisters and loads your own ammo
				local fueled = service(player, "refuel")
				local loaded = service(player, "resupply")
				if fueled or loaded then
					Net.fire(player, "Notify", "veh.field")
					return true, nil
				end
				Net.fire(player, "Notify", "veh.rearm.nostock")
				return ok, why
			end
			Net.fire(player, "Notify", if ok then "veh.rearmed" else ("veh.rearm." .. tostring(why)))
		end
		return ok, why
	end)
	-- Phase E5 paint jobs: buy once per vehicle type at the Garage, switch between owned paints for free
	Net.on("VehiclePaint", function(player, id: string, paintId: string)
		local prof = data.get(player)
		local vc = cfg.vehicles[id]
		if not prof or not vc or not prof.owned.vehicles[id] then
			return { ok = false, reason = "owned" }
		end
		if not nearGarage(player) then
			return { ok = false, reason = "range" }
		end
		local paint
		for _, p in cfg.paints do
			if p.id == paintId then
				paint = p
			end
		end
		if not paint then
			return { ok = false, reason = "none" }
		end
		local entry = prof.vehiclePaint[id] or { owned = { factory = true }, current = "factory" }
		if not entry.owned[paintId] and paint.price > 0 then
			if not economy.spend(player, paint.currency, paint.price, "paint:" .. id .. ":" .. paintId) then
				return { ok = false, reason = "funds" }
			end
		end
		entry.owned[paintId] = true
		entry.current = paintId
		prof.vehiclePaint[id] = entry
		local color = paintColor(player, id)
		for _, v in vehicles do
			if v.owner == player and v.id == id and not v.dead then
				Factory.paint(v.model, vc, color)
			end
		end
		return { ok = true, paints = prof.vehiclePaint }
	end)
	Net.on("VehiclePaintState", function(player)
		local prof = data.get(player)
		return prof and prof.vehiclePaint or nil
	end)
	-- Phase E5 trunk storage: saved per vehicle type (profile.trunks), reachable at your own stopped vehicle
	local function trunkAccess(player: Player, uid: number): (Vehicle?, string?)
		local v = vehicles[uid]
		local root = rootOf(player)
		if not v or v.dead or not v.cfg.trunk or not root then
			return nil, "none"
		end
		if v.owner ~= player then
			return nil, "owner"
		end
		local reach = cfg.trunk.range + v.cfg.size[3] / 2
		if
			(root.Position - v.chassis.Position).Magnitude > reach
			or v.chassis.AssemblyLinearVelocity.Magnitude > cfg.trunk.maxSpeed
		then
			return nil, "range"
		end
		return v, nil
	end
	local function trunkState(player: Player, v: Vehicle): any
		local prof, st = data.get(player), inv.get(player)
		if not prof or not st then
			return nil
		end
		prof.trunks[v.id] = prof.trunks[v.id] or {}
		return {
			storage = prof.trunks[v.id],
			backpack = st.items,
			slots = v.cfg.trunk,
			stackMult = cfg.trunk.stackMult,
			nameKey = v.cfg.nameKey,
			uid = v.uid,
		}
	end
	Net.on("VehicleTrunkState", function(player, uid: number)
		local v = trunkAccess(player, uid)
		return v and trunkState(player, v) or nil
	end)
	Net.on("VehicleTrunkMove", function(player, uid: number, dir: string, itemId: string, n: number)
		local v, why = trunkAccess(player, uid)
		local prof, st = data.get(player), inv.get(player)
		local item = Config.get("Items")[itemId]
		if not v or not prof or not st or not item then
			return { ok = false, reason = why or "none" }
		end
		local trunk = prof.trunks[v.id] or {}
		prof.trunks[v.id] = trunk
		local rules = { storage = { slots = v.cfg.trunk, stackMult = cfg.trunk.stackMult } }
		local have = st.items[itemId] or 0
		if dir == "in" then
			local ok, reason = Market.canDeposit(rules, trunk, itemId, item, have, n)
			if not ok or not inv.take(player, itemId, n) then
				return { ok = false, reason = reason or "none", state = trunkState(player, v) }
			end
			trunk[itemId] = (trunk[itemId] or 0) + n
		else
			local ok, reason = Market.canWithdraw(trunk, itemId, item, have, n)
			if not ok then
				return { ok = false, reason = reason, state = trunkState(player, v) }
			end
			trunk[itemId] -= n
			if trunk[itemId] <= 0 then
				trunk[itemId] = nil
			end
			if not inv.addItem(player, itemId, n) then
				trunk[itemId] = (trunk[itemId] or 0) + n
				return { ok = false, reason = "full", state = trunkState(player, v) }
			end
		end
		return { ok = true, state = trunkState(player, v) }
	end)
	Net.on("VehicleRestore", function(player, id: string)
		local prof = data.get(player)
		local r = cfg.restore[id]
		if not prof or not r or prof.owned.vehicles[id] then
			return false, "owned"
		end
		if not (nearBay(player, 70) or nearGarage(player)) then
			return false, "range"
		end
		for _, part in r.partIds do
			if not prof.story.collected[part] then
				return false, "parts"
			end
		end
		if prof.scrap < r.scrap or prof.tokens < r.tokens then
			return false, "funds"
		end
		economy.spend(player, "scrap", r.scrap, "restore:" .. id)
		economy.spend(player, "tokens", r.tokens, "restore:" .. id)
		prof.owned.vehicles[id] = true
		Net.fire(player, "Radio", "radio.wrench", "r.margaret.done")
		return true, nil
	end)
	local TweenService = game:GetService("TweenService")
	local function groundBelow(pos: Vector3, ignore: { Instance }): RaycastResult?
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = ignore
		return Workspace:Raycast(pos, Vector3.new(0, -400, 0), params)
	end
	Net.on("HeliWinch", function(player)
		local v = occupied[player]
		local w = v and v.cfg.winch
		if not v or not w or v.winching or player:GetAttribute("VehicleRole") ~= "Winch" then
			return
		end
		if v.chassis.AssemblyLinearVelocity.Magnitude > 10 then
			return
		end
		local hook = v.model:FindFirstChild("WinchHook") :: BasePart?
		local from = hook and hook.Position or v.chassis.Position
		local best: Instance? = nil
		for _, t in CollectionService:GetTagged("WinchTarget") do
			local tp = t:IsA("Model") and t.PrimaryPart
			if
				tp
				and Vector3.new(tp.Position.X - from.X, 0, tp.Position.Z - from.Z).Magnitude <= w.range
				and from.Y - tp.Position.Y <= w.depth
				and from.Y > tp.Position.Y
			then
				best = t
			end
		end
		-- downed squadmates can be winched up too
		local downed: Player? = nil
		if not best then
			for _, p in Players:GetPlayers() do
				local r = rootOf(p)
				if
					p:GetAttribute("Downed")
					and r
					and Vector3.new(r.Position.X - from.X, 0, r.Position.Z - from.Z).Magnitude <= w.range
					and from.Y - r.Position.Y <= w.depth
				then
					downed = p
				end
			end
		end
		local target = best or (downed and downed.Character)
		if not target then
			return
		end
		v.winching = true
		Net.fireAll("VehicleFx", "winch", v.uid, target, w.seconds)
		task.delay(w.seconds, function()
			v.winching = false
			if v.dead or not target.Parent then
				return
			end
			if best then
				Vehicles.Winched:Fire(player, best)
				best:Destroy()
			elseif downed then
				for _, s in v.seats do
					if not s.Occupant and s:GetAttribute("Role") == "Passenger" then
						downed:SetAttribute("Downed", nil)
						downed:SetAttribute("BleedUntil", nil)
						seatPlayer(v, downed, s)
						break
					end
				end
			end
		end)
	end)
	Net.on("HeliFastRope", function(player)
		local v = occupied[player]
		local root = rootOf(player)
		local hum = humOf(player)
		if
			not v
			or v.cfg.class ~= "heli"
			or not root
			or not hum
			or player:GetAttribute("VehicleRole") ~= "Passenger"
		then
			return
		end
		if v.chassis.AssemblyLinearVelocity.Magnitude > cfg.air.fastRopeMaxSpeed then
			return
		end
		local hit = groundBelow(v.chassis.Position, { v.model, player.Character :: Instance })
		if not hit or v.chassis.Position.Y - hit.Position.Y > cfg.air.fastRopeMaxHeight then
			return
		end
		hum.Sit = false
		task.wait(0.1)
		local start = v.chassis.CFrame * CFrame.new(v.cfg.size[1] * 0.5 + 1.5, 0, 0)
		root.Anchored = true
		root.CFrame = start
		Net.fireAll("VehicleFx", "rope", start.Position, hit.Position, cfg.air.fastRopeSeconds)
		local tw = TweenService:Create(
			root,
			TweenInfo.new(cfg.air.fastRopeSeconds, Enum.EasingStyle.Linear),
			{ CFrame = CFrame.new(hit.Position + Vector3.new(0, 3, 0)) * start.Rotation }
		)
		tw:Play()
		tw.Completed:Wait()
		root.Anchored = false
	end)
	Net.on("HeliSling", function(player)
		local v = occupied[player]
		local sl = v and v.cfg.sling
		if not v or not sl or player:GetAttribute("VehicleRole") ~= "Driver" then
			return
		end
		if v.sling then
			v.sling:Destroy()
			v.sling = nil
			local slung = v.slung
			v.slung = nil
			if slung and not slung.dead then
				slung.model:SetAttribute("Slung", nil)
				local d = crew(slung).Driver
				pcall(function()
					slung.chassis:SetNetworkOwner(d)
				end)
			end
			return
		end
		local hookPart = v.model:FindFirstChild("SlingHook") :: BasePart?
		local hookAtt = hookPart and hookPart:FindFirstChild("Sling") :: Attachment?
		if not hookAtt then
			return
		end
		for _, o in vehicles do
			if
				o ~= v
				and o.cfg.class ~= "heli"
				and not o.dead
				and #occupants(o) == 0
				and (o.chassis.Position - hookAtt.WorldPosition).Magnitude <= sl.range
			then
				local att = Instance.new("Attachment")
				att.Name = "SlingPoint"
				att.Position = Vector3.new(0, o.cfg.size[2] * 0.3, 0)
				att.Parent = o.chassis
				local rope = Instance.new("RopeConstraint")
				rope.Attachment0, rope.Attachment1, rope.Length, rope.Visible = hookAtt, att, sl.length, true
				rope.Parent = v.chassis
				v.sling, v.slung = rope, o
				o.model:SetAttribute("Slung", true)
				release(o)
				pcall(function()
					o.chassis:SetNetworkOwner(player)
				end)
				break
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		occupied[p] = nil
		-- Phase E14: free yard vehicles leave with their owner (unless someone else is still aboard)
		yardLast[p] = nil
		local yv = yardVehicleOf(p)
		if yv and #occupants(yv) == 0 then
			yv.dead = true
			vehicles[yv.uid] = nil
			yv.model:Destroy()
		end
	end)

	-- simulation: turret slew, fuel, fires, crush, validation, state push, abandonment
	local acc, slow = 0, 0
	RunService.Heartbeat:Connect(Profile.wrap("S/Vehicle", function(dt)
		acc += dt
		slow += dt
		for _, v in vehicles do
			local t = v.cfg.turret
			if t and not v.dead then
				local rate = t.yawSpeed * (broken(v, "turretRing") and cfg.effects.turretBroken or 1) * dt
				local dy = (v.aimYaw - v.yaw + math.pi) % (2 * math.pi) - math.pi
				v.yaw += math.clamp(dy, -rate, rate)
				v.pitch += math.clamp(v.aimPitch - v.pitch, -rate, rate)
			end
		end
		if acc < 0.2 then
			return
		end
		local step = acc
		acc = 0
		for _, v in vehicles do
			if v.dead then
				continue
			end
			if v.cfg.turret then
				v.model:SetAttribute("TurretYaw", math.floor(v.yaw * 1000) / 1000)
				v.model:SetAttribute("TurretPitch", math.floor(v.pitch * 1000) / 1000)
			end
			local hasDriver = crew(v).Driver ~= nil
			if v.cfg.air then
				local maxRpm = (hasDriver and v.fuel > 0)
						and (broken(v, "engine") and cfg.air.autorotation or 1)
					or 0
				local pilot = crew(v).Driver
				local rate = step / (v.cfg.spool * (pilot and Perks.mult(pilot, "SpoolMult") or 1))
				v.rpm = v.rpm < maxRpm and math.min(maxRpm, v.rpm + rate)
					or math.max(maxRpm, v.rpm - rate * 0.5)
				local use = v.cfg.class == "plane" and math.clamp(v.throttle, 0.2, 1) or 1 -- planes burn with the throttle lever
				v.fuel = math.max(
					0,
					v.fuel - v.cfg.burn * v.rpm * use * step * (pilot and Perks.mult(pilot, "FuelMult") or 1)
				)
				-- hard landings / collisions: sudden loss of speed damages the airframe
				local vel = v.chassis.AssemblyLinearVelocity
				local drop = (v.lastVel - vel).Magnitude
				if drop > cfg.air.crashSpeedDrop and os.clock() - v.bornAt > cfg.air.spawnGrace then
					Vehicles.damage(v, (drop - cfg.air.crashSpeedDrop) * cfg.air.crashDamagePerStud, "crash")
				end
				v.lastVel = vel
				if v.dead then
					continue
				end
				if hasDriver then
					v.lastUsed = os.clock()
				end
			elseif hasDriver then
				v.fuel = math.max(0, v.fuel - v.cfg.burn * math.clamp(math.abs(v.throttle), 0.15, 1) * step)
				v.lastUsed = os.clock()
			end
			if broken(v, "fuelTank") then
				v.fuel = math.max(0, v.fuel - cfg.effects.fuelLeakPerSecond * step)
			end
			-- E31: tell the crew once when the tank runs dry, and how to fill it
			if v.fuel <= 0 and not v.fuelWarned then
				v.fuelWarned = true
				for _, p in crew(v) do
					Net.fire(p, "Notify", "veh.nofuel")
				end
			end
			if broken(v, "engine") then
				Vehicles.damage(v, cfg.effects.engineFireDps * step / (1 - v.cfg.armor), "fire")
			end
			if v.dead then
				continue
			end
			park(v, hasDriver, step)
			crushTick(v)
			validate(v, step)
			publishFlags(v)
		end
		if slow >= 0.25 then
			slow = 0
			for _, v in vehicles do
				if not v.dead then
					pushState(v)
					if
						#occupants(v) == 0
						and os.clock() - v.lastUsed > cfg.abandonSeconds
						and not onParkingBay(v)
					then
						v.dead = true
						vehicles[v.uid] = nil
						v.model:Destroy()
					end
				end
			end
		end
	end))
	-- commander spotting: marks infected ahead for every player's HUD
	task.spawn(function()
		while true do
			task.wait(cfg.crewBonus.spotInterval)
			for _, v in vehicles do
				if not v.dead and crew(v).Commander then
					for _, e in combat.nearby(v.chassis.Position, cfg.crewBonus.spotRadius) do
						if e.kind == "zombie" and e.model then
							e.model:SetAttribute(
								"SpottedUntil",
								Workspace:GetServerTimeNow() + cfg.crewBonus.spotInterval + 1.5
							)
						end
					end
				end
			end
		end
	end)
	log:info("vehicles ready")
end

return Vehicles
