--!strict
-- E15b ground dressing: breaks up the flat ground and clean roads so the regions read as an abandoned, lived-in
-- place: grass clumps (green to straw), rocks, mud / leaf / snow patches, rain puddles, litter and tyres on open
-- ground; oil stains, cracks and rubble on roads. Everything is procedural (no assets), deterministic (seeded) and
-- placed only where a downward ray lands on open ground or asphalt with nothing else around it, so it never ends up
-- inside a building, on a roof or in water. Counts, sizes and colours: Config/Environment.dressing.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Frontiers = require(ReplicatedStorage.Shared.Logic.Frontiers)
local Thrills = require(ReplicatedStorage.Shared.Logic.Thrills)
local B = require(script.Parent.Parent.ModelFactory.Build)
local K = require(script.Parent.Parent.ModelFactory.Kits)
local Art = require(script.Parent.Parent.ModelFactory.PropArt)

local D = {}

type Style = {
	grass: { { number } },
	patch: { { mat: string, color: { number } } },
	rock: { number },
	puddleMat: string,
	puddleColor: { number },
	litter: { { number } },
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- small decor: no collisions, no shadows, invisible to bullets and the camera pull-in ray
local function decor(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	shape: string?
)
	local p = B.part(parent, size, cf, { color = color, mat = mat, canCollide = false, canQuery = false })
	if shape == "cyl" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.CastShadow = false
	return p
end

local function grassClump(parent: Instance, rng: Random, pos: Vector3, s: Style, cfg: any)
	local color = rgb(pick(rng, s.grass))
	local h = rng:NextNumber(cfg.grassHeight[1], cfg.grassHeight[2])
	for i = 1, cfg.grassBlades do
		local yaw = rng:NextNumber(0, math.pi * 2)
		local lean = rng:NextNumber(-0.35, 0.35)
		local bh = h * rng:NextNumber(0.6, 1)
		local cf = CFrame.new(pos + Vector3.new(rng:NextNumber(-0.6, 0.6), 0, rng:NextNumber(-0.6, 0.6)))
			* CFrame.Angles(0, yaw, lean)
			* CFrame.new(0, bh / 2, 0)
		local p = decor(
			parent,
			Vector3.new(rng:NextNumber(0.9, 1.6), bh, 0.08),
			cf,
			color:Lerp(Color3.new(0, 0, 0), i * 0.06),
			Enum.Material.Grass
		)
		p.Name = "Grass"
	end
end

local function rock(parent: Instance, rng: Random, pos: Vector3, s: Style, cfg: any)
	local sc = rng:NextNumber(cfg.rockScale[1], cfg.rockScale[2])
	local cf = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), 0)
	local main = B.ball(
		parent,
		Vector3.new(3, 1.8, 2.4) * sc,
		cf * CFrame.new(0, 0.5 * sc, 0),
		{ color = rgb(s.rock), mat = Enum.Material.Slate, canCollide = sc > 1 }
	)
	main.Name = "Rock"
	if rng:NextNumber() < 0.5 then
		local p = decor(
			parent,
			Vector3.new(1.4, 0.9, 1.2) * sc,
			cf * CFrame.new(1.6 * sc, 0.25 * sc, 0.6 * sc),
			rgb(s.rock):Lerp(Color3.new(0, 0, 0), 0.2),
			Enum.Material.Slate
		)
		p.Shape = Enum.PartType.Ball
		p.Name = "Pebble"
	end
end

local function flat(
	parent: Instance,
	size: Vector3,
	pos: Vector3,
	y: number,
	yaw: number,
	color: Color3,
	mat: Enum.Material
)
	-- flat discs: cylinders lie along X, so roll them onto the ground
	local p = decor(
		parent,
		Vector3.new(size.Y, size.X, size.Z),
		CFrame.new(pos.X, pos.Y + y, pos.Z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		mat,
		"cyl"
	)
	return p
end

-- irregular blob: overlapping discs of one colour at one height (identical surfaces do not flicker), so patches and
-- puddles read as organic shapes instead of perfect circles
local function blob(
	parent: Instance,
	rng: Random,
	pos: Vector3,
	d: number,
	discs: number,
	y: number,
	color: Color3,
	mat: Enum.Material,
	name: string,
	cfg: any
): { BasePart }
	local parts = {}
	for i = 1, discs do
		local off = if i == 1
			then Vector3.zero
			else Vector3.new(rng:NextNumber(-0.35, 0.35) * d, 0, rng:NextNumber(-0.35, 0.35) * d)
		local size = d * (if i == 1 then 0.75 else rng:NextNumber(0.4, 0.7))
		local part = flat(parent, Vector3.new(size, cfg.thickness, size), pos + off, y, 0, color, mat)
		part.Name = name
		table.insert(parts, part)
	end
	return parts
end

local function patch(parent: Instance, rng: Random, pos: Vector3, s: Style, cfg: any, layer: number)
	local p = pick(rng, s.patch)
	local d = rng:NextNumber(cfg.patchSize[1], cfg.patchSize[2])
	blob(
		parent,
		rng,
		pos,
		d,
		cfg.patchDiscs,
		cfg.patchLift + layer * cfg.layerStep,
		rgb(p.color),
		(Enum.Material :: any)[p.mat],
		"GroundPatch",
		cfg
	)
end

local function puddle(parent: Instance, rng: Random, pos: Vector3, s: Style, cfg: any, layer: number)
	local d = rng:NextNumber(cfg.puddleSize[1], cfg.puddleSize[2])
	for _, part in
		blob(
			parent,
			rng,
			pos,
			d,
			cfg.puddleDiscs,
			cfg.puddleLift + layer * cfg.layerStep,
			rgb(s.puddleColor),
			(Enum.Material :: any)[s.puddleMat],
			"Puddle",
			cfg
		)
	do
		part.Reflectance = cfg.puddleReflectance
		part.Transparency = cfg.puddleTransparency
	end
end

local function litter(parent: Instance, rng: Random, pos: Vector3, s: Style, cfg: any)
	if rng:NextNumber() < cfg.tyreChance then
		-- an old tyre lying flat (dark disc + darker hub)
		local tyre =
			flat(parent, Vector3.new(2.6, 0.7, 2.6), pos, 0.35, 0, rgb(cfg.tyreColor), Enum.Material.Rubber)
		tyre.Name = "Tyre"
		flat(
			parent,
			Vector3.new(1.3, 0.72, 1.3),
			pos,
			0.36,
			0,
			rgb(cfg.tyreColor):Lerp(Color3.new(0, 0, 0), 0.5),
			Enum.Material.Rubber
		)
		return
	end
	for _ = 1, rng:NextInteger(1, 3) do
		local off = Vector3.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5))
		local p = decor(
			parent,
			Vector3.new(rng:NextNumber(0.6, 1.6), 0.06, rng:NextNumber(0.5, 1.2)),
			CFrame.new(pos + off + Vector3.new(0, 0.05, 0))
				* CFrame.Angles(
					rng:NextNumber(-0.15, 0.15),
					rng:NextNumber(0, 6.28),
					rng:NextNumber(-0.15, 0.15)
				),
			rgb(pick(rng, s.litter)),
			Enum.Material.Cardboard
		)
		p.Name = "Litter"
	end
end

local function roadWear(parent: Instance, rng: Random, pos: Vector3, top: number, cfg: any, layer: number)
	local r = rng:NextNumber()
	local y = top - pos.Y + cfg.patchLift + layer * cfg.layerStep
	if r < 0.45 then
		local d = rng:NextNumber(cfg.stainSize[1], cfg.stainSize[2])
		local p = flat(
			parent,
			Vector3.new(d, cfg.thickness, d * 0.7),
			pos,
			y,
			rng:NextNumber(0, 6.28),
			rgb(cfg.stainColor),
			Enum.Material.SmoothPlastic
		)
		p.Reflectance = cfg.stainReflectance
		p.Name = "OilStain"
	elseif r < 0.8 then
		-- crack: a few thin dark segments in a zig-zag
		local cf = CFrame.new(pos.X, top + cfg.patchLift + layer * cfg.layerStep, pos.Z)
			* CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		for _ = 1, rng:NextInteger(2, 4) do
			local len = rng:NextNumber(2, 5)
			cf *= CFrame.Angles(0, rng:NextNumber(-0.7, 0.7), 0)
			local p = decor(
				parent,
				Vector3.new(0.18, cfg.thickness, len),
				cf * CFrame.new(0, 0, -len / 2),
				rgb(cfg.crackColor),
				Enum.Material.Asphalt
			)
			p.Name = "Crack"
			cf *= CFrame.new(0, 0, -len)
		end
	else
		for _ = 1, rng:NextInteger(2, 5) do
			local s = rng:NextNumber(0.4, 1.3)
			local p = decor(
				parent,
				Vector3.new(s, s * 0.6, s * rng:NextNumber(0.6, 1.2)),
				CFrame.new(pos.X + rng:NextNumber(-2, 2), top + s * 0.25, pos.Z + rng:NextNumber(-2, 2))
					* CFrame.Angles(
						rng:NextNumber(-0.4, 0.4),
						rng:NextNumber(0, 6.28),
						rng:NextNumber(-0.4, 0.4)
					),
				rgb(cfg.rubbleColor),
				Enum.Material.Concrete
			)
			p.Name = "Rubble"
		end
	end
end

-- E47: a wreck that still smoulders (thin dark smoke column; some with small flames and a warm glow)
local function burning(on: BasePart, flames: boolean, cfg: any)
	local at = Instance.new("Attachment")
	at.Name, at.Position = "Smoulder", Vector3.new(0, on.Size.Y / 2, -on.Size.Z * 0.3)
	at.Parent = on
	local smoke = Instance.new("ParticleEmitter")
	smoke.Rate, smoke.Lifetime = cfg.smokeRate, NumberRange.new(4, 7)
	smoke.Speed, smoke.SpreadAngle = NumberRange.new(3, 5), Vector2.new(8, 8)
	smoke.Size = NumberSequence.new(1.2, 6)
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Color = ColorSequence.new(rgb(cfg.smokeColor))
	smoke.Acceleration = Vector3.new(0.6, 0.4, 0)
	smoke.RotSpeed = NumberRange.new(-20, 20)
	smoke.Parent = at
	if flames then
		local fire = Instance.new("Fire")
		fire.Size, fire.Heat = 4, 6
		fire.Parent = at
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness = rgb(cfg.fireColor), 18, 1.4
		glow.Parent = at
	end
end

-- abandoned car: kit wreck, random paint, parked at an angle, sometimes tipped on its side
local function wreck(parent: Instance, rng: Random, pos: Vector3, cfg: any)
	local tip = rng:NextNumber() < cfg.wreckTipChance
	local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	if tip then
		cf *= CFrame.new(0, 2.8, 0) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.new(0, -2.8, 0)
	end
	local m = K.vehicleWreck(parent, cf, rgb(pick(rng, cfg.wreckColors)))
	if not tip and rng:NextNumber() < cfg.smokeChance then
		burning(m.PrimaryPart :: BasePart, rng:NextNumber() < cfg.fireShare, cfg)
	end
end

-- E47: large set pieces on open ground: a bus or tanker that left the road, an army camp tent, a sandbagged post, an
-- improvised barricade. One mesh plus box colliders each.
local function scene(parent: Instance, rng: Random, pos: Vector3, cfg: any)
	local def = pick(rng, cfg.scenes) :: any
	local size = Art.size(def.art, def.length)
	if not size then
		return
	end
	local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	local m = B.model(parent, "Scene_" .. def.art, "PROP_SCENE")
	local body: BasePart? = nil
	for _, c in def.colliders do
		-- fractions of the mesh box: x, z = centre, w, h, d = size, standing on the ground
		local s = Vector3.new(size.X * c.w, size.Y * c.h, size.Z * c.d)
		local p = B.part(
			m,
			s,
			cf * CFrame.new(size.X * c.x, s.Y / 2, size.Z * c.z),
			{ name = "Collider", transparency = 1, mat = (Enum.Material :: any)[def.mat] }
		)
		p.CastShadow = false
		body = body or p
	end
	Art.add(m, def.art, cf, def.length)
	if body then
		if def.burns and rng:NextNumber() < cfg.smokeChance then
			burning(body, rng:NextNumber() < cfg.fireShare, cfg)
		end
		B.finish(m, body, { "Prop" })
	end
end

-- street clutter from the kit (never explosive: those belong to designed fights)
local function streetProp(parent: Instance, rng: Random, pos: Vector3, cfg: any)
	local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	local kind = pick(rng, cfg.props)
	if kind == "barrel" then
		K.barrel(parent, cf, false)
	elseif kind == "crate" then
		K.crate(parent, cf)
	elseif kind == "dumpster" then
		K.dumpster(parent, cf)
	elseif kind == "barrier" then
		K.barrier(parent, cf)
	elseif kind == "sandbags" then
		K.sandbags(parent, cf)
	end
end

-- Returns how many dressing pieces were placed.
function D.build(root: Instance): number
	local env = Config.get("Environment")
	local cfg = env.dressing
	local zones = Config.get("Zones")
	local ground = root:FindFirstChild("Ground")
	if not ground or not cfg.enabled then
		return 0
	end
	local folder = Instance.new("Folder")
	folder.Name = "Dressing"
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { folder }
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { ground, folder }
	local placed = 0
	local layer = 0
	-- E67: the frontiers get the dressing of their home world, a share of it
	type Area = { id: string, z: any, folder: string, seed: number, share: number, site: any? }
	local areas: { Area } = {}
	for id, z in zones do
		if type(z) == "table" and z.center and not z.safe then
			table.insert(areas, { id = id, z = z, folder = "Zone" .. id, seed = string.byte(id), share = 1 })
		end
	end
	local fr = Config.get("Frontiers")
	local shore = fr.lake.radius + fr.lake.wobble + fr.lake.bank / 2
	-- E72: nothing solid in the gates of the races
	local rally = Config.get("Thrills").rally
	local course = Thrills.gates(rally, fr, Config.get("Ruins").radius)
	for i, s in fr.sites do
		table.insert(areas, {
			id = s.zone,
			z = { center = s.center, size = { fr.size, fr.size } },
			folder = s.id,
			seed = 700 + i,
			share = fr.dressing,
			site = s,
		})
	end
	for _, a in areas do
		local id, z = a.id, a.z
		local floorY = z.altitude or 0 -- E26: a sky region's ground height
		local gates: { Vector2 } = {}
		if a.site then
			for _, g in course do
				table.insert(gates, Vector2.new(Frontiers.toWorld(a.site, g.X, g.Y)))
			end
		end
		local styleName = cfg.zoneStyle[id] or "default"
		local style: Style = cfg.styles[styleName]
		local mult = cfg.styleMult[styleName] or {}
		local area = (z.size[1] * z.size[2]) / (cfg.refSize * cfg.refSize)
		local rng = Random.new(cfg.seed + a.seed)
		local zoneFolder = Instance.new("Folder")
		zoneFolder.Name = a.folder
		zoneFolder.Parent = folder
		for kind, base in cfg.counts do
			-- E50: the terrain (Config/Relief) grows real grass; clumps of parts are only for ground without it
			if kind == "grass" and Config.get("Relief").enabled and not z.altitude then
				continue
			end
			local n = math.floor(base * area * (mult[kind] or 1) * a.share)
			local tries = 0
			local done = 0
			while done < n and tries < n * cfg.triesPerItem do
				tries += 1
				local x = z.center[1] + rng:NextNumber(-0.5, 0.5) * z.size[1]
				local zz = z.center[2] + rng:NextNumber(-0.5, 0.5) * z.size[2]
				if a.site then
					local lx, lz = Frontiers.toWorld(a.site, fr.spots.lake[1], fr.spots.lake[2])
					if (Vector2.new(x, zz) - Vector2.new(lx, lz)).Magnitude < shore then
						continue
					end
					if Thrills.inGate(rally, gates, x, zz, cfg.clearance[kind] or 2) then
						continue
					end
				end
				local hit = Workspace:Raycast(
					Vector3.new(x, floorY + cfg.rayTop, zz),
					Vector3.new(0, -cfg.rayTop - 10, 0),
					rayParams
				)
				if not hit then
					continue
				end
				-- surface class: "soft" (earth, grass, snow...) or "paved" (asphalt, sidewalks) at street level; roofs,
				-- floors upstairs, walls and water never get dressing
				local inst = hit.Instance
				local matName = inst.Material.Name
				local class = if inst.Parent == ground or table.find(cfg.softMats, matName)
					then "soft"
					elseif table.find(cfg.pavedMats, matName) then "paved"
					else nil
				if
					not class
					or hit.Normal.Y < cfg.minNormalY
					or hit.Position.Y > floorY + cfg.maxY
					or hit.Position.Y < floorY - 5
				then
					continue
				end
				if not table.find(cfg.surfaces[kind], class) then
					continue
				end
				if kind ~= "road" then
					-- clearance: nothing but the surface itself (walls, props, water, kerbs) within the item's radius
					overlap.FilterDescendantsInstances = { ground, folder, inst }
					local blocked = false
					for _, b in
						Workspace:GetPartBoundsInRadius(hit.Position, cfg.clearance[kind] or 2, overlap)
					do
						-- painted lines and other non-solid decals do not count, solid things do
						if b.CanCollide or b.Size.Y > cfg.solidHeight then
							blocked = true
							break
						end
					end
					if blocked then
						continue
					end
				end
				layer = (layer + 1) % cfg.layers
				local pos = hit.Position
				if kind == "grass" then
					grassClump(zoneFolder, rng, pos, style, cfg)
				elseif kind == "rock" then
					rock(zoneFolder, rng, pos, style, cfg)
				elseif kind == "patch" then
					patch(zoneFolder, rng, pos, style, cfg, layer)
				elseif kind == "puddle" then
					puddle(zoneFolder, rng, pos, style, cfg, layer)
				elseif kind == "litter" then
					litter(zoneFolder, rng, pos, style, cfg)
				elseif kind == "road" then
					roadWear(zoneFolder, rng, pos, pos.Y, cfg, layer)
				elseif kind == "wreck" then
					wreck(zoneFolder, rng, pos, cfg)
				elseif kind == "scene" then
					scene(zoneFolder, rng, pos, cfg)
				elseif kind == "tree" then
					K.tree(
						zoneFolder,
						CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
						rng:NextNumber(cfg.treeScale[1], cfg.treeScale[2])
					)
				elseif kind == "prop" then
					streetProp(zoneFolder, rng, pos, cfg)
				end
				done += 1
				placed += 1
			end
		end
	end
	folder.Parent = root
	return placed
end

return D
