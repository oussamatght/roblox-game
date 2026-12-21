--!strict
-- Phase E6a: doors, safe houses and shelter presence (Config.Shelter).
-- Doors (tag "Door", built by ModelFactory/Buildings): any player toggles one; it swings on its hinge; zombies pressed
-- against a closed door bash it until it bursts open and stays open for a while.
-- Safe houses (tag "Safehouse", WorldChunks/Shelters): secured per server by holding the outside prompt with no
-- living infected nearby (reward once per player per house per session). Secured houses unlock their bed (heal,
-- cooldown), stash (your warehouse) and supply cache, and shelter whoever is inside (player attribute InShelter:
-- zombie AI ignores you, fast travel works). Players inside any building also get the Indoors attribute (weather
-- events read it).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local ShelterLogic = require(Shared.Logic.Shelter)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Shelter")
local Shelter = {}
Shelter.Deps = {
	"WorldService",
	"InteractService",
	"ZombieService",
	"VitalsService",
	"SurvivalService",
	"ProgressionService",
	"EconomyService",
}

local interact, zs, vitals, survival, prog, econ: any
type Door = {
	panel: BasePart,
	hinge: CFrame,
	width: number,
	open: boolean,
	hp: number,
	brokenUntil: number,
	nextToggle: number,
}
local doors: { [BasePart]: Door } = {}
local houses: { [string]: Model } = {}
local secured: { [string]: boolean } = {}
local rewarded: { [Player]: { [string]: boolean } } = {}
local restReady: { [Player]: number } = {}
local buildings: { { cf: CFrame, half: Vector3 } } = {}

function Shelter:Init(all)
	interact, zs, vitals, survival, prog, econ =
		all.InteractService,
		all.ZombieService,
		all.VitalsService,
		all.SurvivalService,
		all.ProgressionService,
		all.EconomyService
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- doors ---------------------------------------------------------------------------------------------------------

local function setDoor(d: Door, open: boolean)
	local dc = Config.get("Shelter").door
	d.open = open
	local target = if open
		then d.hinge * CFrame.Angles(0, math.rad(dc.angle), 0) * CFrame.new(d.width / 2, 0, 0)
		else d.hinge * CFrame.new(d.width / 2, 0, 0)
	TweenService:Create(d.panel, TweenInfo.new(dc.swing, Enum.EasingStyle.Quad), { CFrame = target }):Play()
	d.panel:SetAttribute("Open", open)
	local broken = d.brokenUntil > os.clock()
	d.panel:SetAttribute("Broken", broken)
	d.panel:SetAttribute(
		"ActionKey",
		if broken then "door.broken" elseif open then "door.close" else "door.open"
	)
end

function Shelter.toggleDoor(player: Player?, panel: BasePart): (boolean, string?)
	local d = doors[panel]
	if not d then
		return false, "door"
	end
	local now = os.clock()
	if now < d.nextToggle then
		return false, "busy"
	end
	if d.open and d.brokenUntil > now then
		if player then
			Net.fire(player, "Notify", "door.brokenNotify")
		end
		return false, "broken"
	end
	d.nextToggle = now + Config.get("Shelter").door.toggleCooldown
	if not d.open then
		d.hp = Config.get("Shelter").door.hp -- a door closed again is whole again
	end
	setDoor(d, not d.open)
	return true, nil
end

local function hookDoor(panel: Instance)
	if not panel:IsA("BasePart") or doors[panel] then
		return
	end
	local hinge = panel:GetAttribute("Hinge")
	if typeof(hinge) ~= "CFrame" then
		return
	end
	doors[panel] = {
		panel = panel,
		hinge = hinge,
		width = panel.Size.X,
		open = false,
		hp = Config.get("Shelter").door.hp,
		brokenUntil = 0,
		nextToggle = 0,
	}
	local pp = panel:FindFirstChildOfClass("ProximityPrompt")
	if pp then
		pp.Triggered:Connect(function(player)
			Shelter.toggleDoor(player, panel)
		end)
	end
end

local function bashTick(dt: number)
	local dc = Config.get("Shelter").door
	local now = os.clock()
	local positions = {}
	for _, z in zs.all() do
		if z.hp > 0 and z.root and z.root.Parent then
			table.insert(positions, z.root.Position)
		end
	end
	for _, d in doors do
		if d.brokenUntil > 0 and d.brokenUntil <= now and d.panel:GetAttribute("Broken") then
			d.panel:SetAttribute("Broken", false)
			d.panel:SetAttribute("ActionKey", if d.open then "door.close" else "door.open")
		end
		if not d.open and #positions > 0 then
			local at = d.panel.Position
			local n = 0
			for _, p in positions do
				if
					(Vector3.new(p.X - at.X, 0, p.Z - at.Z)).Magnitude <= dc.bashRange
					and math.abs(p.Y - at.Y) < 8
				then
					n += 1
				end
			end
			if n > 0 then
				d.hp = ShelterLogic.bash(d.hp, n, dc.bashPerZombie, dt)
				if d.hp <= 0 then
					d.brokenUntil = now + dc.brokenFor
					d.hp = dc.hp
					setDoor(d, true)
				end
			end
		end
	end
end

-- safe houses ---------------------------------------------------------------------------------------------------

local function houseCfg(id: string): any?
	for _, sh in Config.get("Shelter").safehouses do
		if sh.id == id then
			return sh
		end
	end
	return nil
end

function Shelter.isSecured(id: string): boolean
	return secured[id] == true
end

-- Phase E9: respawn spots inside secured safe houses (next to the bed / rest point, else the house pivot).
function Shelter.securedSpots(): { Vector3 }
	local out = {}
	for id, m in houses do
		if secured[id] then
			local spot: Vector3 = m:GetPivot().Position + Vector3.new(0, 3, 0)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d:GetAttribute("InteractId") == "SafehouseRest" then
					spot = d.Position + Vector3.new(0, 0.5, 0) -- the rest point is ~3 studs above the floor, like a root part
					break
				end
			end
			table.insert(out, spot)
		end
	end
	return out
end

local function applySecured(id: string)
	local m = houses[id]
	if not m then
		return
	end
	m:SetAttribute("Secured", true)
	local lamp = m:FindFirstChild("StatusLamp") :: BasePart?
	if lamp then
		lamp.Color = Color3.fromRGB(60, 200, 90)
		local glow = lamp:FindFirstChild("Glow") :: PointLight?
		if glow then
			glow.Color = lamp.Color
		end
	end
	for _, c in CollectionService:GetTagged("SupplyCacheModel") do
		if c:GetAttribute("Safehouse") == id then
			c:SetAttribute("Locked", nil)
		end
	end
end

-- Secures a house. force = admin/test (skips the infected check and the reward).
function Shelter.secure(player: Player?, id: string, force: boolean?): (boolean, string?)
	local sh, m = houseCfg(id), houses[id]
	if not sh or not m then
		return false, "unknown"
	end
	if secured[id] then
		return false, "already"
	end
	local cfg = Config.get("Shelter")
	if not force then
		local centre = (m.PrimaryPart :: BasePart).Position
		local dists = {}
		for _, z in zs.all() do
			if z.hp > 0 and z.root then
				table.insert(dists, (z.root.Position - centre).Magnitude)
			end
		end
		if not ShelterLogic.canSecure(dists, cfg.secure.clearRadius) then
			if player then
				Net.fire(player, "Notify", "shelter.hostiles")
			end
			return false, "hostiles"
		end
	end
	secured[id] = true
	applySecured(id)
	log:info("%s secured by %s", id, player and player.Name or "admin")
	if player and not force then
		local got = rewarded[player] or {}
		rewarded[player] = got
		if not got[id] then
			got[id] = true
			prog.addXp(player, cfg.secure.xp, "safehouse")
			econ.add(player, "credits", cfg.secure.credits, "safehouse")
		end
	end
	for _, p in Players:GetPlayers() do
		Net.fire(p, "Notify", "shelter.securedNotify", { name = sh.locKey })
	end
	return true, nil
end

local function houseOf(part: Instance): string?
	local id = part:GetAttribute("Safehouse")
	return if typeof(id) == "string" then id else nil
end

local function rest(player: Player, id: string)
	local now = os.clock()
	local cfg = Config.get("Shelter").rest
	if (restReady[player] or 0) > now then
		Net.fire(player, "Notify", "shelter.restWait", { s = math.ceil(restReady[player] - now) })
		return
	end
	restReady[player] = now + cfg.cooldown
	vitals.heal(player, cfg.heal)
	survival.stopBleeding(player)
	Net.fire(player, "Notify", "shelter.rested")
	log:info("%s rested at %s", player.Name, id)
end

-- presence --------------------------------------------------------------------------------------------------------

local function shelterAt(pos: Vector3): string?
	local zones = Config.get("Zones")
	for _, sh in Config.get("Shelter").safehouses do
		if secured[sh.id] then
			local x, z = ShelterLogic.world(zones, sh.zone, sh.pos)
			if ShelterLogic.inRect(x, z, sh.w, sh.d, pos.X, pos.Z, -0.5) and pos.Y < 14 then
				return sh.id
			end
		end
	end
	return nil
end

local function indoors(pos: Vector3): boolean
	for _, b in buildings do
		local l = b.cf:PointToObjectSpace(pos)
		if
			math.abs(l.X) <= b.half.X
			and math.abs(l.Z) <= b.half.Z
			and l.Y <= b.half.Y
			and l.Y >= -b.half.Y
		then
			return true
		end
	end
	return false
end

function Shelter:Start()
	for _, p in CollectionService:GetTagged("Door") do
		hookDoor(p)
	end
	CollectionService:GetInstanceAddedSignal("Door"):Connect(hookDoor)
	for _, m in CollectionService:GetTagged("Safehouse") do
		local id = m:GetAttribute("Safehouse")
		if typeof(id) == "string" and m:IsA("Model") then
			houses[id] = m
		end
	end
	for _, m in CollectionService:GetTagged("Building") do
		if m:IsA("Model") then
			local cf, size = m:GetBoundingBox()
			table.insert(buildings, { cf = cf, half = size / 2 })
		end
	end
	interact.Interacted:Connect(function(player: Player, id: string, part: BasePart)
		local house = houseOf(part)
		if not house then
			return
		end
		if id == "SafehouseSecure" then
			if secured[house] then
				Net.fire(player, "Notify", "shelter.already")
			else
				Shelter.secure(player, house)
			end
		elseif id == "SafehouseRest" or id == "SafehouseStash" then
			if not secured[house] then
				Net.fire(player, "Notify", "shelter.locked")
			elseif id == "SafehouseRest" then
				rest(player, house)
			else
				Net.fire(player, "OpenScreen", "Warehouse", "SafehouseStash")
			end
		end
	end)
	task.spawn(function()
		local dc = Config.get("Shelter").door
		local last = os.clock()
		while true do
			task.wait(dc.tick)
			local now = os.clock()
			bashTick(now - last)
			last = now
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, p in Players:GetPlayers() do
				local root = rootOf(p)
				if root then
					local sh = shelterAt(root.Position)
					if p:GetAttribute("Shelter") ~= sh then
						p:SetAttribute("Shelter", sh)
						p:SetAttribute("InShelter", sh ~= nil)
					end
					local inside = sh ~= nil or indoors(root.Position)
					if p:GetAttribute("Indoors") ~= inside then
						p:SetAttribute("Indoors", inside)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		rewarded[p] = nil
		restReady[p] = nil
	end)
end

return Shelter
