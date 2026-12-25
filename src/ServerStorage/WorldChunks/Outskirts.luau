--!strict
-- Phase E16: the countryside between and around the regions (Config.Outskirts). Farm, campground, gas station,
-- military checkpoint, cemetery, a power line from the dam, forests, and the QZ-7 quarantine wall with a tree belt
-- inside and mountains outside, so the map is one connected land with a real edge. Procedural parts only (no asset
-- ids). Seeded: every server builds the same countryside. Loot / zombie spawn markers use the usual LootSpawn /
-- ZombieSpawn tags (LootService, SpawnDirector).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Factory = ServerStorage.ModelFactory
local B = require(Factory.Build)
local Kits = require(Factory.Kits)
local Buildings = require(Factory.Buildings)
local Palette = require(Factory.Palette)
local Art = require(Factory.PropArt)
local C, M = Palette.Color, Palette.Mat

local O = {}

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local BARN_RED = rgb(128, 38, 30)
local TRIM = rgb(222, 214, 196)
local PINE = rgb(38, 62, 36)
local PINE_LIGHT = rgb(50, 78, 44)
local BARK = rgb(74, 56, 40)
local DEAD_WOOD = rgb(70, 62, 54)
local HAY = rgb(196, 168, 92)
local CROP = rgb(104, 128, 52)
local SOIL = rgb(86, 64, 44)
local IRON = rgb(34, 34, 36)
local GRAVE = rgb(120, 122, 118)

-- marker for LootService / SpawnDirector
local function marker(parent: Instance, cf: CFrame, tag: string, site: any)
	local p = B.part(
		parent,
		V(1, 1, 1),
		cf,
		{ name = tag, canCollide = false, canQuery = false, transparency = 1, tag = tag }
	)
	p:SetAttribute("Site", site.id)
	if tag == "LootSpawn" and site.lootTable then
		p:SetAttribute("LootTable", site.lootTable)
		p:SetAttribute("Rich", site.kind == "checkpoint")
	end
	return p
end

local function markers(parent: Instance, origin: CFrame, site: any, rng: Random, spread: number)
	for _ = 1, site.loot or 0 do
		local cf = origin * CFrame.new(rng:NextNumber(-spread, spread), 1, rng:NextNumber(-spread, spread))
		marker(parent, cf, "LootSpawn", site)
	end
	for _ = 1, site.zombies or 0 do
		local cf = origin * CFrame.new(rng:NextNumber(-spread, spread), 2, rng:NextNumber(-spread, spread))
		marker(parent, cf, "ZombieSpawn", site)
	end
end

-- a flat ground cover piece (fields, forecourts); top a little above the ground plane
local function pad(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	color: Color3,
	mat: Enum.Material,
	top: number?
)
	local t = top or 0.12
	return B.part(
		parent,
		V(w, 0.4, d),
		cf * CFrame.new(0, t - 0.2, 0),
		{ color = color, mat = mat, name = "Pad" }
	)
end

-- ridge roof from two wedges: length along local Z? no: ridge runs along local X, slopes towards ±Z
local function gableRoof(parent: Instance, cf: CFrame, w: number, d: number, h: number, color: Color3)
	B.wedge(parent, V(w, h, d / 2), cf * CFrame.new(0, h / 2, d / 4), { color = color, mat = M.Metal })
	B.wedge(
		parent,
		V(w, h, d / 2),
		cf * CFrame.new(0, h / 2, -d / 4) * CFrame.Angles(0, math.rad(180), 0),
		{ color = color, mat = M.Metal }
	)
end

-- simple post-and-rail fence from a to b (local coordinates of cf)
local function railFence(parent: Instance, cf: CFrame, a: Vector2, b: Vector2, color: Color3, every: number?)
	local len = (b - a).Magnitude
	if len < 1 then
		return
	end
	local mid = (a + b) / 2
	local yaw = math.atan2(-(b.Y - a.Y), b.X - a.X)
	local base = cf * CFrame.new(mid.X, 0, mid.Y) * CFrame.Angles(0, yaw, 0)
	for _, y in { 1.6, 3 } do
		B.part(parent, V(len, 0.3, 0.25), base * CFrame.new(0, y, 0), { color = color, mat = M.Wood })
	end
	local step = every or 14
	local n = math.max(1, math.floor(len / step))
	for i = 0, n do
		B.part(
			parent,
			V(0.5, 3.8, 0.5),
			base * CFrame.new(-len / 2 + i * len / n, 1.9, 0),
			{ color = color, mat = M.Wood }
		)
	end
end

function O.pine(parent: Instance, cf: CFrame, s: number)
	local m = B.model(parent, "PineTree", "PROP_TREE")
	local trunk =
		B.cylinder(m, 0.55 * s, 10 * s, cf * CFrame.new(0, 5 * s, 0), { color = BARK, mat = M.Wood })
	for i, t in { { 9, 6 }, { 7, 10.5 }, { 4.6, 14.5 } } do
		local w = t[1] * s
		B.part(
			m,
			V(w, 4.2 * s, w),
			cf * CFrame.new(0, t[2] * s, 0) * CFrame.Angles(0, math.rad(45 + i * 12), 0),
			{ color = i == 2 and PINE_LIGHT or PINE, mat = M.Grass, canCollide = false }
		)
	end
	return B.finish(m, trunk, { "Prop", "Foliage" })
end

local function tree(parent: Instance, cf: CFrame, rng: Random)
	if rng:NextNumber() < 0.6 then
		O.pine(parent, cf, rng:NextNumber(0.9, 1.9))
	else
		Kits.tree(parent, cf, rng:NextNumber(0.9, 1.7))
	end
end

local function deadTree(parent: Instance, cf: CFrame, rng: Random)
	local m = B.model(parent, "DeadTree", "PROP_TREE")
	local h = rng:NextNumber(10, 16)
	local trunk = B.cylinder(m, 0.6, h, cf * CFrame.new(0, h / 2, 0), { color = DEAD_WOOD, mat = M.Wood })
	for i = 1, 3 do
		local a = math.rad(rng:NextNumber(0, 360))
		B.part(
			m,
			V(0.35, rng:NextNumber(4, 7), 0.35),
			cf
				* CFrame.new(0, h * (0.45 + i * 0.15), 0)
				* CFrame.Angles(0, a, 0)
				* CFrame.Angles(math.rad(rng:NextNumber(35, 60)), 0, 0)
				* CFrame.new(0, 2.5, 0),
			{ color = DEAD_WOOD, mat = M.Wood, canCollide = false }
		)
	end
	return B.finish(m, trunk, { "Prop" })
end

local function hayBale(parent: Instance, cf: CFrame)
	return B.cylinder(parent, 2, 3.2, cf * CFrame.new(0, 2, 0) * CFrame.Angles(math.rad(90), 0, 0), {
		color = HAY,
		mat = M.Fabric,
		name = "HayBale",
	})
end

local function tractor(parent: Instance, cf: CFrame)
	local m = B.model(parent, "Tractor", "PROP_TRACTOR")
	local body = B.part(m, V(4, 3, 8), cf * CFrame.new(0, 3, 0), { color = rgb(48, 96, 52), mat = M.Metal })
	B.part(m, V(4.2, 4, 3.6), cf * CFrame.new(0, 6.4, 1.8), { color = rgb(40, 44, 40), mat = M.Metal })
	B.part(m, V(3.8, 0.3, 4), cf * CFrame.new(0, 8.5, 1.8), { color = rgb(48, 96, 52), mat = M.Metal })
	for _, w in
		{ { -2.6, 2.8, 2.6, 2.4 }, { 2.6, 2.8, 2.6, 2.4 }, { -2.4, -2.6, 1.6, 1.4 }, { 2.4, -2.6, 1.6, 1.4 } }
	do
		B.cylinder(
			m,
			w[3],
			w[4] - 0.6,
			cf * CFrame.new(w[1], w[3], w[2]) * CFrame.Angles(0, 0, math.rad(90)),
			{ color = C.Black, mat = M.Plastic }
		)
	end
	B.part(m, V(0.4, 3, 0.4), cf * CFrame.new(1, 5.6, -3), { color = C.DarkSteel, mat = M.Metal }) -- exhaust
	return B.finish(m, body, { "Prop", "Cover" })
end

local function campfire(parent: Instance, cf: CFrame)
	local m = B.model(parent, "Campfire", "PROP_CAMPFIRE")
	local base =
		B.part(m, V(3, 0.2, 3), cf * CFrame.new(0, 0.1, 0), { color = rgb(40, 34, 30), mat = M.Slate })
	for i = 1, 6 do
		local a = i * math.pi / 3
		B.ball(m, V(1, 0.8, 1), cf * CFrame.new(math.cos(a) * 2, 0.4, math.sin(a) * 2), {
			color = C.Steel,
			mat = M.Rock,
		})
	end
	for i = 1, 2 do
		B.part(
			m,
			V(0.5, 0.5, 2.6),
			cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, math.rad(i * 90), math.rad(15)),
			{ color = BARK, mat = M.Wood, canCollide = false }
		)
	end
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = 3, 6
	fire.Parent = base
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = rgb(255, 150, 70), 18, 1.6
	light.Parent = base
	return B.finish(m, base, { "Prop" })
end

local function gravestone(parent: Instance, cf: CFrame, rng: Random)
	local tilt = CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), 0, math.rad(rng:NextNumber(-6, 6)))
	if rng:NextNumber() < 0.25 then
		B.part(parent, V(0.5, 3.6, 0.5), cf * CFrame.new(0, 1.8, 0) * tilt, { color = GRAVE, mat = M.Slate })
		B.part(parent, V(2, 0.5, 0.5), cf * tilt * CFrame.new(0, 2.6, 0), { color = GRAVE, mat = M.Slate })
	else
		B.part(
			parent,
			V(rng:NextNumber(1.8, 2.6), rng:NextNumber(2.2, 3.2), 0.5),
			cf * CFrame.new(0, 1.2, 0) * tilt,
			{ color = GRAVE:Lerp(C.DarkSteel, rng:NextNumber(0, 0.5)), mat = M.Slate, name = "Grave" }
		)
	end
	-- burial mound
	B.part(
		parent,
		V(2.4, 0.3, 5),
		cf * CFrame.new(0, 0.15, 3),
		{ color = SOIL, mat = M.Grass, canCollide = false }
	)
end

local function smallHouse(parent: Instance, cf: CFrame, b: any, name: string, locKey: string, color: Color3)
	return Buildings.build(parent, cf, {
		name = name,
		w = b.w,
		d = b.d,
		floors = b.floors or 1,
		color = color,
		loot = 2,
		zombies = 1,
		locKey = locKey,
	})
end

---------------------------------------------------------------------------------------------------- sites
local builders: { [string]: (parent: Instance, o: CFrame, site: any, rng: Random) -> () } = {}

builders.farm = function(parent, o, s, rng)
	-- barn: walls with a wide front door, gable roof, hay inside
	local bc = o * CFrame.new(s.barn.pos[1], 0, s.barn.pos[2])
	local w, d, h = s.barn.w, s.barn.d, s.barn.h
	local barn = B.model(parent, "Barn", "BLD_BARN")
	local floor = B.part(barn, V(w, 0.6, d), bc * CFrame.new(0, 0.3, 0), { color = BARK, mat = M.Wood })
	B.part(barn, V(w, h, 1), bc * CFrame.new(0, h / 2, -d / 2), { color = BARN_RED, mat = M.Wood })
	B.part(barn, V(1, h, d), bc * CFrame.new(-w / 2, h / 2, 0), { color = BARN_RED, mat = M.Wood })
	B.part(barn, V(1, h, d), bc * CFrame.new(w / 2, h / 2, 0), { color = BARN_RED, mat = M.Wood })
	local door = 10
	local side = (w - door) / 2
	B.part(
		barn,
		V(side, h, 1),
		bc * CFrame.new(-(door + side) / 2, h / 2, d / 2),
		{ color = BARN_RED, mat = M.Wood }
	)
	B.part(
		barn,
		V(side, h, 1),
		bc * CFrame.new((door + side) / 2, h / 2, d / 2),
		{ color = BARN_RED, mat = M.Wood }
	)
	B.part(
		barn,
		V(door, h - 11, 1),
		bc * CFrame.new(0, 11 + (h - 11) / 2, d / 2),
		{ color = BARN_RED, mat = M.Wood }
	)
	B.part(barn, V(door + 1, 0.6, 1.2), bc * CFrame.new(0, 11, d / 2), { color = TRIM, mat = M.Wood })
	-- open door leaf
	B.part(
		barn,
		V(door / 2, 10.5, 0.4),
		bc * CFrame.new(door / 2 + door / 4 + 0.5, 5.4, d / 2 + 2.4) * CFrame.Angles(0, math.rad(-70), 0),
		{ color = BARN_RED, mat = M.Wood }
	)
	gableRoof(
		barn,
		bc * CFrame.new(0, h, 0) * CFrame.Angles(0, math.rad(90), 0),
		d + 2,
		w + 3,
		8,
		rgb(60, 58, 56)
	)
	B.finish(barn, floor, { "Prop" })
	for i = 1, 4 do
		hayBale(parent, bc * CFrame.new(-w / 2 + 4 + (i - 1) * 4.5, 0, -d / 2 + 4))
	end
	marker(parent, bc * CFrame.new(-4, 1.5, -4), "LootSpawn", s)
	marker(parent, bc * CFrame.new(6, 1.5, 2), "LootSpawn", s)
	-- farmhouse (enterable), silo, well, tractor
	smallHouse(
		parent,
		o * CFrame.new(s.house.pos[1], 0, s.house.pos[2]),
		s.house,
		"Farmhouse",
		"osk.farmhouse",
		C.CivCream
	)
	local sc = o * CFrame.new(s.silo.pos[1], 0, s.silo.pos[2])
	local silo = B.model(parent, "Silo", "BLD_SILO")
	local tube = B.cylinder(silo, s.silo.r, s.silo.h, sc * CFrame.new(0, s.silo.h / 2, 0), {
		color = rgb(150, 150, 146),
		mat = M.Metal,
	})
	B.ball(silo, V(s.silo.r * 2, s.silo.r * 1.4, s.silo.r * 2), sc * CFrame.new(0, s.silo.h, 0), {
		color = rgb(120, 120, 116),
		mat = M.Metal,
	})
	B.finish(silo, tube, { "Prop" })
	tractor(parent, o * CFrame.new(10, 0, -20) * CFrame.Angles(0, math.rad(25), 0))
	-- fields: tilled soil, crop rows, a rail fence with a gap on the yard side
	for _, f in s.fields do
		local fc = o * CFrame.new(f.pos[1], 0, f.pos[2])
		pad(parent, fc, f.w, f.d, SOIL, M.Grass)
		for r = 1, f.rows do
			local x = -f.w / 2 + (r - 0.5) * f.w / f.rows
			B.part(parent, V(1.6, 1.8, f.d - 6), fc * CFrame.new(x, 1, 0), {
				color = CROP:Lerp(HAY, rng:NextNumber(0, 0.35)),
				mat = M.Grass,
				canCollide = false,
				name = "Crop",
			})
		end
		local hw, hd = f.w / 2 + 2, f.d / 2 + 2
		railFence(parent, fc, Vector2.new(-hw, hd), Vector2.new(hw, hd), TRIM)
		railFence(parent, fc, Vector2.new(-hw, -hd), Vector2.new(-hw, hd), TRIM)
		railFence(parent, fc, Vector2.new(hw, -hd), Vector2.new(hw, hd), TRIM)
		railFence(parent, fc, Vector2.new(-hw, -hd), Vector2.new(-6, -hd), TRIM)
		railFence(parent, fc, Vector2.new(6, -hd), Vector2.new(hw, -hd), TRIM)
	end
	for _ = 1, s.hay do
		hayBale(
			parent,
			o
				* CFrame.new(rng:NextNumber(-60, 80), 0, rng:NextNumber(-30, 10))
				* CFrame.Angles(0, rng:NextNumber(0, 6), 0)
		)
	end
	Kits.vehicleWreck(
		parent,
		o * CFrame.new(-10, 0, 18) * CFrame.Angles(0, math.rad(70), 0),
		rgb(120, 100, 70)
	)
	Kits.sign(parent, o * CFrame.new(0, 0, -112), s.locKey)
	markers(parent, o, s, rng, 70)
end

builders.camp = function(parent, o, s, rng)
	smallHouse(
		parent,
		o * CFrame.new(s.cabin.pos[1], 0, s.cabin.pos[2]),
		s.cabin,
		"Cabin",
		"osk.cabin",
		rgb(110, 80, 56)
	)
	for i = 1, s.tents do
		local a = (i / s.tents) * math.pi * 2
		local cf = o
			* CFrame.new(math.cos(a) * 32, 0, math.sin(a) * 26 + 6)
			* CFrame.Angles(0, -a + math.pi / 2, 0)
		Kits.tent(parent, cf)
	end
	for i = 1, s.campfires do
		campfire(parent, o * CFrame.new((i - 2) * 16, 0, 6))
		Kits.bench(parent, o * CFrame.new((i - 2) * 16, 0, 11))
	end
	local pond =
		B.part(parent, V(s.pond.w, 1, s.pond.d), o * CFrame.new(s.pond.pos[1], -0.4, s.pond.pos[2]), {
			name = "Pond",
			color = rgb(52, 84, 96),
			mat = Enum.Material.Water,
			canCollide = false,
		})
	pond.Transparency = 0.15
	Kits.vehicleWreck(
		parent,
		o * CFrame.new(-50, 0, 40) * CFrame.Angles(0, math.rad(20), 0),
		rgb(220, 214, 196)
	)
	Kits.vehicleWreck(
		parent,
		o * CFrame.new(-60, 0, 22) * CFrame.Angles(0, math.rad(-35), 0),
		rgb(70, 90, 120)
	)
	Kits.sign(parent, o * CFrame.new(0, 0, 86), s.locKey)
	markers(parent, o, s, rng, 45)
end

builders.gas = function(parent, o, s, rng)
	pad(parent, o * CFrame.new(0, 0, 14), 66, 92, C.Asphalt, M.Asphalt, 0.16)
	local cc = o * CFrame.new(s.canopy.pos[1], 0, s.canopy.pos[2])
	local cw, cd, ch = s.canopy.w, s.canopy.d, s.canopy.h
	local canopy = B.model(parent, "GasCanopy", "BLD_CANOPY")
	local roof = B.part(
		canopy,
		V(cw, 1.4, cd),
		cc * CFrame.new(0, ch, 0),
		{ color = rgb(230, 228, 220), mat = M.Metal }
	)
	B.part(
		canopy,
		V(cw + 0.2, 0.5, cd + 0.2),
		cc * CFrame.new(0, ch - 0.6, 0),
		{ color = C.Red, mat = M.Neon }
	)
	for _, p in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		B.part(canopy, V(1, ch, 1), cc * CFrame.new(p[1] * (cw / 2 - 3), ch / 2, p[2] * (cd / 2 - 3)), {
			color = C.Concrete,
		})
	end
	for i = -1, 1 do
		local ic = cc * CFrame.new(i * 9, 0, 0)
		B.part(canopy, V(3, 0.6, 8), ic * CFrame.new(0, 0.3, 0), { color = C.Concrete })
		for _, z in { -2, 2 } do
			B.part(
				canopy,
				V(1.6, 4.4, 1.2),
				ic * CFrame.new(0, 2.8, z),
				{ color = rgb(200, 40, 36), mat = M.Plastic }
			)
		end
	end
	B.finish(canopy, roof, { "Prop" })
	smallHouse(
		parent,
		o * CFrame.new(s.store.pos[1], 0, s.store.pos[2]),
		s.store,
		"GasStore",
		"osk.gas.store",
		C.CivBlue
	)
	Kits.vehicleWreck(
		parent,
		o * CFrame.new(-6, 0, -26) * CFrame.Angles(0, math.rad(95), 0),
		rgb(160, 40, 40)
	)
	Kits.vehicleWreck(parent, o * CFrame.new(14, 0, 12) * CFrame.Angles(0, math.rad(10), 0))
	Kits.dumpster(parent, o * CFrame.new(26, 0, 52))
	Kits.barrel(parent, o * CFrame.new(24, 0, 30), true)
	Kits.barrel(parent, o * CFrame.new(26, 0, 33), true)
	Kits.lamp(parent, o * CFrame.new(-26, 0, -40))
	Kits.sign(parent, o * CFrame.new(-28, 0, -10) * CFrame.Angles(0, math.rad(90), 0), s.locKey)
	markers(parent, o, s, rng, 25)
end

builders.checkpoint = function(parent, o, s, rng)
	Kits.tower(parent, o * CFrame.new(10, 0, -24), 20)
	for i = -1, 1 do
		Kits.sandbags(parent, o * CFrame.new(-28, 0, i * 9) * CFrame.Angles(0, math.rad(90), 0), 8)
	end
	-- barriers on both road shoulders (the lane stays open)
	for i = 0, 2 do
		Kits.barrier(parent, o * CFrame.new(38, 0, -18 + i * 7) * CFrame.Angles(0, math.rad(90), 0))
		Kits.barrier(parent, o * CFrame.new(76, 0, -18 + i * 7) * CFrame.Angles(0, math.rad(90), 0))
	end
	Kits.tent(parent, o * CFrame.new(-8, 0, 12))
	Kits.tent(parent, o * CFrame.new(-8, 0, 26))
	for i = 1, 3 do
		Kits.militaryCrate(parent, o * CFrame.new(10 + i * 3.2, 0, 14))
	end
	Kits.container(parent, o * CFrame.new(14, 0, 34) * CFrame.Angles(0, math.rad(90), 0), C.Olive)
	Kits.floodlightPost(parent, o * CFrame.new(24, 0, -6))
	Kits.generator(parent, o * CFrame.new(-16, 0, -14))
	Kits.vehicleWreck(parent, o * CFrame.new(-2, 0, -36) * CFrame.Angles(0, math.rad(30), 0), C.Olive)
	Kits.barrel(parent, o * CFrame.new(-18, 0, -20), true)
	Kits.barrel(parent, o * CFrame.new(-20, 0, -18), true)
	Kits.sign(parent, o * CFrame.new(30, 0, -34), s.locKey)
	markers(parent, o, s, rng, 30)
end

builders.cemetery = function(parent, o, s, rng)
	local hw, hd = s.size[1] / 2, s.size[2] / 2
	pad(parent, o, s.size[1], s.size[2], rgb(58, 70, 46), M.Grass, 0.1)
	-- iron fence with the gate on the south side
	local function iron(a: Vector2, b: Vector2)
		local len = (b - a).Magnitude
		local mid = (a + b) / 2
		local yaw = math.atan2(-(b.Y - a.Y), b.X - a.X)
		local base = o * CFrame.new(mid.X, 0, mid.Y) * CFrame.Angles(0, yaw, 0)
		B.part(parent, V(len, 0.3, 0.3), base * CFrame.new(0, 5.2, 0), { color = IRON, mat = M.Metal })
		B.part(parent, V(len, 0.3, 0.3), base * CFrame.new(0, 1, 0), { color = IRON, mat = M.Metal })
		-- the bars: one see-through panel (cheap) + posts
		local bars = B.part(parent, V(len, 4.6, 0.2), base * CFrame.new(0, 3.1, 0), {
			color = IRON,
			mat = M.Metal,
			name = "IronBars",
		})
		bars.Transparency = 0.6
		game:GetService("CollectionService"):AddTag(bars, "Wire") -- bullets pass (E58)
		for i = 0, math.max(1, math.floor(len / 20)) do
			B.part(
				parent,
				V(0.8, 6.4, 0.8),
				base * CFrame.new(-len / 2 + i * len / math.max(1, math.floor(len / 20)), 3.2, 0),
				{ color = IRON, mat = M.Metal }
			)
		end
	end
	iron(Vector2.new(-hw, hd), Vector2.new(hw, hd))
	iron(Vector2.new(-hw, -hd), Vector2.new(-hw, hd))
	iron(Vector2.new(hw, -hd), Vector2.new(hw, hd))
	iron(Vector2.new(-hw, -hd), Vector2.new(-6, -hd))
	iron(Vector2.new(6, -hd), Vector2.new(hw, -hd))
	-- graves in rows, a path down the middle
	local g = s.graves
	for r = 1, g.rows do
		for c = 1, g.cols do
			local x = (c - (g.cols + 1) / 2) * g.gap[1]
			if math.abs(x) > 5 and rng:NextNumber() < 0.9 then
				local z = -hd + 18 + (r - 1) * g.gap[2]
				gravestone(parent, o * CFrame.new(x + rng:NextNumber(-1, 1), 0, z), rng)
			end
		end
	end
	-- crypt: stone box, dark doorway, gable roof; loot inside
	local cc = o * CFrame.new(s.crypt.pos[1], 0, s.crypt.pos[2])
	local cw, cd = s.crypt.w, s.crypt.d
	local crypt = B.model(parent, "Crypt", "BLD_CRYPT")
	local base = B.part(crypt, V(cw, 0.8, cd), cc * CFrame.new(0, 0.4, 0), { color = GRAVE, mat = M.Slate })
	B.part(crypt, V(cw, 10, 1), cc * CFrame.new(0, 5, cd / 2), { color = GRAVE, mat = M.Slate })
	B.part(crypt, V(1, 10, cd), cc * CFrame.new(-cw / 2, 5, 0), { color = GRAVE, mat = M.Slate })
	B.part(crypt, V(1, 10, cd), cc * CFrame.new(cw / 2, 5, 0), { color = GRAVE, mat = M.Slate })
	B.part(
		crypt,
		V((cw - 5) / 2, 10, 1),
		cc * CFrame.new(-(cw + 5) / 4, 5, -cd / 2),
		{ color = GRAVE, mat = M.Slate }
	)
	B.part(
		crypt,
		V((cw - 5) / 2, 10, 1),
		cc * CFrame.new((cw + 5) / 4, 5, -cd / 2),
		{ color = GRAVE, mat = M.Slate }
	)
	B.part(crypt, V(5, 3, 1), cc * CFrame.new(0, 8.5, -cd / 2), { color = GRAVE, mat = M.Slate })
	gableRoof(crypt, cc * CFrame.new(0, 10, 0), cw + 2, cd + 2, 5, rgb(70, 72, 70))
	B.finish(crypt, base, { "Prop" })
	marker(parent, cc * CFrame.new(0, 1.5, 2), "LootSpawn", s)
	local glow = B.part(parent, V(0.8, 1.2, 0.8), cc * CFrame.new(0, 1.4, -cd / 2 - 2), {
		color = rgb(150, 220, 140),
		mat = M.Neon,
		canCollide = false,
		name = "GraveLantern",
	})
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = rgb(150, 230, 150), 16, 1
	l.Parent = glow
	for _ = 1, 7 do
		deadTree(
			parent,
			o * CFrame.new(rng:NextNumber(-hw + 6, hw - 6), 0, rng:NextNumber(-hd + 6, hd - 6)),
			rng
		)
	end
	Kits.sign(parent, o * CFrame.new(14, 0, -hd - 6), s.locKey)
	markers(parent, o, s, rng, 60)
end

---------------------------------------------------------------------------------------------------- placement rules
local zones = Config.get("Zones")
local roads = Config.get("Roads")

local function inZone(x: number, z: number, margin: number): boolean
	for _, zc in zones do
		if
			math.abs(x - zc.center[1]) <= zc.size[1] / 2 + margin
			and math.abs(z - zc.center[2]) <= zc.size[2] / 2 + margin
		then
			return true
		end
	end
	-- E67: the frontiers plant their own woods
	local fr = Config.get("Frontiers")
	local h = fr.size / 2 + margin
	for _, s in fr.sites do
		if math.abs(x - s.center[1]) <= h and math.abs(z - s.center[2]) <= h then
			return true
		end
	end
	return false
end

local function nearRoad(x: number, z: number, margin: number): boolean
	local half = roads.width / 2 + margin
	for _, s in roads.segments do
		local x0, x1 = math.min(s.a[1], s.b[1]), math.max(s.a[1], s.b[1])
		local z0, z1 = math.min(s.a[2], s.b[2]), math.max(s.a[2], s.b[2])
		if x >= x0 - half and x <= x1 + half and z >= z0 - half and z <= z1 + half then
			return true
		end
	end
	for _, l in roads.lots do
		if
			math.abs(x - l.pos[1]) <= l.size[1] / 2 + margin
			and math.abs(z - l.pos[2]) <= l.size[2] / 2 + margin
		then
			return true
		end
	end
	return false
end

-- exported for Outskirts.spec / the map: a point is free for a tree
function O.free(x: number, z: number, cfg: any): boolean
	if inZone(x, z, 8) or nearRoad(x, z, 8) then
		return false
	end
	for _, s in cfg.sites do
		local r = s.kind == "cemetery" and 130 or 95
		if (Vector2.new(x, z) - Vector2.new(s.pos[1], s.pos[2])).Magnitude < r then
			return false
		end
	end
	-- E26: the sky lift's ground station
	local lift = Config.get("SkyIsland").ground
	if (Vector2.new(x, z) - Vector2.new(lift[1], lift[2])).Magnitude < 40 then
		return false
	end
	local pl = cfg.powerLine
	if
		math.abs(x - pl.from[1]) < 14
		and z >= math.min(pl.from[2], pl.to[2]) - 14
		and z <= math.max(pl.from[2], pl.to[2]) + 14
	then
		return false
	end
	local b = cfg.border
	if x < b.minX + 12 or x > b.maxX - 12 or z < b.minZ + 12 or z > b.maxZ - 12 then
		return false
	end
	if math.abs(x - b.gate.x) < b.gate.width and z < b.minZ + 60 then
		return false
	end
	return true
end

---------------------------------------------------------------------------------------------------- power line
local function pylon(parent: Instance, cf: CFrame, h: number)
	local m = B.model(parent, "Pylon", "PROP_PYLON")
	local core =
		B.part(m, V(1.2, h, 1.2), cf * CFrame.new(0, h / 2, 0), { color = C.DarkSteel, mat = M.Metal })
	for _, s in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		B.part(
			m,
			V(0.6, h * 0.62, 0.6),
			cf
				* CFrame.new(s[1] * 2.2, h * 0.3, s[2] * 2.2)
				* CFrame.Angles(math.rad(-s[2] * 6), 0, math.rad(s[1] * 6)),
			{ color = C.DarkSteel, mat = M.Metal }
		)
	end
	B.part(m, V(16, 0.8, 0.8), cf * CFrame.new(0, h - 2, 0), { color = C.DarkSteel, mat = M.Metal })
	B.part(m, V(10, 0.8, 0.8), cf * CFrame.new(0, h - 7, 0), { color = C.DarkSteel, mat = M.Metal })
	return B.finish(m, core, { "Prop" })
end

local function powerLine(parent: Instance, pl: any)
	local a = Vector3.new(pl.from[1], 0, pl.from[2])
	local b = Vector3.new(pl.to[1], 0, pl.to[2])
	local n = math.max(1, math.floor((b - a).Magnitude / pl.every))
	local prev: Vector3? = nil
	for i = 0, n do
		local p = a:Lerp(b, i / n)
		pylon(parent, CFrame.lookAt(p, p + (b - a).Unit), pl.height)
		if prev then
			for _, off in { -7.5, 7.5, -4.5, 4.5 } do
				local y = math.abs(off) > 6 and pl.height - 2.6 or pl.height - 7.6
				local p0 = prev + Vector3.new(off, y, 0)
				local p1 = p + Vector3.new(off, y, 0)
				local wire =
					B.part(parent, V(0.15, 0.15, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1), {
						color = C.Black,
						mat = M.Metal,
						canCollide = false,
						canQuery = false,
						name = "Wire",
					})
				wire.CastShadow = false
			end
		end
		prev = p
	end
end

---------------------------------------------------------------------------------------------------- border
local function wallRun(parent: Instance, a: Vector3, b: Vector3, bc: any)
	local len = (b - a).Magnitude
	local n = math.max(1, math.ceil(len / bc.segment))
	for i = 1, n do
		local p0, p1 = a:Lerp(b, (i - 1) / n), a:Lerp(b, i / n)
		local mid = (p0 + p1) / 2
		local cf = CFrame.lookAt(mid, p1)
		local seg = (p1 - p0).Magnitude
		B.part(parent, V(bc.thickness, bc.height, seg), cf * CFrame.new(0, bc.height / 2, 0), {
			color = rgb(150, 146, 138),
			mat = M.Concrete,
			name = "QuarantineWall",
		})
		B.part(parent, V(bc.thickness + 0.6, 0.6, seg), cf * CFrame.new(0, bc.height + 0.3, 0), {
			color = rgb(120, 116, 110),
			mat = M.Concrete,
		})
		-- hazard stripe and razor wire
		B.part(
			parent,
			V(bc.thickness + 0.1, 1.2, seg),
			cf * CFrame.new(0, 2.2, 0),
			{ color = C.Amber, mat = M.Plastic }
		)
		local wire = B.cylinder(
			parent,
			0.8,
			seg,
			cf * CFrame.new(0, bc.height + 1.4, 0) * CFrame.Angles(math.rad(90), 0, 0),
			{
				color = rgb(90, 90, 92),
				mat = M.Metal,
				canCollide = false,
			}
		)
		wire.Transparency = 0.35
	end
end

local function gate(parent: Instance, cfg: any)
	local bc = cfg.border
	local g = bc.gate
	local o = CFrame.new(g.x, 0, bc.minZ)
	local m = B.model(parent, "QuarantineGate", "BLD_GATE")
	local hw = g.width / 2
	local left = B.part(m, V(8, bc.height + 10, 8), o * CFrame.new(-hw - 4, (bc.height + 10) / 2, 0), {
		color = rgb(130, 126, 118),
	})
	B.part(
		m,
		V(8, bc.height + 10, 8),
		o * CFrame.new(hw + 4, (bc.height + 10) / 2, 0),
		{ color = rgb(130, 126, 118) }
	)
	B.part(m, V(g.width + 16, 5, 8), o * CFrame.new(0, bc.height + 7.5, 0), { color = rgb(110, 106, 100) })
	B.part(
		m,
		V(g.width + 16.2, 1.4, 8.2),
		o * CFrame.new(0, bc.height + 7.5, 0),
		{ color = C.Amber, mat = M.Plastic }
	)
	-- sealed: two steel leaves, welded shut
	for _, sx in { -1, 1 } do
		B.part(m, V(hw, bc.height, 1.2), o * CFrame.new(sx * hw / 2, bc.height / 2, 0), {
			color = rgb(70, 74, 70),
			mat = M.Metal,
			name = "GateLeaf",
		})
	end
	local board = B.part(m, V(g.width - 4, 5, 0.4), o * CFrame.new(0, bc.height + 7.5, 4.3), {
		color = C.DarkOlive,
		mat = M.Metal,
	})
	board:SetAttribute("LocKey", g.locKey)
	game:GetService("CollectionService"):AddTag(board, "ZoneLabel")
	B.finish(m, left, { "Prop" })
	-- the inside of the gate: containers, sandbags, floodlights, a tower each side
	Kits.container(parent, o * CFrame.new(-hw - 22, 0, 10), C.Rust)
	Kits.container(parent, o * CFrame.new(hw + 22, 0, 12) * CFrame.Angles(0, math.rad(8), 0), C.Olive)
	Kits.sandbags(parent, o * CFrame.new(0, 0, 18), 14)
	Kits.floodlightPost(parent, o * CFrame.new(-hw - 6, 0, 8))
	Kits.floodlightPost(parent, o * CFrame.new(hw + 6, 0, 8))
	Kits.tower(parent, o * CFrame.new(-hw - 40, 0, 10), 24)
	Kits.tower(parent, o * CFrame.new(hw + 40, 0, 10), 24)
end

local function border(parent: Instance, cfg: any, rng: Random)
	local bc = cfg.border
	local x0, x1, z0, z1 = bc.minX, bc.maxX, bc.minZ, bc.maxZ
	local t = bc.thickness / 2
	local gx, gw = bc.gate.x, bc.gate.width / 2 + 8
	-- south side split around the gate; then east, north, west
	wallRun(parent, Vector3.new(x0, 0, z0 - t), Vector3.new(gx - gw, 0, z0 - t), bc)
	wallRun(parent, Vector3.new(gx + gw, 0, z0 - t), Vector3.new(x1, 0, z0 - t), bc)
	wallRun(parent, Vector3.new(x1 + t, 0, z0), Vector3.new(x1 + t, 0, z1), bc)
	wallRun(parent, Vector3.new(x1, 0, z1 + t), Vector3.new(x0, 0, z1 + t), bc)
	wallRun(parent, Vector3.new(x0 - t, 0, z1), Vector3.new(x0 - t, 0, z0), bc)
	gate(parent, cfg)
	-- towers + warning signs along the inside (skipping the gate)
	local sides = {
		{ Vector3.new(x0, 0, z0 + 8), Vector3.new(x1, 0, z0 + 8), 0 },
		{ Vector3.new(x1 - 8, 0, z0), Vector3.new(x1 - 8, 0, z1), 90 },
		{ Vector3.new(x1, 0, z1 - 8), Vector3.new(x0, 0, z1 - 8), 180 },
		{ Vector3.new(x0 + 8, 0, z1), Vector3.new(x0 + 8, 0, z0), 270 },
	}
	for _, s in sides do
		local len = (s[2] - s[1]).Magnitude
		local dir = (s[2] - s[1]).Unit
		local d = bc.towerEvery / 2
		while d < len do
			local p = s[1] + dir * d
			if math.abs(p.X - gx) > 70 or s[3] ~= 0 then
				Kits.tower(parent, CFrame.new(p) * CFrame.Angles(0, math.rad(s[3]), 0), 22)
			end
			local q = s[1] + dir * (d + bc.signEvery / 2)
			if (q - s[1]).Magnitude < len and (math.abs(q.X - gx) > 70 or s[3] ~= 0) then
				Kits.sign(
					parent,
					CFrame.new(q) * CFrame.Angles(0, math.rad(s[3] + 180), 0),
					"osk.sign.quarantine"
				)
			end
			d += bc.towerEvery
		end
	end
	-- mountains outside the wall: ridges of two wedges, grass foothills, rock tops
	local mc = bc.mountains
	for _ = 1, mc.count do
		-- pick a side weighted by its length, then a point outside it
		local side = rng:NextInteger(1, 4)
		-- size first: the ridge is pushed out by its half-diagonal so no part of it can reach inside the wall
		local w = rng:NextNumber(mc.width[1], mc.width[2])
		local l = rng:NextNumber(mc.width[1], mc.width[2]) * 1.4
		local reach = math.sqrt(l * l + w * w) / 2
		local depth = rng:NextNumber(mc.from, mc.to)
		local out = depth + reach
		local x, z
		if side == 1 then
			x, z = rng:NextNumber(x0 - 300, x1 + 300), z0 - out
		elseif side == 2 then
			x, z = x1 + out, rng:NextNumber(z0 - 300, z1 + 300)
		elseif side == 3 then
			x, z = rng:NextNumber(x0 - 300, x1 + 300), z1 + out
		else
			x, z = x0 - out, rng:NextNumber(z0 - 300, z1 + 300)
		end
		local h = rng:NextNumber(mc.height[1], mc.height[2])
			* (0.6 + 0.4 * (depth - mc.from) / (mc.to - mc.from))
		local tall = h > (mc.height[1] + mc.height[2]) / 2
		local col = if tall then rgb(104, 100, 92) else rgb(70, 86, 58)
		local mat = if tall then M.Rock else M.Grass
		local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 180)), 0)
		local ridge = B.model(parent, "Mountain", "PROP_MOUNTAIN")
		-- E67: a sculpted mountain; its square base fits inside the ridge's old footprint. Snow in the north and beside
		-- the winter world, table mountains now and then, grey rock everywhere else.
		local cold = z > z1 - 500 or (x < x0 and z < 500)
		local kind = if cold
			then "MountainSnow"
			elseif rng:NextNumber() < 0.2 then "MountainGreen"
			else "MountainGrey"
		local art =
			Art.add(ridge, kind, cf * CFrame.new(0, -h * 0.04, 0), math.sqrt(l * l + w * w) / math.sqrt(2))
		if art then
			art.Size = Vector3.new(art.Size.X, math.max(h, art.Size.Y * 0.7), art.Size.Z)
			art.CFrame = cf * CFrame.new(0, art.Size.Y * 0.46, 0)
			art.CanCollide, art.CanQuery = true, true
			B.finish(ridge, art, { "Terrain" })
			continue
		end
		local a = B.wedge(ridge, V(l, h, w / 2), cf * CFrame.new(0, h / 2, w / 4), { color = col, mat = mat })
		B.wedge(
			ridge,
			V(l, h, w / 2),
			cf * CFrame.new(0, h / 2, -w / 4) * CFrame.Angles(0, math.rad(180), 0),
			{ color = col, mat = mat }
		)
		if tall and z > z1 then
			-- snow on the northern peaks
			local sh = h * 0.22
			local sw = w * 0.22
			B.wedge(
				ridge,
				V(l * 0.98, sh, sw / 2),
				cf * CFrame.new(0, h - sh / 2, sw / 4),
				{ color = C.Snow, mat = M.Snow }
			)
			B.wedge(
				ridge,
				V(l * 0.98, sh, sw / 2),
				cf * CFrame.new(0, h - sh / 2, -sw / 4) * CFrame.Angles(0, math.rad(180), 0),
				{ color = C.Snow, mat = M.Snow }
			)
		end
		B.finish(ridge, a :: any, { "Terrain" })
	end
	-- the tree belt between the regions and the wall
	local placed, tries = 0, 0
	while placed < bc.beltTrees and tries < bc.beltTrees * 12 do
		tries += 1
		local side = rng:NextInteger(1, 4)
		local depth = rng:NextNumber(14, bc.beltDepth)
		local x, z
		if side == 1 then
			x, z = rng:NextNumber(x0, x1), z0 + depth
		elseif side == 2 then
			x, z = x1 - depth, rng:NextNumber(z0, z1)
		elseif side == 3 then
			x, z = rng:NextNumber(x0, x1), z1 - depth
		else
			x, z = x0 + depth, rng:NextNumber(z0, z1)
		end
		if O.free(x, z, cfg) then
			tree(parent, CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng)
			placed += 1
		end
	end
end

---------------------------------------------------------------------------------------------------- build
function O.build(root: Instance): number
	local cfg = Config.get("Outskirts")
	local rng = Random.new(cfg.seed)
	local folder = Instance.new("Folder")
	folder.Name = "Outskirts"
	folder.Parent = root
	for _, s in cfg.sites do
		local f = Instance.new("Folder")
		f.Name = s.id
		f.Parent = folder
		local o = CFrame.new(s.pos[1], 0, s.pos[2]) * CFrame.Angles(0, math.rad(s.rot), 0)
		local build = builders[s.kind]
		if build then
			build(f, o, s, rng)
		end
	end
	local forests = Instance.new("Folder")
	forests.Name = "Forests"
	forests.Parent = folder
	for _, fr in cfg.forests do
		local placed, tries = 0, 0
		while placed < fr.trees and tries < fr.trees * 15 do
			tries += 1
			local x, z = rng:NextNumber(fr.x[1], fr.x[2]), rng:NextNumber(fr.z[1], fr.z[2])
			if O.free(x, z, cfg) then
				tree(forests, CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng)
				placed += 1
			end
		end
	end
	powerLine(folder, cfg.powerLine)
	border(folder, cfg, rng)
	local n = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return O
