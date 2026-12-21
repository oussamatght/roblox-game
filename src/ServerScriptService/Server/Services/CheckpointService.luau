--!strict
-- Phase E42: world checkpoints (Config/Checkpoints). One flag per campaign world, built procedurally (no asset ids).
--   * Holding its prompt saves the player's spot (profile.checkpoint) and writes the save within seconds.
--   * On the next join the player starts at the saved checkpoint, if that world is still open to them.
--   * After a mission the campaign guide (beam, edge arrow, map) points to the world's checkpoint until it is used
--     (WorldProgressionService.nextStep asks `Checkpoint.guideFor`).
--   * DeathService asks `respawnAt`: dying in the world of your checkpoint brings you back at it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local MapData = require(Shared.Logic.MapData)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Checkpoint")
local Checkpoint = {}
Checkpoint.Deps =
	{ "DataService", "WorldProgressionService", "MissionService", "ZoneService", "AntiExploitService" }
Checkpoint.Saved = Signal.new() -- (player, worldId)

local data, campaign, missions, zones, anti: any
local spots: { [number]: Vector3 } = {} -- world -> where the flag stands (ground level)
local guide: { [Player]: number } = {} -- world whose checkpoint the guide points to
local placed: { [Player]: boolean } = {} -- first character of the session already handled
local conns: { RBXScriptConnection } = {}
local folder: Folder? = nil

function Checkpoint:Init(all)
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

-- open ground near `at`: the first spot (rings of 4 studs, 8 angles) whose floor is no higher than 6 studs above the
-- point's own ground and that has nothing solid where a player stands
local function groundNear(at: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = {}
	for _, name in { "Zombies", "Vehicles", "Checkpoints" } do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = skip
	local base = MapData.altitudeAt(at.X, at.Z)
	local top = math.max(at.Y, base) + 150
	local function probe(x: number, z: number): Vector3?
		local hit = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -400, 0), params)
		if not hit then
			return nil
		end
		if hit.Position.Y > math.max(at.Y, base) + 6 then
			return nil -- a roof or a rock
		end
		local box = Workspace:GetPartBoundsInBox(
			CFrame.new(hit.Position + Vector3.new(0, 3.5, 0)),
			Vector3.new(4, 5, 4),
			overlap
		)
		for _, part in box do
			if part.CanCollide then
				return nil
			end
		end
		return hit.Position
	end
	local first = probe(at.X, at.Z)
	if first then
		return first
	end
	for r = 4, cfg().groundSearch * 3, 4 do
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			local p = probe(at.X + math.cos(a) * r, at.Z + math.sin(a) * r)
			if p then
				return p
			end
		end
	end
	return Vector3.new(at.X, base, at.Z)
end

-- the flag: base slab, pole, cloth, lamp (5 parts, procedural)
local function build(worldId: number, at: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "Checkpoint_" .. worldId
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

function Checkpoint.spotOf(worldId: number): Vector3?
	return spots[worldId]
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
	return Vector3.new(c.x, c.y + 3, c.z)
end

function Checkpoint.use(player: Player, worldId: number): boolean
	local at = spots[worldId]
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
	Net.fire(player, "Notify", "checkpoint.saved", { world = worldId })
	if had then
		campaign.refresh(player) -- the guide moves on to the next mission
	end
	Checkpoint.Saved:Fire(player, worldId)
	return true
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
		local m = build(worldId, at)
		m.Parent = f
		local pp = (m.PrimaryPart :: BasePart):FindFirstChild("CheckpointPrompt") :: ProximityPrompt
		table.insert(
			conns,
			pp.Triggered:Connect(function(player: Player)
				Checkpoint.use(player, worldId)
			end)
		)
	end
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
		end)
	)
end

function Checkpoint:Destroy()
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
