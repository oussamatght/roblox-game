--!strict
-- Phase E42: world checkpoints (Config/Checkpoints). One flag per campaign world, built procedurally (no asset ids).
--   * Holding its prompt saves the player's spot (profile.checkpoint) and writes the save within seconds.
--   * On the next join the player starts at the saved checkpoint, if that world is still open to them.
--   * After a mission the campaign guide (beam, edge arrow, map) points to the world's checkpoint until it is used
--     (WorldProgressionService.nextStep asks `Checkpoint.guideFor`).
-- E65: three more flags per world (cfg.more: at the landmark, at the survivors, at the horror gate). A flag lights up
-- for a player who comes near it (profile.story.flags["<world>:<kind>"]); its prompt saves, heals and opens the list
-- of found flags to travel to. Dying in a world brings you back at the closest flag you found there.
--   * DeathService asks `respawnAt`: dying in the world of your checkpoint brings you back at it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local Wonders = require(Shared.Logic.Wonders)
local Frontiers = require(Shared.Logic.Frontiers)
local Shapes = require(Shared.Models.Shapes)
local OpenGround = require(script.Parent.Parent.Lib.OpenGround)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Checkpoint")
local Checkpoint = {}
Checkpoint.Deps = {
	"DataService",
	"WorldProgressionService",
	"MissionService",
	"ZoneService",
	"AntiExploitService",
	"EconomyService",
	"ProgressionService",
	"VitalsService",
}
Checkpoint.Saved = Signal.new() -- (player, worldId)

local data, campaign, missions, zones, anti, econ, prog, vitals: any
type Flag = { id: string, world: number, kind: string, at: Vector3, model: Model, nameKey: string }
local flags: { [string]: Flag } = {} -- "<world>:<kind>", all 72 of them
local byWorld: { [number]: { Flag } } = {}
local rested: { [Player]: number } = {}
local travelled: { [Player]: number } = {}
local spots: { [number]: Vector3 } = {} -- world -> where the flag stands (ground level)
local guide: { [Player]: number } = {} -- world whose checkpoint the guide points to
local placed: { [Player]: boolean } = {} -- first character of the session already handled
local conns: { RBXScriptConnection } = {}
local folder: Folder? = nil

function Checkpoint:Init(all)
	econ, prog, vitals = all.EconomyService, all.ProgressionService, all.VitalsService
	data, campaign, missions, zones, anti =
		all.DataService,
		all.WorldProgressionService,
		all.MissionService,
		all.ZoneService,
		all.AntiExploitService
end

local function cfg(): any
	return Config.get("Checkpoints")
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function worldAt(pos: Vector3): number?
	local id = zones.zoneAt(pos)
	local z = id and Config.get("Zones")[id]
	return z and z.world or nil
end

-- E43: the open-ground search moved to Lib/OpenGround (also used for the underground entrances)
local function groundNear(at: Vector3): Vector3
	return OpenGround.near(at, cfg().groundSearch, { "Checkpoints" })
end

-- the little camp beside a flag: fire with stones and logs, bedroll, crate
local function camp(m: Model, at: Vector3)
	local holder = Instance.new("Model")
	holder.Name = "Camp"
	local v, rgb, M = Shapes.v, Shapes.rgb, Enum.Material
	for i = 0, 6 do
		local a = i / 7 * math.pi * 2
		Shapes.part(
			holder,
			v(0.8, 0.6, 0.7),
			v(-4 + math.sin(a) * 1.3, 0.3, math.cos(a) * 1.3),
			rgb(110, 108, 102),
			M.Slate,
			{
				rot = v(0, i * 50, 8),
				solid = false,
			}
		)
	end
	for i = 0, 2 do
		Shapes.log(holder, 0.18, 2, v(-4, 0.5, 0), "X", rgb(74, 52, 34), M.Wood, { solid = false }).CFrame *= CFrame.Angles(
			0,
			i * 1.05,
			0.25
		)
	end
	local ember = Shapes.part(holder, v(0.9, 0.3, 0.9), v(-4, 0.35, 0), rgb(255, 120, 40), M.Neon, {
		solid = false,
		light = { 16, 1.4, rgb(255, 170, 90) },
	})
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = 3, 5
	fire.Parent = ember
	Shapes.part(
		holder,
		v(2, 0.35, 5),
		v(-4, 0.2, 4.4),
		rgb(84, 92, 62),
		M.Fabric,
		{ solid = false, rot = v(0, 80, 0) }
	)
	Shapes.part(
		holder,
		v(1.8, 0.5, 1),
		v(-6.2, 0.4, 4),
		rgb(150, 140, 110),
		M.Fabric,
		{ solid = false, rot = v(0, 80, 0) }
	)
	Shapes.crate(holder, v(-1.4, 0, 3.6), 1.6, nil, 20)
	holder.WorldPivot = CFrame.new()
	holder:PivotTo(CFrame.new(at))
	holder.Parent = m
end

-- the flag: base slab, pole, cloth, lamp (procedural); E65: a campfire and a bedroll beside it
local function build(worldId: number, at: Vector3, kind: string): Model
	local m = Instance.new("Model")
	m.Name = "Checkpoint_" .. worldId .. (if kind == "start" then "" else "_" .. kind)
	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat
		p.Anchored, p.CanCollide, p.CastShadow = true, name == "Base" or name == "Pole", false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local base = part(
		"Base",
		Vector3.new(4, 0.6, 4),
		CFrame.new(at + Vector3.new(0, 0.3, 0)),
		Color3.fromRGB(60, 62, 58),
		Enum.Material.Concrete
	)
	part(
		"Pole",
		Vector3.new(0.4, 9, 0.4),
		CFrame.new(at + Vector3.new(0, 5.1, 0)),
		Color3.fromRGB(170, 170, 165),
		Enum.Material.Metal
	)
	part(
		"Cloth",
		Vector3.new(3.2, 2, 0.1),
		CFrame.new(at + Vector3.new(1.8, 8.4, 0)),
		Color3.fromRGB(235, 175, 40),
		Enum.Material.Fabric
	)
	local lamp = part(
		"Lamp",
		Vector3.new(0.8, 0.8, 0.8),
		CFrame.new(at + Vector3.new(0, 10, 0)),
		Color3.fromRGB(255, 210, 90),
		Enum.Material.Neon
	)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color = 18, 1.5, Color3.fromRGB(255, 210, 120)
	light.Parent = lamp
	-- the prompt sits on the base; InteractController localizes it from these attributes
	base:SetAttribute("LocKey", "checkpoint.name")
	base:SetAttribute("ActionKey", "checkpoint.use")
	base:SetAttribute("CheckpointWorld", worldId)
	m:SetAttribute("Flag", Wonders.flagId(worldId, kind))
	camp(m, at)
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "CheckpointPrompt"
	pp.HoldDuration = cfg().promptHold
	pp.MaxActivationDistance = cfg().promptRange
	pp.RequiresLineOfSight = false
	pp.UIOffset = Vector2.new(0, 40)
	pp.Parent = base
	m.PrimaryPart = base
	CollectionService:AddTag(m, "Checkpoint")
	return m
end

function Checkpoint.spotOf(worldId: number, kind: string?): Vector3?
	if kind and kind ~= "start" then
		local f = flags[Wonders.flagId(worldId, kind)]
		return f and f.at
	end
	return spots[worldId]
end

local function foundOf(player: Player): { [string]: boolean }?
	local prof = data.get(player)
	if not prof then
		return nil
	end
	prof.story.flags = prof.story.flags or {}
	return prof.story.flags
end

local function toast(player: Player, key: string, args: any?)
	Net.fire(player, "Notify", key, args)
end

-- a flag is found by coming near it; the landmark pays a little the first time
local function find(player: Player, f: Flag)
	local found = foundOf(player)
	if not found or found[f.id] then
		return
	end
	found[f.id] = true
	local n = 0
	for _ in found do
		n += 1
	end
	if f.kind == "wonder" then
		local w = Wonders.ofWorld(Config.get("Wonders"), f.world)
		local r = Config.get("Wonders").reward
		econ.add(player, "credits", r.credits, "wonder")
		prog.addXp(player, r.xp, "wonder")
		toast(player, "wonder.found", { name = "wonder." .. w.art, credits = r.credits })
		toast(player, "wonder." .. w.art .. ".d")
	else
		toast(player, "checkpoint.found", { name = f.nameKey, n = n, total = Checkpoint.total() })
	end
end

function Checkpoint.total(): number
	local n = 0
	for _ in flags do
		n += 1
	end
	return n
end

-- the guide target for this player (WorldProgressionService.nextStep): { world, pos } or nil
function Checkpoint.guideFor(player: Player): any?
	local w = guide[player]
	if w and spots[w] then
		return { kind = "checkpoint", world = w, pos = spots[w] }
	end
	return nil
end

local function savedOf(player: Player): any?
	local prof = data.get(player)
	local c = prof and prof.checkpoint
	if c and type(c.world) == "number" and c.world > 0 then
		return c
	end
	return nil
end

-- DeathService: where to come back after dying at `deathPos` (nil = the normal rule)
function Checkpoint.respawnAt(player: Player, deathPos: Vector3?): Vector3?
	if not cfg().respawnInWorld or not deathPos then
		return nil
	end
	local c = savedOf(player)
	if not c or worldAt(deathPos) ~= c.world or not campaign.unlocked(player, c.world) then
		return nil
	end
	-- E65: the closest flag of this world that you have found (at least the saved one)
	local best, bestD = Vector3.new(c.x, c.y, c.z), (Vector3.new(c.x, c.y, c.z) - deathPos).Magnitude
	local found = foundOf(player) or {}
	for _, f in byWorld[c.world] or {} do
		local d = (f.at - deathPos).Magnitude
		if found[f.id] and d < bestD then
			best, bestD = f.at, d
		end
	end
	return best + Vector3.new(0, 3, 0)
end

function Checkpoint.use(player: Player, worldId: number, kind: string?): boolean
	local at = Checkpoint.spotOf(worldId, kind)
	local prof = data.get(player)
	local root = rootOf(player)
	if not at or not prof or not root then
		return false
	end
	if (root.Position - at).Magnitude > cfg().promptRange + 6 or not campaign.unlocked(player, worldId) then
		return false
	end
	prof.checkpoint = { world = worldId, x = at.X, y = at.Y, z = at.Z }
	data.saveSoon(player)
	local had = guide[player]
	guide[player] = nil
	toast(player, "checkpoint.saved", { world = worldId })
	local f = flags[Wonders.flagId(worldId, kind or "start")]
	if f then
		find(player, f)
	end
	-- rest: healed, once a minute
	if os.clock() - (rested[player] or -1e9) > cfg().rest.every and not player:GetAttribute("Downed") then
		rested[player] = os.clock()
		vitals.heal(player, 1000)
	end
	if had then
		campaign.refresh(player) -- the guide moves on to the next mission
	end
	Checkpoint.Saved:Fire(player, worldId)
	return true
end

-- the flags a player has found, for the travel list
local function listFor(player: Player): any
	local found = foundOf(player) or {}
	local out = {}
	for w = 1, Config.get("Campaign").finalWorld do
		for _, f in byWorld[w] or {} do
			table.insert(out, {
				id = f.id,
				world = w,
				kind = f.kind,
				nameKey = f.nameKey,
				found = found[f.id] == true,
				open = campaign.unlocked(player, w),
			})
		end
	end
	return out
end

local function nearFlag(pos: Vector3): boolean
	-- by distance only: a flag may stand just outside the edge of its world
	for _, f in flags do
		if (f.at - pos).Magnitude <= cfg().promptRange + 6 then
			return true
		end
	end
	return false
end

-- from flag to flag. Every rule is checked here: found, open world, standing at a flag, calm, on foot
function Checkpoint.travel(player: Player, id: string): (boolean, string?)
	local f, root, found = flags[id], rootOf(player), foundOf(player)
	if not f or not root or not found then
		return false, "unknown"
	end
	if not found[id] then
		return false, "unfound"
	end
	if not campaign.unlocked(player, f.world) then
		return false, "locked"
	end
	if
		player:GetAttribute("Downed")
		or player:GetAttribute("VehicleRole")
		or player:GetAttribute("Carrying")
		or player:GetAttribute("Trial")
		or player:GetAttribute("HorrorSite")
		or player:GetAttribute("Chapter")
	then
		return false, "busy"
	end
	if not nearFlag(root.Position) then
		return false, "far"
	end
	if os.clock() - (travelled[player] or -1e9) < cfg().travel.cooldown then
		return false, "cooldown"
	end
	local zombies = Workspace:FindFirstChild("Zombies")
	for _, z in if zombies then zombies:GetChildren() else {} do
		local r = z:IsA("Model") and z.PrimaryPart
		if
			r
			and (z:GetAttribute("Health") or 1) :: number > 0
			and (r.Position - root.Position).Magnitude < cfg().travel.calm
		then
			return false, "danger"
		end
	end
	travelled[player] = os.clock()
	anti.exempt(player, 4)
	pcall(function()
		player:RequestStreamAroundAsync(f.at, 4)
	end)
	local char = player.Character
	if char and char.Parent then
		char:PivotTo(CFrame.new(f.at + Vector3.new(4, 3.2, 0)))
	end
	return true, nil
end

-- first character of the session: start at the saved checkpoint
local function onFirstCharacter(player: Player, char: Model)
	task.wait(cfg().joinDelay)
	local t0 = os.clock()
	while player.Parent and not data.get(player) and os.clock() - t0 < 15 do
		task.wait(0.5)
	end
	if player.Character ~= char then
		return
	end
	local c = savedOf(player)
	if not c or not campaign.unlocked(player, c.world) then
		return
	end
	anti.exempt(player, 3)
	char:PivotTo(CFrame.new(c.x, c.y + 3, c.z))
	Net.fire(player, "Notify", "checkpoint.back", { world = c.world })
end

local function put(parent: Instance, worldId: number, kind: string, at: Vector3, nameKey: string)
	local m = build(worldId, at, kind)
	local id = Wonders.flagId(worldId, kind)
	local f: Flag = { id = id, world = worldId, kind = kind, at = at, model = m, nameKey = nameKey }
	flags[id] = f
	byWorld[worldId] = byWorld[worldId] or {}
	table.insert(byWorld[worldId], f)
	m.Parent = parent
	local pp = (m.PrimaryPart :: BasePart):FindFirstChild("CheckpointPrompt") :: ProximityPrompt
	table.insert(
		conns,
		pp.Triggered:Connect(function(player: Player)
			if Checkpoint.use(player, worldId, kind) then
				Net.fire(player, "OpenScreen", "Checkpoints", id)
			end
		end)
	)
end

local watching = false
function Checkpoint:Start()
	local f = Instance.new("Folder")
	f.Name = "Checkpoints"
	f.Parent = Workspace
	folder = f
	for worldId, w in cfg().worlds do
		local poi = Pois.get(w.poi)
		if not poi then
			log:warn("checkpoint poi not found", worldId, w.poi)
			continue
		end
		local o = cfg().offset
		local at = groundNear(poi + Vector3.new(o[1], o[2], o[3]))
		spots[worldId] = at
		put(f, worldId, "start", at, "checkpoint.k.start")
		-- E65: the other flags of this world
		local wonder = Wonders.ofWorld(Config.get("Wonders"), worldId)
		for _, k in cfg().more do
			local place = Pois.get(Wonders.poi(k, worldId))
			if not place then
				log:warn("checkpoint place not found", worldId, k.id)
				continue
			end
			local spot = Wonders.spot(k, worldId)
			local off = Vector3.new(spot.offset[1], spot.offset[2], spot.offset[3])
			if k.id == "wonder" and wonder then
				off = CFrame.Angles(0, math.rad(wonder.yaw), 0):VectorToWorldSpace(off)
			end
			put(f, worldId, k.id, groundNear(place + off), spot.nameKey)
		end
		-- E67: the fifth flag, on the square of the world's frontier
		local fr = Config.get("Frontiers")
		local site = Frontiers.ofWorld(fr, worldId)
		if site then
			local x, z = Frontiers.toWorld(site, fr.spots.flag[1], fr.spots.flag[2])
			put(f, worldId, fr.checkpoint.id, groundNear(Vector3.new(x, 0, z)), fr.checkpoint.nameKey)
		end
	end
	Net.on("CheckpointList", listFor)
	Net.on("CheckpointTravel", function(player: Player, id: string)
		local ok, why = Checkpoint.travel(player, id)
		return { ok = ok, reason = why }
	end)
	-- finding flags by walking past them
	watching = true
	task.spawn(function()
		while watching do
			task.wait(1)
			for _, p in Players:GetPlayers() do
				local root = rootOf(p)
				if root then
					for _, fl in flags do
						if
							(fl.at - root.Position).Magnitude < cfg().travel.find
							and campaign.unlocked(p, fl.world)
						then
							find(p, fl)
						end
					end
				end
			end
		end
	end)
	if campaign.setCheckpoints then
		campaign.setCheckpoints(Checkpoint)
	end
	-- after a mission: guide to the world's checkpoint unless the player already saved there
	table.insert(
		conns,
		missions.Completed:Connect(function(missionId: string, players: { Player })
			if not cfg().guideAfterMission then
				return
			end
			local w = campaign.worldOfMission(missionId)
			if not w or not spots[w] then
				return
			end
			for _, p in players do
				local c = savedOf(p)
				if not (c and c.world == w) then
					guide[p] = w
					campaign.refresh(p)
				end
			end
		end)
	)
	table.insert(
		conns,
		missions.Started:Connect(function(_id: string, players: { Player })
			for _, p in players do
				guide[p] = nil
			end
		end)
	)
	local function hook(p: Player)
		table.insert(
			conns,
			p.CharacterAdded:Connect(function(char)
				if not placed[p] then
					placed[p] = true
					task.spawn(onFirstCharacter, p, char)
				end
			end)
		)
		if p.Character and not placed[p] then
			placed[p] = true
			task.spawn(onFirstCharacter, p, p.Character)
		end
	end
	table.insert(conns, Players.PlayerAdded:Connect(hook))
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			guide[p], placed[p] = nil, nil
			rested[p], travelled[p] = nil, nil
		end)
	)
end

function Checkpoint:Destroy()
	watching = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	if folder then
		folder:Destroy()
		folder = nil
	end
end

-- E42 Studio admin: send the guide to a world's checkpoint / forget the saved one
function Checkpoint.testGuide(player: Player, worldId: number?)
	guide[player] = worldId
	campaign.refresh(player)
end

return Checkpoint
