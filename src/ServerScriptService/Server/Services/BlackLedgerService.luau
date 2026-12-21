--!strict
-- Phase E11: Black Ledger, AEGIS's automated security (Config/Facility.blackLedger). Server-authoritative turrets and
-- patrol drones: they only think while a player is near, lock on with a visible red laser (windup), then fire short
-- bursts at targets they can see. Shootable through CombatService (explosives do extra damage); destroyed units
-- respawn later when nobody is around. Never targets downed players, never shoots zombies, never PvP.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local Ledger = require(ServerStorage.ModelFactory.Ledger)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Ledger")
local BL = {}
BL.Deps = { "CombatService", "VitalsService", "WorldService" }

type Unit = {
	kind: string,
	cfg: any,
	home: CFrame,
	site: Vector3,
	ceiling: boolean,
	model: Model?,
	body: BasePart?,
	eye: BasePart?,
	laser: BasePart?,
	hp: number,
	dead: boolean,
	diedAt: number,
	state: string,
	t: number,
	shots: number,
	target: Player?,
	angle: number,
	entity: any,
}
local combat, vitals: any
local units: { Unit } = {}
local folder: Folder
local rng = Random.new()

function BL:Init(all)
	combat, vitals = all.CombatService, all.VitalsService
end

local function cfg(): any
	return Config.get("Facility").blackLedger
end

function BL.units(): { Unit }
	return units
end

local function rootOf(p: Player): BasePart?
	local ch = p.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or p:GetAttribute("Downed") then
		return nil
	end
	return ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function setLaser(u: Unit, to: Vector3?)
	local l, eye = u.laser, u.eye
	if not l or not eye then
		return
	end
	if not to then
		l.Transparency = 1
		return
	end
	local from = eye.Position
	local len = (to - from).Magnitude
	l.Size = Vector3.new(0.08, 0.08, len)
	l.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -len / 2)
	l.Transparency = u.state == "windup" and 0.4 or 0.75
end

local function spawnUnit(u: Unit)
	local model = u.kind == "turret" and Ledger.turret(folder, u.home, u.ceiling)
		or Ledger.drone(folder, u.home)
	u.model = model
	u.body = model:FindFirstChild("Body") :: BasePart
	u.eye = model:FindFirstChild("Eye") :: BasePart
	u.laser = model:FindFirstChild("Laser") :: BasePart
	u.hp, u.dead, u.state, u.target, u.shots = u.cfg.hp, false, "idle", nil, 0
	model:SetAttribute("Health", 1)
	local c = cfg()
	u.entity = combat.register({
		model = model,
		root = u.body,
		kind = "ledger",
		radius = u.kind == "turret" and 1.5 or 1.3,
		height = 2,
		headY = 99,
		armor = 0,
		immuneInSafe = false,
		rewards = { xp = u.cfg.xp, credits = u.cfg.credits },
		alive = function()
			return not u.dead
		end,
		takeDamage = function(amount: number, info: any): boolean
			if u.dead then
				return false
			end
			local mult = (info and (info.explosive or info.weapon == "crush")) and c.explosiveMult or 1
			u.hp -= amount * (1 - u.cfg.armor) * mult
			model:SetAttribute("Health", math.max(0, u.hp) / u.cfg.hp)
			if u.hp > 0 then
				return false
			end
			u.dead, u.diedAt = true, os.clock()
			combat.unregister(u.entity)
			setLaser(u, nil)
			local eye = u.eye
			if eye then
				eye.Color, eye.Material = Color3.fromRGB(40, 30, 30), Enum.Material.Metal
				local glow = eye:FindFirstChildOfClass("PointLight")
				if glow then
					glow.Enabled = false
				end
			end
			-- wreck: drones drop, turrets go limp; the model clears before a respawn
			if u.kind == "drone" and u.body then
				local hit =
					Workspace:Raycast(u.body.Position, Vector3.new(0, -40, 0), combat.rayParams({ model }))
				if hit then
					model:PivotTo(
						CFrame.new(hit.Position + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0.4, 0, 0.3)
					)
				end
			end
			task.delay(20, function()
				if u.model == model then
					model:Destroy()
					u.model = nil
				end
			end)
			return true
		end,
	})
end

local function canSee(u: Unit, p: Player, root: BasePart): boolean
	local eye = u.eye :: BasePart
	local to = root.Position - eye.Position
	if to.Magnitude > u.cfg.range then
		return false
	end
	local ignore: { Instance } = { u.model :: Model, folder }
	local z = Workspace:FindFirstChild("Zombies")
	if z then
		table.insert(ignore, z)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(eye.Position, to, params)
	return hit == nil or hit.Instance:IsDescendantOf(p.Character :: Model)
end

local function pickTarget(u: Unit): (Player?, BasePart?)
	local best, bestRoot, bestD = nil, nil, math.huge
	for _, p in Players:GetPlayers() do
		local r = rootOf(p)
		if r and u.eye then
			local d = (r.Position - (u.eye :: BasePart).Position).Magnitude
			if d < bestD and canSee(u, p, r) then
				best, bestRoot, bestD = p, r, d
			end
		end
	end
	return best, bestRoot
end

local function aim(u: Unit, at: Vector3)
	local body = u.body
	if not body or not u.model then
		return
	end
	if u.kind == "turret" then
		local pivot = body.Position
		local look =
			CFrame.lookAt(pivot, Vector3.new(at.X, math.clamp(at.Y, pivot.Y - 60, pivot.Y + 20), at.Z))
		local delta = look * body.CFrame:Inverse()
		for _, name in { "Body", "Plate", "Barrel", "Eye" } do
			for _, c in u.model:GetChildren() do
				if c.Name == name and c:IsA("BasePart") then
					c.CFrame = delta * c.CFrame
				end
			end
		end
	end
end

local function fire(u: Unit, p: Player, root: BasePart)
	local eye = u.eye :: BasePart
	local d = (root.Position - eye.Position).Magnitude
	local moving = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 18
	local chance = math.clamp(0.9 - (d / u.cfg.range) * 0.5 - (moving and 0.2 or 0) - u.cfg.spread, 0.2, 0.9)
	-- muzzle flash
	local glow = eye:FindFirstChildOfClass("PointLight")
	if glow then
		glow.Brightness = 4
		task.delay(0.06, function()
			glow.Brightness = 1
		end)
	end
	if rng:NextNumber() < chance then
		vitals.damage(p, u.cfg.damage, eye.Position, "ledger")
	end
end

local function think(u: Unit, now: number, dt: number)
	local c = cfg()
	if u.dead then
		if now - u.diedAt >= c.respawn then
			for _, p in Players:GetPlayers() do
				local r = rootOf(p)
				if r and (r.Position - u.site).Magnitude < c.activeRange then
					return
				end
			end
			spawnUnit(u)
		end
		return
	end
	local awake = false
	for _, p in Players:GetPlayers() do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and (r.Position - u.site).Magnitude < c.activeRange then
			awake = true
			break
		end
	end
	if not awake then
		if u.state ~= "idle" then
			u.state, u.target = "idle", nil
			setLaser(u, nil)
		end
		return
	end
	-- drones patrol a circle around their site, facing their target (or along the path)
	if u.kind == "drone" and u.model then
		u.angle += u.cfg.speed * dt
		local pos = u.home.Position
			+ Vector3.new(
				math.cos(u.angle) * u.cfg.orbit,
				math.sin(now * 1.3) * 0.6,
				math.sin(u.angle) * u.cfg.orbit
			)
		local tr = u.target and rootOf(u.target)
		local face = tr and tr.Position or pos + Vector3.new(-math.sin(u.angle), 0, math.cos(u.angle))
		u.model:PivotTo(CFrame.lookAt(pos, Vector3.new(face.X, pos.Y, face.Z)))
	end
	local root = u.target and rootOf(u.target)
	if u.state == "idle" then
		local p, r = pickTarget(u)
		if p and r then
			u.state, u.t, u.target = "windup", now, p
			aim(u, r.Position)
			setLaser(u, r.Position)
		end
	elseif u.state == "windup" then
		if not root or not canSee(u, u.target :: Player, root) then
			u.state, u.target = "idle", nil
			setLaser(u, nil)
			return
		end
		aim(u, root.Position)
		setLaser(u, root.Position)
		if now - u.t >= u.cfg.windup then
			u.state, u.t, u.shots = "fire", now - u.cfg.interval, 0
		end
	elseif u.state == "fire" then
		if not root or not canSee(u, u.target :: Player, root) then
			u.state, u.t = "rest", now
			setLaser(u, nil)
			return
		end
		aim(u, root.Position)
		setLaser(u, root.Position)
		if now - u.t >= u.cfg.interval then
			u.t = now
			u.shots += 1
			fire(u, u.target :: Player, root)
			if u.shots >= u.cfg.burst then
				u.state, u.t = "rest", now
				setLaser(u, nil)
			end
		end
	elseif u.state == "rest" then
		if now - u.t >= u.cfg.rest then
			u.state, u.target = "idle", nil
		end
	end
end

function BL:Start()
	folder = Instance.new("Folder")
	folder.Name = "BlackLedger"
	folder.Parent = Workspace
	local c = cfg()
	local hallH = Config.get("Facility").hall[2]
	for _, s in c.sites do
		local site = Pois.get(s.site)
		if not site then
			log:warn("unknown site", s.site)
			continue
		end
		local floor = s.surface and Vector3.new(site.X, 0, site.Z) or site
		if s.surface then
			local hit = Workspace:Raycast(site + Vector3.new(0, 120, 0), Vector3.new(0, -260, 0))
			floor = hit and hit.Position or floor
		end
		for _, off in s.turrets do
			local at = floor + Vector3.new(off[1], 0, off[2])
			local home = s.surface and CFrame.new(at) or CFrame.new(at + Vector3.new(0, hallH - 0.2, 0))
			table.insert(
				units,
				{
					kind = "turret",
					cfg = c.turret,
					home = home,
					site = floor,
					ceiling = not s.surface,
					hp = 0,
					dead = false,
					diedAt = 0,
					state = "idle",
					t = 0,
					shots = 0,
					angle = 0,
				} :: any
			)
		end
		for i = 1, s.drones do
			local home = CFrame.new(floor + Vector3.new(0, c.drone.height, 0))
			table.insert(
				units,
				{
					kind = "drone",
					cfg = c.drone,
					home = home,
					site = floor,
					ceiling = false,
					hp = 0,
					dead = false,
					diedAt = 0,
					state = "idle",
					t = 0,
					shots = 0,
					angle = (i - 1) * math.pi,
				} :: any
			)
		end
	end
	for _, u in units do
		spawnUnit(u)
	end
	log:info("black ledger units: %d", #units)
	local acc = 0
	game:GetService("RunService").Heartbeat:Connect(Profile.wrap("S/BlackLedger", function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		local now = os.clock()
		for _, u in units do
			think(u, now, acc)
		end
		acc = 0
	end))
end

return BL
