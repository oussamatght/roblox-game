--!strict
-- Builds the world at boot: ground plane + every ServerStorage/WorldChunks/ZoneX module at its Config.Zones centre.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local log = Logger.new("World")
local World = {}
World.Built = Signal.new()
World.Deps = {}

function World:Init()
	local old = Workspace:FindFirstChild("World")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "World"
	root.Parent = Workspace

	-- E16: the ground is a model of tiles (a part is at most 2048 studs per side; the old 6000-stud plate was clamped
	-- to 2048 and the world past it had no floor). Dressing finds it by name and ignores all its tiles.
	local ground = Instance.new("Model")
	ground.Name = "Ground"
	local gc = Config.get("Outskirts").ground
	local nx = math.ceil((gc.maxX - gc.minX) / gc.tile)
	local nz = math.ceil((gc.maxZ - gc.minZ) / gc.tile)
	local tw, td = (gc.maxX - gc.minX) / nx, (gc.maxZ - gc.minZ) / nz
	for ix = 0, nx - 1 do
		for iz = 0, nz - 1 do
			local tile = Instance.new("Part")
			tile.Name = "GroundTile"
			tile.Size = Vector3.new(tw, 2, td)
			tile.Position = Vector3.new(gc.minX + (ix + 0.5) * tw, -1, gc.minZ + (iz + 0.5) * td)
			tile.Anchored = true
			tile.Material = Enum.Material.Grass
			tile.Color = Color3.fromRGB(62, 80, 44)
			tile.TopSurface = Enum.SurfaceType.Smooth
			tile.Parent = ground
		end
	end
	ground.Parent = root

	local zones = Config.get("Zones")
	local t = os.clock()
	-- E50: the engine stops a script that works too long without a pause (then no service starts at all), so the
	-- build takes a breath after every stage
	local mark = t
	local function rest(stage: string)
		log:info("stage %s: %.2fs", stage, os.clock() - mark)
		task.wait()
		mark = os.clock()
	end
	for _, mod in ServerStorage.WorldChunks:GetChildren() do
		local id = string.match(mod.Name, "^Zone(%a)$")
		if id and mod:IsA("ModuleScript") and zones[id] then
			local c = zones[id].center
			local ok, err = pcall(function()
				-- E26: a sky region is built at its altitude
				(require(mod) :: any).build(root, Vector3.new(c[1], zones[id].altitude or 0, c[2]))
			end)
			if ok then
				log:info("built zone %s", id)
			else
				log:error("zone %s failed: %s", id, tostring(err))
			end
			if os.clock() - mark > 1 then
				rest("zones")
			end
		end
	end
	-- Phase E5: roads + parking lots between the regions
	local okRoads, errRoads = pcall(function()
		(require(ServerStorage.WorldChunks.Highways) :: any).build(root)
	end)
	if not okRoads then
		log:error("highways failed: %s", tostring(errRoads))
	end
	rest("roads")
	-- Phase E6b: missing design landmarks (metro tunnel, harbor, port, substation, scrapyard, lookouts, plane wreck)
	local okLm, errLm = pcall(function()
		(require(ServerStorage.WorldChunks.Landmarks) :: any).build(root)
	end)
	if not okLm then
		log:error("landmarks failed: %s", tostring(errLm))
	end
	rest("landmarks")
	-- Phase E6a: safe houses + supply caches in Greywood / Ironworks / Blackpine
	local okShelters, errShelters = pcall(function()
		(require(ServerStorage.WorldChunks.Shelters) :: any).build(root)
	end)
	if not okShelters then
		log:error("shelters failed: %s", tostring(errShelters))
	end
	rest("shelters")
	-- Phase E16: countryside between the regions + the quarantine wall, tree belt and mountains around the map
	local okOut, outParts = pcall(function()
		return (require(ServerStorage.WorldChunks.Outskirts) :: any).build(root)
	end)
	if okOut then
		log:info("outskirts built (%d parts)", outParts)
	else
		log:error("outskirts failed: %s", tostring(outParts))
	end
	rest("outskirts")
	-- Phase E43: the underground regions under worlds 1 and 2 (Config/Underworld); built here so their loot markers
	-- exist before LootService starts
	local okUw, uwParts = pcall(function()
		local _, n = (require(ServerStorage.WorldChunks.Underworld) :: any).build(root)
		return n
	end)
	if okUw then
		log:info("underworld built (%d parts)", uwParts)
	else
		log:error("underworld failed: %s", tostring(uwParts))
	end
	rest("underworld")
	-- Phase E50: villages, wrecks, gang camps and havens on the empty ground of every world (Config/Ruins)
	local okRu, ruParts = pcall(function()
		local _, n = (require(ServerStorage.WorldChunks.Ruins) :: any).build(root)
		return n
	end)
	if okRu then
		log:info("ruins built (%d parts)", ruParts)
	else
		log:error("ruins failed: %s", tostring(ruParts))
	end
	rest("ruins")
	-- Phase E63: the big surprise of every world (Config/Surprises)
	local okSp, spParts = pcall(function()
		local _, n = (require(ServerStorage.WorldChunks.Surprises) :: any).build(root)
		return n
	end)
	if okSp then
		log:info("surprises built (%d parts)", spParts)
	else
		log:error("surprises failed: %s", tostring(spParts))
	end
	rest("surprises")
	-- Phase E65: the landmark plaza of every world (Config/Wonders)
	local okWo, woParts = pcall(function()
		local _, n = (require(ServerStorage.WorldChunks.Wonders) :: any).build(root)
		return n
	end)
	if okWo then
		log:info("wonders built (%d parts)", woParts)
	else
		log:error("wonders failed: %s", tostring(woParts))
	end
	rest("wonders")
	-- Phase E67: the lands behind the old wall (Config/Frontiers)
	local okFr, frParts = pcall(function()
		local _, n = (require(ServerStorage.WorldChunks.Frontiers) :: any).build(root)
		return n
	end)
	if okFr then
		log:info("frontiers built (%d parts)", frParts)
	else
		log:error("frontiers failed: %s", tostring(frParts))
	end
	rest("frontiers")
	local lifted = World.fixCoplanar(root)
	rest("coplanar")
	-- E15b realism: grass clumps, rocks, patches, puddles, litter and road wear (after the z-fight fix: it gives its
	-- own flat pieces distinct heights)
	local okDress, dressed = pcall(function()
		return (require(ServerStorage.WorldChunks.Dressing) :: any).build(root)
	end)
	if not okDress then
		log:error("dressing failed: %s", tostring(dressed))
		dressed = 0
	end
	rest("dressing")
	-- Phase E50: hills and 3D grass over the open ground (Config/Relief)
	local okRe, cells = pcall(function()
		return (require(ServerStorage.WorldChunks.Relief) :: any).build(root)
	end)
	if okRe then
		log:info("relief: %d terrain cells", cells)
	else
		log:error("relief failed: %s", tostring(cells))
	end
	pcall(function()
		(require(ServerStorage.WorldChunks.Surprises) :: any).finish()
	end)
	rest("relief")
	local okGr, groves = pcall(function()
		local w = require(ServerStorage.WorldChunks.Wonders) :: any
		w.finish()
		return w.groves()
	end)
	if okGr then
		log:info("%d flowering groves", groves)
	else
		log:error("groves failed: %s", tostring(groves))
	end
	rest("groves")
	local okFf, plants = pcall(function()
		return (require(ServerStorage.WorldChunks.Frontiers) :: any).finish()
	end)
	if okFf then
		log:info("frontiers: %d plants", plants)
	else
		log:error("frontier plants failed: %s", tostring(plants))
	end
	rest("frontier plants")
	log:info(
		"world built in %.2fs (%d flat surfaces lifted out of z-fighting, %d dressing pieces)",
		os.clock() - t,
		lifted,
		dressed
	)
end

-- E15b: two overlapping flat parts whose tops are at the same height show both colours flickering ("double
-- colour"). Lift the smaller one a little. Returns how many parts moved.
function World.fixCoplanar(root: Instance): number
	local cfg = Config.get("Environment").surfaces
	type Flat = { p: BasePart, top: number, area: number, x0: number, x1: number, z0: number, z1: number }
	local flats: { Flat } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and math.abs(d.CFrame.UpVector.Y) > 0.999 then
			local s, cf = d.Size, d.CFrame
			if s.X * s.Z >= cfg.minArea then
				-- world-axis bounding box of the (possibly yawed) top face
				local hx = math.abs(cf.RightVector.X) * s.X / 2 + math.abs(cf.LookVector.X) * s.Z / 2
				local hz = math.abs(cf.RightVector.Z) * s.X / 2 + math.abs(cf.LookVector.Z) * s.Z / 2
				local c = d.Position
				table.insert(flats, {
					p = d,
					top = c.Y + s.Y / 2,
					area = s.X * s.Z,
					x0 = c.X - hx,
					x1 = c.X + hx,
					z0 = c.Z - hz,
					z1 = c.Z + hz,
				})
			end
		end
	end
	local lifted: { [BasePart]: boolean } = {}
	-- E16: sorted by height, each surface is only compared with the ones within the tolerance above it (was every
	-- pair: ~8 s once the countryside was added, now a few ms)
	table.sort(flats, function(a, b)
		return a.top < b.top
	end)
	for i = 1, #flats do
		local a = flats[i]
		for j = i + 1, #flats do
			local b = flats[j]
			if b.top - a.top >= cfg.tolerance + cfg.lift then
				break
			end
			if
				math.abs(a.top - b.top) < cfg.tolerance
				and (a.p.Color ~= b.p.Color or a.p.Material ~= b.p.Material)
				and a.x0 < b.x1
				and b.x0 < a.x1
				and a.z0 < b.z1
				and b.z0 < a.z1
			then
				local small = if a.area <= b.area then a else b
				if not lifted[small.p] then
					lifted[small.p] = true
					small.p.CFrame += Vector3.new(0, cfg.lift, 0)
					small.top += cfg.lift
				end
			end
		end
	end
	local n = 0
	for _ in lifted do
		n += 1
	end
	return n
end

function World:Start()
	World.Built:Fire()
end

return World
