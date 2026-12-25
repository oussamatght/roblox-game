--!strict
--!native
-- Phase E50: terrain relief (Config/Relief). Works on one grid of 4-stud cells over the playable map:
--   1. every built part marks its cells as blocked; zone grounds tell what the surface is; earth patches paint it
--   2. a distance map gives each open cell its room, so hills rise away from roads and walls and never against them
--   3. the cells are written to Workspace.Terrain in blocks, then trees, rocks and markers move up onto the surface
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Config = require(ReplicatedStorage.Shared.Config)
local Pois = require(ReplicatedStorage.Shared.Logic.Pois)
local Logic = require(ReplicatedStorage.Shared.Logic.Relief)
local Frontiers = require(ReplicatedStorage.Shared.Logic.Frontiers)

local R = {}

local NONE, GRASS, SNOW, GROUND, PAVED = 0, 1, 2, 3, 4
local KIND = { grass = GRASS, snow = SNOW, ground = GROUND }
local MATERIAL =
	{ [GRASS] = Enum.Material.Grass, [SNOW] = Enum.Material.Snow, [GROUND] = Enum.Material.Ground }
-- meadows: blades in patches, flat grass between them
local function turf(cfg: any, mat: Enum.Material, x: number, z: number): Enum.Material
	if mat ~= Enum.Material.Grass or Logic.blades(cfg.blades, x, z) then
		return mat
	end
	return (Enum.Material :: any)[cfg.blades.open]
end
local MOVABLE_MODEL = { PROP_TREE = true, PROP_ROCK = true }
local MOVABLE_PART = { ZombieSpawn = true, LootSpawn = true, Rock = true, Pebble = true }
local BLOCK = 64

function R.build(root: Instance): number
	local cfg = Config.get("Relief")
	if not cfg.enabled then
		return 0
	end
	local terrain = Workspace.Terrain
	terrain:Clear()
	for name, c in cfg.colors do
		terrain:SetMaterialColor((Enum.Material :: any)[name], Color3.fromRGB(c[1], c[2], c[3]))
	end
	local fr = Config.get("Frontiers")
	local open: Enum.Material = (Enum.Material :: any)[cfg.blades.open]
	for name, c in fr.colors do
		terrain:SetMaterialColor((Enum.Material :: any)[name], Color3.fromRGB(c[1], c[2], c[3]))
	end
	local pause = os.clock()
	local function breathe()
		if os.clock() - pause > 0.4 then
			task.wait()
			pause = os.clock()
		end
	end
	local S = cfg.cell
	local b = Config.get("Outskirts").border
	local x0 = math.ceil((b.minX + cfg.inset) / S) * S
	local z0 = math.ceil((b.minZ + cfg.inset) / S) * S
	local W = math.floor((b.maxX - cfg.inset - x0) / S)
	local D = math.floor((b.maxZ - cfg.inset - z0) / S)
	local kind = buffer.create(W * D)
	buffer.fill(kind, 0, GRASS)
	local room = buffer.create(W * D) -- 0 = blocked, else distance to the next blocked cell (cells, capped)
	local FAR = 40
	buffer.fill(room, 0, FAR)

	-- runs fn(index) for every cell whose centre lies in the (yawed) footprint of a box, grown by `grow`
	local function cover(cf: CFrame, size: Vector3, grow: number, fn: (number) -> ())
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local hx = (math.abs(r.X) * size.X + math.abs(u.X) * size.Y + math.abs(l.X) * size.Z) / 2 + grow
		local hz = (math.abs(r.Z) * size.X + math.abs(u.Z) * size.Y + math.abs(l.Z) * size.Z) / 2 + grow
		local px, pz = cf.Position.X, cf.Position.Z
		-- S/2 keeps every cell the box touches, not only the ones whose centre it covers
		local ix0 = math.max(0, math.floor((px - hx - x0) / S))
		local ix1 = math.min(W - 1, math.floor((px + hx - x0) / S))
		local iz0 = math.max(0, math.floor((pz - hz - z0) / S))
		local iz1 = math.min(D - 1, math.floor((pz + hz - z0) / S))
		local turned = u.Y > 0.99 and math.abs(r.X) > 0.02 and math.abs(r.Z) > 0.02
		local ex, ez = size.X / 2 + grow + S * 0.6, size.Z / 2 + grow + S * 0.6
		for iz = iz0, iz1 do
			for ix = ix0, ix1 do
				if turned then
					local dx, dz = x0 + (ix + 0.5) * S - px, z0 + (iz + 0.5) * S - pz
					if math.abs(dx * r.X + dz * r.Z) > ex or math.abs(dx * l.X + dz * l.Z) > ez then
						continue
					end
				end
				fn(iz * W + ix)
			end
		end
	end
	local function block(i: number)
		buffer.writeu8(room, i, 0)
	end

	-- 1. what stands where
	local ground = root:FindFirstChild("Ground")
	local movable: { Instance } = {}
	local patches: { BasePart } = {}
	local obstacles: { BasePart } = {}
	local function visit(inst: Instance)
		for _, d in inst:GetChildren() do
			if d == ground then
				continue
			end
			if d:IsA("Model") and MOVABLE_MODEL[d:GetAttribute("ConfigId") :: any] then
				table.insert(movable, d)
				continue
			end
			if d:IsA("BasePart") then
				local bottom, top = d.Position.Y - d.Size.Y / 2, d.Position.Y + d.Size.Y / 2
				if MOVABLE_PART[d.Name] and not d:FindFirstAncestor("Ruins") then
					table.insert(movable, d)
				elseif d.Name == "GroundPatch" then
					table.insert(patches, d)
				elseif
					d.CanCollide
					and d.Size.X >= cfg.baseSize
					and d.Size.Z >= cfg.baseSize
					and top < 1.2
					and top > -1
				then
					local k = KIND[cfg.soft[d.Material.Name] or ""] or PAVED
					cover(d.CFrame, d.Size, -S / 2, function(i)
						buffer.writeu8(kind, i, k)
					end)
				elseif top > -0.6 and bottom < 14 and d.Name ~= "Grass" then
					table.insert(obstacles, d)
				end
			end
			visit(d)
		end
	end
	visit(root)
	for _, p in obstacles do
		cover(p.CFrame, p.Size, cfg.margin, block)
		-- E61: bare earth under roads, car parks and floors: terrain grass grew through the asphalt of every world
		if p.Position.Y + p.Size.Y / 2 < cfg.paved.top and math.min(p.Size.X, p.Size.Z) >= cfg.paved.size then
			if not KIND[cfg.soft[p.Material.Name] or ""] then
				cover(p.CFrame, p.Size, 0, function(i)
					buffer.writeu8(kind, i, PAVED)
				end)
			end
		end
	end
	for _, p in patches do
		local spot = false
		local s = math.max(p.Size.Y, p.Size.Z)
		cover(CFrame.new(p.Position), Vector3.new(s * 0.8, 1, s * 0.8), 0, function(i)
			local k = buffer.readu8(kind, i)
			if k == GRASS or k == SNOW then
				buffer.writeu8(kind, i, GROUND)
				spot = true
			end
		end)
		if spot then
			p:Destroy()
		end
	end
	local fort = Config.get("Zones").A
	cover(
		CFrame.new(fort.center[1], 0, fort.center[2]),
		Vector3.new(fort.size[1], 1, fort.size[2]),
		20,
		function(i)
			buffer.writeu8(kind, i, NONE)
			buffer.writeu8(room, i, 0)
		end
	)
	for id, at in Pois.all() do
		if
			math.abs(at.Y) < 5
			and string.sub(id, 1, 5) ~= "zone_"
			and string.sub(id, 1, 2) ~= "RN"
			and string.sub(id, 1, 2) ~= "FV"
		then
			cover(CFrame.new(at), Vector3.one, cfg.poiFlat, block)
		end
	end
	breathe()

	-- 2. room around every cell
	Logic.distances(room, W, D)
	breathe()

	-- E67: which frontier a cell lies in (0 = none); its ground has its own surface, higher hills and a lake
	local land = buffer.create(W * D)
	type Land = { mat: Enum.Material, amp: number, cfg: any, lx: number, lz: number }
	local lands: { Land } = {}
	for i, s in fr.sites do
		local lx, lz = Frontiers.toWorld(s, fr.spots.lake[1], fr.spots.lake[2])
		lands[i] = {
			mat = (Enum.Material :: any)[s.terrain],
			amp = s.hills,
			cfg = {
				skin = cfg.skin,
				rise = fr.relief.rise,
				noise = {
					seed = cfg.noise.seed + i,
					long = fr.relief.long,
					short = fr.relief.short,
					shortShare = fr.relief.shortShare,
				},
			},
			lx = lx,
			lz = lz,
		}
		cover(CFrame.new(s.center[1], 0, s.center[2]), Vector3.new(fr.size, 1, fr.size), -S / 2, function(c)
			buffer.writeu8(land, c, i)
		end)
	end

	-- 3. voxels: one full layer under the surface, two above (more where a frontier's hills need them)
	local n = cfg.noise
	local buried = Logic.fill(cfg.buried, S)
	local filled = 0
	local air = Enum.Material.Air
	for bz = 0, D - 1, BLOCK do
		for bx = 0, W - 1, BLOCK do
			local w, d = math.min(BLOCK, W - bx), math.min(BLOCK, D - bz)
			local mats: { { { Enum.Material } } } = table.create(w)
			local occ: { { { number } } } = table.create(w)
			local any = false
			local noMat: { Enum.Material }, noOcc: { number } = table.create(d, air), table.create(d, 0)
			local layers = 3
			for _, c in { 0, w - 1 } do
				for _, e in { 0, d - 1, math.floor(d / 2) } do
					if buffer.readu8(land, (bz + e) * W + bx + c) > 0 then
						layers = fr.relief.layers
					end
				end
			end
			for ix = 0, w - 1 do
				-- most cells need one layer: the layers above share one column of air until something is written in them
				local ms, os_ = table.create(layers), table.create(layers)
				ms[1], os_[1] = table.create(d, air), table.create(d, 0)
				for y = 2, layers do
					ms[y], os_[y] = noMat, noOcc
				end
				local function put(y: number, z1: number, mat: Enum.Material, f: number)
					if ms[y] == noMat then
						ms[y], os_[y] = table.clone(noMat), table.clone(noOcc)
					end
					ms[y][z1], os_[y][z1] = mat, f
				end
				local m1, o1 = ms[1], os_[1]
				for iz = 0, d - 1 do
					local i = (bz + iz) * W + bx + ix
					local k = buffer.readu8(kind, i)
					local r = buffer.readu8(room, i)
					if k == NONE then
						continue
					end
					local z1 = iz + 1
					local on = lands[buffer.readu8(land, i)]
					if on and k ~= PAVED and r > 0 then
						local x, z = x0 + (bx + ix + 0.5) * S, z0 + (bz + iz + 0.5) * S
						local dist = math.sqrt((x - on.lx) ^ 2 + (z - on.lz) ^ 2)
						local wobble = math.clamp(math.noise(x / 38, z / 38, 7.3) * 1.6, -1, 1)
						local bank, water = Frontiers.lakeAt(fr, dist, wobble)
						any = true
						filled += 1
						if water then
							-- the bed is the old flat ground; the water stands inside its banks
							m1[z1], o1[z1] = Enum.Material.Ground, buried
							for y = 2, layers do
								local f = Logic.fillAt(fr.lake.level, S, y)
								if f > 0 then
									put(y, z1, Enum.Material.Water, f)
								end
							end
							continue
						end
						local h = Logic.height(on.cfg, on.amp, r, x, z)
						if bank then
							h = math.max(bank, cfg.skin)
						else
							-- hills begin behind the banks
							local shore = fr.lake.radius + wobble * fr.lake.wobble + fr.lake.bank
							h = cfg.skin + (h - cfg.skin) * math.clamp((dist - shore) / 60, 0, 1)
						end
						local top = turf(cfg, on.mat, x, z)
						for y = 1, layers do
							local f = Logic.fillAt(h, S, y)
							if f > 0 then
								put(y, z1, top, f)
							end
						end
						continue
					end
					if r == 0 then
						-- under built things the earth goes on just below the flat ground, so hills run out smoothly
						-- into it instead of ending in a step
						-- (and without blades: nobody sees them under a road)
						local hidden = if on and k ~= PAVED
							then on.mat
							else MATERIAL[k] or Enum.Material.Ground
						m1[z1], o1[z1] = if hidden == Enum.Material.Grass then open else hidden, buried
						any = true
						continue
					end
					local x, z = x0 + (bx + ix + 0.5) * S, z0 + (bz + iz + 0.5) * S
					local h: number
					local mat: Enum.Material
					if k == PAVED then
						local v = math.noise(x * cfg.overgrow.scale, z * cfg.overgrow.scale, n.seed + 9)
						if v < cfg.overgrow.above or r < cfg.overgrow.minCells then
							m1[z1], o1[z1] = Enum.Material.Ground, buried
							any = true
							continue
						end
						h = cfg.skin + (v - cfg.overgrow.above) * cfg.overgrow.height * 2
						mat = if v > cfg.overgrow.above + 0.08
							then Enum.Material.Grass
							else Enum.Material.Ground
					else
						local amp = if k == GRASS
							then cfg.amp.grass
							elseif k == SNOW then cfg.amp.snow
							else cfg.amp.ground
						h = Logic.height(cfg, amp, r, x, z)
						mat = turf(cfg, MATERIAL[k], x, z)
					end
					any = true
					filled += 1
					local f1, f2, f3 = Logic.fill(h, S)
					m1[z1], o1[z1] = mat, f1
					if f2 > 0 then
						put(2, z1, mat, f2)
					end
					if f3 > 0 then
						put(3, z1, mat, f3)
					end
				end
				mats[ix + 1], occ[ix + 1] = ms, os_
			end
			if any then
				local from = Vector3.new(x0 + bx * S, -S, z0 + bz * S)
				terrain:WriteVoxels(
					Region3.new(from, from + Vector3.new(w * S, layers * S, d * S)),
					S,
					mats,
					occ
				)
			end
			breathe()
		end
	end

	-- loose things climb onto the hills
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { terrain }
	for _, m in movable do
		local at = if m:IsA("Model") then m:GetPivot().Position else (m :: BasePart).Position
		if at.Y > 60 or at.Y < -10 or not m.Parent then
			continue
		end
		local hit = Workspace:Raycast(Vector3.new(at.X, 30, at.Z), Vector3.new(0, -31, 0), params)
		if hit and hit.Position.Y > 0.3 then
			local up = Vector3.new(0, hit.Position.Y - 0.1, 0)
			if m:IsA("Model") then
				m:PivotTo(m:GetPivot() + up)
			else
				(m :: BasePart).CFrame += up
			end
		end
	end
	return filled
end

return R
