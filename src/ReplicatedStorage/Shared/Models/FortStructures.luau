--!strict
-- Phase E61: the structures players build at the Fort (Config/FortBuild), three levels each, at most 150 parts. Used by
-- the server (the real ones) and by the Build screen (previews). A model stands on the ground at its pivot, about
-- 16 x 16 studs, front = local -Z. Moving pieces are sub-models with attribute Spin (radians per second) and Axis
-- ("X" "Y" "Z"), turned by FortBuildController; named parts are effect anchors: Nozzle, Muzzle, Coil, Fire, Smoke, Dog.
local S = {}

local M = Enum.Material
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local OLIVE, DARK, STEEL, CONCRETE, WOOD, PLANK =
	rgb(75, 83, 50),
	rgb(45, 48, 52),
	rgb(98, 104, 110),
	rgb(134, 132, 124),
	rgb(104, 76, 50),
	rgb(140, 108, 72)
local RUST, SAND, AMBER, RED, WHITE, BLACK =
	rgb(122, 68, 42),
	rgb(154, 138, 98),
	rgb(235, 160, 30),
	rgb(170, 42, 38),
	rgb(214, 212, 204),
	rgb(22, 23, 25)
local GLASS, LEAF, SOIL, COPPER, SPARK, HOT =
	rgb(170, 205, 200),
	rgb(82, 128, 52),
	rgb(70, 52, 38),
	rgb(176, 104, 62),
	rgb(130, 200, 255),
	rgb(255, 130, 40)

type Opt = {
	name: string?,
	rot: Vector3?, -- degrees
	alpha: number?,
	solid: boolean?,
	shape: Enum.PartType?,
	wedge: boolean?,
	light: { any }?, -- { range, brightness, color? }
}

local function part(
	parent: Instance,
	size: Vector3,
	at: Vector3,
	color: Color3,
	mat: Enum.Material,
	o: Opt?
): BasePart
	local opt: Opt = o or {}
	local p: BasePart
	if opt.wedge then
		p = Instance.new("WedgePart")
	else
		local block = Instance.new("Part")
		block.Shape = opt.shape or Enum.PartType.Block
		p = block
	end
	p.Name = opt.name or "Part"
	p.Size, p.Color, p.Material = size, color, mat
	local r = opt.rot or Vector3.zero
	p.CFrame = CFrame.new(at) * CFrame.fromEulerAnglesYXZ(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
	p.Transparency = opt.alpha or 0
	p.Anchored, p.CanTouch = true, false
	p.CanCollide = if opt.solid ~= nil then opt.solid else size.Magnitude > 2.2
	p.CanQuery = p.CanCollide
	p.CastShadow = size.Magnitude > 3 and (opt.alpha or 0) < 0.4
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if opt.light then
		local l = Instance.new("PointLight")
		l.Range, l.Brightness, l.Color, l.Shadows = opt.light[1], opt.light[2], opt.light[3] or color, false
		l.Parent = p
	end
	p.Parent = parent
	return p
end

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- upright cylinder (radius, height) with its foot at `at`
local function pole(
	parent: Instance,
	r: number,
	h: number,
	at: Vector3,
	color: Color3,
	mat: Enum.Material,
	o: Opt?
): BasePart
	local opt = table.clone(o or {}) :: Opt
	opt.shape, opt.rot = Enum.PartType.Cylinder, v(0, 0, 90)
	return part(parent, v(h, r * 2, r * 2), at + v(0, h / 2, 0), color, mat, opt)
end

-- lying cylinder along `axis` ("X" or "Z"), centred at `at`
local function log(
	parent: Instance,
	r: number,
	l: number,
	at: Vector3,
	axis: string,
	color: Color3,
	mat: Enum.Material,
	o: Opt?
): BasePart
	local opt = table.clone(o or {}) :: Opt
	opt.shape, opt.rot = Enum.PartType.Cylinder, if axis == "Z" then v(0, 90, 0) else Vector3.zero
	return part(parent, v(l, r * 2, r * 2), at, color, mat, opt)
end

-- straight bar between two points
local function bar(
	parent: Instance,
	a: Vector3,
	b: Vector3,
	w: number,
	color: Color3,
	mat: Enum.Material,
	solid: boolean?
): BasePart
	local p = part(parent, v(w, w, (b - a).Magnitude), a, color, mat, { solid = solid == true })
	p.CFrame = CFrame.lookAt(
		(a + b) / 2,
		b,
		if math.abs((b - a).Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	)
	return p
end

-- moving piece: its parts turn around the pivot `at`
local function rotor(parent: Instance, at: Vector3, axis: string, speed: number): Model
	local m = Instance.new("Model")
	m.Name = "Rotor"
	m:SetAttribute("Spin", speed)
	m:SetAttribute("Axis", axis)
	m:SetAttribute("At", at)
	m.Parent = parent
	return m
end

local function slab(m: Instance, w: number, d: number, color: Color3?)
	part(m, v(w, 0.5, d), v(0, 0.25, 0), color or CONCRETE, M.Concrete, { name = "Slab", solid = true })
end

local function crate(m: Instance, at: Vector3, s: number, color: Color3?, yaw: number?)
	part(m, v(s, s, s), at + v(0, s / 2, 0), color or OLIVE, M.WoodPlanks, { rot = v(0, yaw or 0, 0) })
	part(
		m,
		v(s * 1.03, s * 0.12, s * 1.03),
		at + v(0, s * 0.8, 0),
		DARK,
		M.Metal,
		{ rot = v(0, yaw or 0, 0) }
	)
end

local function sandbags(m: Instance, a: Vector3, b: Vector3, rows: number)
	local n = math.max(1, math.floor((b - a).Magnitude / 2.1 + 0.5))
	local yaw = math.deg(math.atan2(-(b - a).Z, (b - a).X))
	for r = 0, rows - 1 do
		for i = 0, n - 1 - r % 2 do
			local f = (i + 0.5 + (r % 2) * 0.5) / n
			part(m, v(2.1, 0.75, 1.15), a:Lerp(b, f) + v(0, 0.38 + r * 0.7, 0), SAND, M.Fabric, {
				rot = v(0, yaw + (i * 31 + r * 17) % 9 - 4, 0),
			})
		end
	end
end

local function lamp(m: Instance, at: Vector3, color: Color3?)
	part(m, v(0.7, 0.35, 0.7), at, color or rgb(255, 226, 170), M.Neon, { light = { 18, 1.1 } })
	part(m, v(0.95, 0.15, 0.95), at + v(0, 0.25, 0), DARK, M.Metal)
end

local build: { [string]: (Model, number) -> () } = {}

------------------------------------------------------------------ inside the walls

build.power = function(m, l)
	slab(m, 15, 14)
	-- generator block with cooling fins, fan and exhausts
	part(m, v(7.5, 4.2, 4.4), v(-2.5, 2.6, 1.5), OLIVE, M.Metal)
	part(m, v(7.8, 0.4, 4.7), v(-2.5, 4.8, 1.5), DARK, M.DiamondPlate)
	for i = 0, 5 do
		part(m, v(0.25, 2.6, 0.3), v(-5.4 + i * 0.65, 2.6, -0.8), DARK, M.Metal, { solid = false })
	end
	log(m, 1.5, 0.35, v(0, 2.7, -0.8), "Z", BLACK, M.Metal, { solid = false })
	local fan = rotor(m, v(0, 2.7, -1.05), "Z", 9)
	for i = 0, 3 do
		part(
			fan,
			v(2.6, 0.45, 0.12),
			v(0, 2.7, -1.05),
			STEEL,
			M.Metal,
			{ rot = v(0, 0, i * 45), solid = false }
		)
	end
	for i = 0, l - 1 do
		pole(m, 0.35, 3.4, v(-5 + i * 1.4, 4.9, 2.6), RUST, M.CorrodedMetal)
		pole(m, 0.45, 0.3, v(-5 + i * 1.4, 8.2, 2.6), BLACK, M.Metal, { name = "Smoke" })
	end
	-- fuel tank on legs
	log(m, 1.5, 5, v(4.5, 3, 3), "Z", RUST, M.CorrodedMetal)
	for _, z in { 1.3, 4.7 } do
		part(m, v(2.4, 1.8, 0.4), v(4.5, 1.2, z), DARK, M.Metal)
	end
	bar(m, v(3.2, 2.4, 1), v(1.2, 2, 1.4), 0.25, COPPER, M.Metal)
	-- switchboard
	part(m, v(3, 4, 0.8), v(4.8, 2.5, -3.6), DARK, M.Metal)
	for i = 0, 3 do
		part(
			m,
			v(0.3, 0.3, 0.1),
			v(3.9 + i * 0.6, 3.7, -4.05),
			i <= l and rgb(110, 220, 90) or RED,
			M.Neon,
			{ solid = false }
		)
	end
	part(m, v(1.9, 1.1, 0.08), v(4.8, 2.5, -4.04), AMBER, M.Metal, { solid = false })
	lamp(m, v(4.8, 5, -3.9))
	if l >= 2 then -- solar rows
		for i = 0, 2 do
			local x = -5 + i * 3.4
			bar(m, v(x, 0.5, -4.6), v(x, 2.2, -4.6), 0.25, STEEL, M.Metal)
			part(m, v(3.1, 0.15, 3), v(x, 2.4, -4.8), rgb(28, 44, 86), M.Glass, { rot = v(-28, 0, 0) })
			part(
				m,
				v(3.25, 0.1, 0.12),
				v(x, 2.32, -4.8),
				WHITE,
				M.Metal,
				{ rot = v(-28, 0, 0), solid = false }
			)
			part(
				m,
				v(0.12, 0.1, 3.05),
				v(x, 2.34, -4.8),
				WHITE,
				M.Metal,
				{ rot = v(-28, 0, 0), solid = false }
			)
		end
	end
	if l >= 3 then -- wind turbine, seen from the whole Fort
		pole(m, 0.6, 21, v(6, 0.5, 5.6), WHITE, M.Metal)
		part(m, v(1.2, 1.2, 2.6), v(6, 21.8, 5.2), WHITE, M.Metal)
		local blades = rotor(m, v(6, 21.8, 3.7), "Z", 1.7)
		part(blades, v(1, 1, 0.6), v(6, 21.8, 3.7), DARK, M.Metal)
		for i = 0, 2 do
			local a = math.rad(i * 120)
			part(
				blades,
				v(0.9, 7.2, 0.18),
				v(6, 21.8, 3.7) + v(-math.sin(a), math.cos(a), 0) * 4,
				WHITE,
				M.Metal,
				{ rot = v(0, 0, i * 120), solid = false }
			)
		end
		part(m, v(0.4, 0.4, 0.4), v(6, 22.7, 5.6), RED, M.Neon, { light = { 14, 1.4 } })
	end
end

build.crew = function(m, l)
	slab(m, 15, 13)
	-- open workshop: posts, corrugated roof, back wall with tools
	for _, x in { -6.5, 6.5 } do
		for _, z in { -4.5, 5 } do
			part(m, v(0.6, 7 + (z > 0 and 1.4 or 0), 0.6), v(x, 3.9 + (z > 0 and 0.7 or 0), z), WOOD, M.Wood)
		end
	end
	for i = 0, 4 do
		part(
			m,
			v(2.85, 0.22, 11.4),
			v(-5.7 + i * 2.85, 8.2, 0.2),
			i % 2 == 0 and RUST or STEEL,
			M.CorrodedMetal,
			{
				rot = v(-8.3, 0, 0),
			}
		)
	end
	part(m, v(13.2, 5.6, 0.4), v(0, 3.3, 5.2), PLANK, M.WoodPlanks)
	for i = 0, 5 do
		local x = -5 + i * 2
		part(m, v(0.18, 1.5, 0.15), v(x, 4.1, 4.9), WOOD, M.Wood, { solid = false })
		part(m, v(0.8, 0.45, 0.2), v(x, 4.9, 4.9), i % 2 == 0 and STEEL or RED, M.Metal, { solid = false })
	end
	-- bench with vice, saw horse, welding bottles
	part(m, v(6, 0.35, 2.2), v(-2.6, 3.1, 3.5), PLANK, M.WoodPlanks)
	for _, x in { -5.2, 0 } do
		part(m, v(0.35, 2.5, 1.9), v(x, 1.7, 3.5), WOOD, M.Wood)
	end
	part(m, v(0.9, 0.7, 0.7), v(-4.4, 3.6, 3), STEEL, M.Metal, { solid = false })
	part(m, v(1.6, 0.5, 0.9), v(-1.6, 3.5, 3.5), RED, M.Metal, { solid = false })
	pole(m, 0.5, 3.6, v(4.6, 0.5, 4), rgb(60, 92, 130), M.Metal)
	pole(m, 0.5, 3.2, v(5.7, 0.5, 4), rgb(170, 60, 40), M.Metal)
	for _, x in { -4, 0.5 } do
		bar(m, v(x, 0.5, -3.3), v(x, 2.6, -2.6), 0.3, WOOD, M.Wood)
		bar(m, v(x, 0.5, -1.9), v(x, 2.6, -2.6), 0.3, WOOD, M.Wood)
	end
	part(m, v(7, 0.45, 0.9), v(-1.8, 2.8, -2.6), PLANK, M.Wood)
	lamp(m, v(0, 7.2, 1))
	crate(m, v(4.6, 0.5, -2.6), 2, nil, 14)
	if l >= 2 then -- timber store and scaffolding
		for i = 0, 5 do
			log(m, 0.42, 7, v(-7.9 + (i % 3) * 0.85, 0.9 + math.floor(i / 3) * 0.78, 0), "Z", WOOD, M.Wood)
		end
		for _, x in { 3, 6.2 } do
			bar(m, v(x, 0.5, -5.8), v(x, 6.4, -5.8), 0.22, STEEL, M.Metal)
			bar(m, v(x, 0.5, -7.6), v(x, 6.4, -7.6), 0.22, STEEL, M.Metal)
		end
		part(m, v(3.8, 0.25, 2.2), v(4.6, 5.2, -6.7), PLANK, M.WoodPlanks)
		bar(m, v(3, 0.6, -5.8), v(6.2, 5.2, -5.8), 0.18, STEEL, M.Metal)
	end
	if l >= 3 then -- tower crane
		local x, z = -6.2, 7
		for _, dx in { -0.7, 0.7 } do
			for _, dz in { -0.7, 0.7 } do
				bar(m, v(x + dx, 0, z + dz), v(x + dx, 19, z + dz), 0.25, AMBER, M.Metal)
			end
		end
		for i = 0, 8 do
			local s = i % 2 == 0 and 1 or -1
			bar(
				m,
				v(x - 0.7 * s, i * 2.1, z - 0.7),
				v(x + 0.7 * s, i * 2.1 + 2.1, z - 0.7),
				0.16,
				AMBER,
				M.Metal
			)
			bar(
				m,
				v(x - 0.7 * s, i * 2.1, z + 0.7),
				v(x + 0.7 * s, i * 2.1 + 2.1, z + 0.7),
				0.16,
				AMBER,
				M.Metal
			)
		end
		local jib = rotor(m, v(x, 19.6, z), "Y", 0.18)
		part(jib, v(1.8, 1.8, 1.8), v(x, 19.9, z), AMBER, M.Metal)
		part(jib, v(16, 0.4, 0.8), v(x + 5, 20.9, z), AMBER, M.Metal)
		part(jib, v(2.2, 1.8, 1.6), v(x - 4, 20, z), CONCRETE, M.Concrete)
		part(jib, v(0.12, 9, 0.12), v(x + 11, 16.3, z), BLACK, M.Metal, { solid = false })
		part(jib, v(0.8, 0.8, 0.5), v(x + 11, 11.6, z), RED, M.Metal, { solid = false })
		part(jib, v(2.6, 0.5, 2.6), v(x + 11, 10.4, z), PLANK, M.WoodPlanks, { solid = false })
	end
end

build.greenhouse = function(m, l)
	slab(m, 14, 15, rgb(112, 100, 84))
	local long = l == 1 and 10 or 13
	local z0 = -long / 2
	-- ribs and glass
	for i = 0, l == 1 and 3 or 4 do
		local z = z0 + i * long / (l == 1 and 3 or 4)
		for _, s in { -1, 1 } do
			bar(m, v(5.4 * s, 0.5, z), v(5.4 * s, 5, z), 0.3, STEEL, M.Metal, true)
			bar(m, v(5.4 * s, 5, z), v(0, 8, z), 0.3, STEEL, M.Metal)
		end
	end
	for _, s in { -1, 1 } do
		part(m, v(0.15, 4.3, long), v(5.4 * s, 2.8, 0), GLASS, M.Glass, { alpha = 0.62 })
		part(
			m,
			v(6.2, 0.15, long),
			v(2.7 * s, 6.5, 0),
			GLASS,
			M.Glass,
			{ alpha = 0.62, rot = v(0, 0, -29 * s) }
		)
		part(m, v(4.2, 5, 0.15), v(3.4 * s, 2.9, z0), GLASS, M.Glass, { alpha = 0.62 })
	end
	part(m, v(10.8, 5, 0.15), v(0, 2.9, -z0), GLASS, M.Glass, { alpha = 0.62 })
	-- beds with rows of plants
	for _, s in { -1, 1 } do
		part(m, v(2.8, 1.1, long - 1.6), v(3.4 * s, 1, 0.3), WOOD, M.WoodPlanks)
		part(m, v(2.4, 0.2, long - 2), v(3.4 * s, 1.55, 0.3), SOIL, M.Ground, { solid = false })
		for i = 0, l == 1 and 4 or 6 do
			local z = z0 + 1.6 + i * (long - 2.4) / (l == 1 and 4 or 6)
			local h = 0.9 + (i * 7 + l * 3) % 5 * 0.22
			part(
				m,
				v(1.5, h, 1.1),
				v(3.4 * s, 1.6 + h / 2, z),
				LEAF,
				M.Grass,
				{ rot = v(0, i * 40, 0), solid = false }
			)
			part(
				m,
				v(0.42, 0.42, 0.42),
				v(3.4 * s - 0.5 * s, 1.7 + h * 0.6, z - 0.4),
				i % 2 == 0 and RED or AMBER,
				M.SmoothPlastic,
				{
					shape = Enum.PartType.Ball,
					solid = false,
				}
			)
		end
	end
	lamp(m, v(0, 6.6, 0), rgb(255, 236, 190))
	pole(m, 1, 2.6, v(-6, 0.5, z0 - 0.4), rgb(60, 92, 130), M.Metal)
	if l >= 2 then
		pole(m, 1.7, 4.4, v(6, 3, 6), PLANK, M.WoodPlanks)
		for _, dx in { -1, 1 } do
			part(m, v(0.35, 3, 0.35), v(6 + dx, 1.5, 6), WOOD, M.Wood)
		end
		bar(m, v(5.6, 3.4, 5.2), v(4.4, 1.8, 3), 0.2, COPPER, M.Metal)
	end
	if l >= 3 then
		for _, s in { -1, 1 } do
			part(
				m,
				v(0.4, 0.25, long - 2),
				v(3.4 * s, 4.9, 0),
				rgb(214, 110, 255),
				M.Neon,
				{ solid = false, light = { 16, 1.4 } }
			)
		end
		for i = 0, 2 do
			part(
				m,
				v(2, 0.2, 1.8),
				v(1.6, 8.1, -4 + i * 4),
				GLASS,
				M.Glass,
				{ alpha = 0.4, rot = v(0, 0, 12), solid = false }
			)
		end
		local vent = rotor(m, v(0, 8.7, 0), "Y", 3)
		for i = 0, 3 do
			part(
				vent,
				v(1.8, 0.7, 0.12),
				v(0, 8.7, 0),
				STEEL,
				M.Metal,
				{ rot = v(0, i * 45, 0), solid = false }
			)
		end
	end
end

build.recycler = function(m, l)
	slab(m, 15, 14)
	-- shredder: hopper, turning drums, belt and bales
	part(m, v(5, 3.4, 5), v(-3.6, 2.2, 2), rgb(182, 128, 34), M.Metal)
	for _, s in { -1, 1 } do
		part(
			m,
			v(0.3, 3, 5.6),
			v(-3.6 + 3 * s, 5.2, 2),
			rgb(182, 128, 34),
			M.CorrodedMetal,
			{ rot = v(0, 0, -22 * s) }
		)
		part(
			m,
			v(6, 3, 0.3),
			v(-3.6, 5.2, 2 + 3 * s),
			rgb(182, 128, 34),
			M.CorrodedMetal,
			{ rot = v(22 * s, 0, 0) }
		)
	end
	for _, s in { -1, 1 } do
		local drum = rotor(m, v(-3.6 + 1.1 * s, 4.1, 2), "Z", 3 * s)
		log(drum, 0.8, 4.4, v(-3.6 + 1.1 * s, 4.1, 2), "Z", DARK, M.Metal, { solid = false })
		for i = 0, 3 do
			part(
				drum,
				v(2.1, 0.4, 0.5),
				v(-3.6 + 1.1 * s, 4.1, 0.6 + i),
				STEEL,
				M.Metal,
				{ rot = v(0, 0, i * 45), solid = false }
			)
		end
	end
	part(m, v(8.2, 0.4, 2), v(3.2, 2.6, 2), BLACK, M.Fabric, { rot = v(0, 0, 12) })
	for _, z in { 0.9, 3.1 } do
		part(m, v(8.2, 0.5, 0.2), v(3.2, 2.7, z), STEEL, M.Metal, { rot = v(0, 0, 12), solid = false })
	end
	bar(m, v(6, 0.5, 2), v(6, 3, 2), 0.4, STEEL, M.Metal)
	local bale = { RUST, STEEL, rgb(120, 116, 96), rgb(90, 104, 96) }
	for i = 0, l * 2 do
		part(
			m,
			v(2, 1.7, 1.8),
			v(5.4 - (i % 3) * 2.2, 1.35 + math.floor(i / 3) * 1.7, -4.6),
			bale[i % 4 + 1],
			M.CorrodedMetal,
			{
				rot = v(0, (i * 23) % 11 - 5, 0),
			}
		)
	end
	-- car wreck waiting for the drums
	part(m, v(2.6, 1, 4.6), v(-5.4, 1.2, -4.2), RUST, M.CorrodedMetal, { rot = v(0, 78, 4) })
	part(m, v(2.2, 0.9, 2.2), v(-5.6, 2.1, -4.2), RUST, M.CorrodedMetal, { rot = v(0, 78, 4) })
	lamp(m, v(-1, 5.4, -1))
	if l >= 2 then -- claw crane
		pole(m, 0.5, 9, v(1.6, 0.5, 5.6), AMBER, M.Metal)
		local arm = rotor(m, v(1.6, 9.6, 5.6), "Y", 0.35)
		part(arm, v(8, 0.6, 0.8), v(-1.8, 9.8, 5.6), AMBER, M.Metal)
		part(arm, v(0.14, 2.6, 0.14), v(-5.2, 8.3, 5.6), BLACK, M.Metal, { solid = false })
		for i = 0, 3 do
			local a = math.rad(45 + i * 90)
			part(
				arm,
				v(0.25, 1.4, 0.35),
				v(-5.2 + math.cos(a) * 0.6, 6.7, 5.6 + math.sin(a) * 0.6),
				STEEL,
				M.Metal,
				{
					rot = v(math.deg(math.sin(a)) * 0.5, 0, -math.deg(math.cos(a)) * 0.5),
					solid = false,
				}
			)
		end
	end
	if l >= 3 then -- furnace
		part(m, v(3.4, 5, 3.4), v(6, 3, 5), rgb(116, 62, 48), M.Brick)
		part(
			m,
			v(1.8, 1.4, 0.2),
			v(6, 2.2, 3.25),
			HOT,
			M.Neon,
			{ name = "Fire", solid = false, light = { 16, 2 } }
		)
		pole(m, 0.8, 7, v(6, 5.5, 5), rgb(116, 62, 48), M.Brick)
		pole(m, 0.95, 0.4, v(6, 12.4, 5), BLACK, M.Metal, { name = "Smoke" })
	end
end

build.foundry = function(m, l)
	slab(m, 15, 13)
	local brick = rgb(122, 72, 56)
	-- brick kiln with glowing mouth
	part(m, v(6, 5, 5), v(-3.8, 3, 2.6), brick, M.Brick)
	part(m, v(6.4, 0.5, 5.4), v(-3.8, 5.7, 2.6), DARK, M.Metal)
	part(
		m,
		v(2.6, 2.2, 0.3),
		v(-3.8, 2.4, 0),
		HOT,
		M.Neon,
		{ name = "Fire", solid = false, light = { 20, 2 } }
	)
	for _, x in { -5.4, -2.2 } do
		part(m, v(0.5, 2.8, 0.5), v(x, 2.4, 0), DARK, M.Metal, { solid = false })
	end
	part(m, v(3.7, 0.5, 0.5), v(-3.8, 4, 0), DARK, M.Metal, { solid = false })
	pole(m, 1, 6 + l * 1.5, v(-5, 5.5, 3.6), brick, M.Brick)
	pole(m, 1.15, 0.4, v(-5, 11.5 + l * 1.5, 3.6), BLACK, M.Metal, { name = "Smoke" })
	-- cartridge press and work table
	part(m, v(6, 0.4, 2.4), v(3.8, 3, 1.6), PLANK, M.WoodPlanks)
	for _, x in { 1.2, 6.4 } do
		part(m, v(0.4, 2.4, 2), v(x, 1.7, 1.6), WOOD, M.Wood)
	end
	part(m, v(1, 2.6, 1), v(2.4, 4.4, 1.8), DARK, M.Metal)
	part(m, v(0.5, 0.5, 2.2), v(2.4, 5.4, 0.8), RED, M.Metal, { solid = false })
	for i = 0, 5 + l * 2 do
		pole(
			m,
			0.14,
			0.7,
			v(3.6 + (i % 6) * 0.45, 3.2, 1 + math.floor(i / 6) * 0.5),
			rgb(206, 164, 72),
			M.Metal,
			{ solid = false }
		)
	end
	-- crates ready to carry
	for i = 0, l * 2 - 1 do
		crate(m, v(5.8 - (i % 3) * 2.3, 0.5 + math.floor(i / 3) * 1.8, -4), 1.8, nil, (i * 19) % 13 - 6)
	end
	lamp(m, v(3.6, 6.8, 1.6))
	bar(m, v(3.6, 7, 3.2), v(3.6, 7, 1.4), 0.2, DARK, M.Metal)
	bar(m, v(3.6, 0.5, 3.2), v(3.6, 7, 3.2), 0.25, DARK, M.Metal)
	if l >= 2 then -- roof and shell rack
		for _, x in { -0.2, 7 } do
			for _, z in { -1, 5.6 } do
				part(m, v(0.4, 8, 0.4), v(x, 4.4, z), STEEL, M.Metal)
			end
		end
		part(m, v(8.2, 0.25, 8), v(3.4, 8.5, 2.3), STEEL, M.CorrodedMetal, { rot = v(-5, 0, 0) })
		for i = 0, 4 do
			pole(m, 0.35, 1.9, v(1.6 + i * 1.1, 0.5, 5), rgb(206, 164, 72), M.Metal)
			part(
				m,
				v(0.6, 0.6, 0.6),
				v(1.6 + i * 1.1, 2.6, 5),
				DARK,
				M.Metal,
				{ shape = Enum.PartType.Ball, solid = false }
			)
		end
	end
	if l >= 3 then -- flywheel
		local wheel = rotor(m, v(-7, 3.4, -2.6), "X", 2.4)
		log(wheel, 2.6, 0.5, v(-7, 3.4, -2.6), "X", DARK, M.Metal)
		for i = 0, 3 do
			part(
				wheel,
				v(0.62, 4.6, 0.4),
				v(-7, 3.4, -2.6),
				RED,
				M.Metal,
				{ rot = v(i * 45, 0, 0), solid = false }
			)
		end
		part(m, v(1.4, 3, 0.8), v(-6, 1.9, -2.6), STEEL, M.Metal)
		bar(m, v(-6.4, 5.9, -2.6), v(-6.4, 5.4, 0.6), 0.25, BLACK, M.Fabric)
	end
end

-- a shepherd dog; the parts named Head, Tail and Leg1..4 are moved by FortBuildController
local function dog(m: Instance, at: Vector3, yaw: number, coat: Color3)
	local d = Instance.new("Model")
	d.Name = "Dog"
	d.Parent = m
	local cf = CFrame.new(at) * CFrame.Angles(0, math.rad(yaw), 0)
	d:SetAttribute("At", cf)
	local dark = coat:Lerp(BLACK, 0.55)
	local function put(
		name: string,
		size: Vector3,
		p: Vector3,
		color: Color3,
		rot: Vector3?,
		shape: Enum.PartType?
	)
		local r = part(d, size, Vector3.zero, color, M.Fabric, { name = name, solid = false, shape = shape })
		local a = rot or Vector3.zero
		r.CFrame = cf * CFrame.new(p) * CFrame.Angles(math.rad(a.X), math.rad(a.Y), math.rad(a.Z))
	end
	put("Body", v(0.95, 1, 2.2), v(0, 1.75, 0.1), coat)
	put("Body", v(1.05, 1.15, 1), v(0, 1.8, -0.75), coat)
	put("Body", v(0.98, 0.35, 2), v(0, 2.2, 0.2), dark)
	put("Body", v(1.08, 0.2, 0.5), v(0, 2.2, -1), RED) -- collar
	put("Head", v(0.6, 0.8, 0.7), v(0, 2.45, -1.2), coat, v(-30, 0, 0))
	put("Head", v(0.82, 0.8, 0.85), v(0, 2.95, -1.5), coat)
	put("Head", v(0.44, 0.42, 0.7), v(0, 2.78, -2.15), dark)
	put("Head", v(0.2, 0.18, 0.14), v(0, 2.92, -2.5), BLACK)
	for _, s in { -1, 1 } do
		put("Head", v(0.22, 0.55, 0.2), v(0.26 * s, 3.5, -1.35), dark, v(-8, 0, -8 * s))
		put("Head", v(0.12, 0.12, 0.08), v(0.22 * s, 3.08, -1.93), BLACK)
	end
	for i, p in { v(-0.32, 0, -0.9), v(0.32, 0, -0.9), v(-0.32, 0, 0.95), v(0.32, 0, 0.95) } do
		put("Leg" .. i, v(0.32, 1.4, 0.36), p + v(0, 0.75, 0), i > 2 and coat or dark)
		put("Leg" .. i, v(0.34, 0.2, 0.5), p + v(0, 0.1, -0.08), dark)
	end
	put("Tail", v(0.26, 0.26, 1.2), v(0, 2, 1.65), dark, v(28, 0, 0))
end

build.kennel = function(m, l)
	slab(m, 15, 13, rgb(120, 108, 88))
	-- yard fence
	for _, s in { -1, 1 } do
		for i = 0, 3 do
			part(m, v(0.35, 3.2, 0.35), v(7 * s, 2.1, -5.5 + i * 3.8), WOOD, M.Wood)
		end
		for y = 0, 1 do
			part(m, v(0.2, 0.5, 11.8), v(7 * s, 1.5 + y * 1.3, 0.2), PLANK, M.WoodPlanks)
		end
	end
	for y = 0, 1 do
		part(m, v(14, 0.5, 0.2), v(0, 1.5 + y * 1.3, 6), PLANK, M.WoodPlanks)
		for _, s in { -1, 1 } do
			part(m, v(4.4, 0.5, 0.2), v(4.9 * s, 1.5 + y * 1.3, -5.6), PLANK, M.WoodPlanks)
		end
	end
	local coats = { rgb(150, 108, 66), rgb(74, 66, 60), rgb(186, 164, 126) }
	for i = 1, l do
		local x = if l == 1 then 0 elseif l == 2 then -3.2 + (i - 1) * 6.4 else -4.4 + (i - 1) * 4.4
		-- a kennel per dog
		part(m, v(3.4, 2.6, 3), v(x, 1.8, 3.8), i % 2 == 0 and OLIVE or rgb(134, 62, 44), M.WoodPlanks)
		part(m, v(1.5, 1.8, 0.2), v(x, 1.45, 2.26), BLACK, M.SmoothPlastic, { solid = false })
		for _, s in { -1, 1 } do
			part(m, v(2.35, 0.25, 3.7), v(x + 0.95 * s, 3.65, 3.7), DARK, M.Slate, { rot = v(0, 0, -32 * s) })
		end
		part(m, v(1.1, 0.35, 0.1), v(x, 2.75, 2.25), AMBER, M.Metal, { solid = false })
		pole(m, 0.5, 0.35, v(x + 1.4, 0.5, 0.6), i % 2 == 0 and RED or STEEL, M.Metal, { solid = false })
		dog(m, v(x - 0.2, 0.5, -0.6 - (i % 2) * 1.6), (i * 47) % 60 - 30, coats[i])
	end
	if l >= 2 then -- training wall
		part(m, v(3.4, 2.4, 0.5), v(4.6, 1.7, -3.6), PLANK, M.WoodPlanks, { rot = v(0, 70, 0) })
	end
	if l >= 3 then -- alarm bell
		for _, s in { -1, 1 } do
			part(m, v(0.4, 8, 0.4), v(1.5 * s, 4.5, 5.4), WOOD, M.Wood)
		end
		part(m, v(4, 0.4, 0.6), v(0, 8.5, 5.4), WOOD, M.Wood)
		pole(m, 0.9, 1.3, v(0, 6.8, 5.4), rgb(196, 152, 62), M.Metal)
		pole(m, 1.1, 0.25, v(0, 6.6, 5.4), rgb(196, 152, 62), M.Metal)
	end
end

-- plinths for the stone figures of beaten bosses (the server puts them on parts named Plinth)
build.hall = function(m, l)
	local stone = rgb(168, 164, 152)
	slab(m, 16, 14, stone)
	part(m, v(15, 0.4, 13), v(0, 0.7, 0), rgb(146, 142, 132), M.Marble, { solid = true })
	local spots = { v(0, 0, 1.5), v(-5, 0, 0), v(5, 0, 0), v(-3, 0, 4.6), v(3, 0, 4.6) }
	for i = 1, l == 1 and 1 or l == 2 and 3 or 5 do
		local p = spots[i]
		part(m, v(2.8, 1.6, 2.8), p + v(0, 1.7, 0), stone, M.Marble)
		part(m, v(3.2, 0.3, 3.2), p + v(0, 2.6, 0), stone, M.Marble, { name = "Plinth" })
		part(m, v(1.8, 0.6, 0.1), p + v(0, 1.7, -1.45), rgb(196, 152, 62), M.Metal, { solid = false })
		part(
			m,
			v(0.5, 0.3, 0.5),
			p + v(0, 1.05, -2.2),
			rgb(255, 214, 150),
			M.Neon,
			{ solid = false, light = { 8, 0.6 } }
		)
	end
	for _, s in { -1, 1 } do
		pole(m, 0.7, 6 + l, v(7 * s, 0.5, -5.6), stone, M.Marble)
		part(m, v(1.9, 0.5, 1.9), v(7 * s, 6.7 + l, -5.6), stone, M.Marble)
		part(
			m,
			v(0.12, 4, 2.2),
			v(7 * s, 4.4 + l * 0.6, -6.5),
			s < 0 and OLIVE or RED,
			M.Fabric,
			{ rot = v(0, 90, 0), solid = false }
		)
	end
	if l >= 2 then
		for _, s in { -1, 1 } do
			pole(m, 0.7, 6 + l, v(7 * s, 0.5, 6), stone, M.Marble)
			part(m, v(1.9, 0.5, 1.9), v(7 * s, 6.7 + l, 6), stone, M.Marble)
		end
	end
	if l >= 3 then -- frieze and eternal flame
		for _, z in { -5.6, 6 } do
			part(m, v(16.4, 1.1, 1.8), v(0, 10.5, z), stone, M.Marble)
			for _, s in { -1, 1 } do
				part(
					m,
					v(1.8, 2, 8.2),
					v(4.1 * s, 12, z),
					stone,
					M.Marble,
					{ wedge = true, rot = v(0, -90 * s, 0) }
				)
			end
		end
		pole(m, 0.9, 1.4, v(0, 0.9, -4.4), DARK, M.Metal)
		part(
			m,
			v(1, 0.6, 1),
			v(0, 2.5, -4.4),
			HOT,
			M.Neon,
			{ name = "Fire", solid = false, light = { 20, 2 } }
		)
	end
end

------------------------------------------------------------------ in front of the gate

build.spikes = function(m, l)
	-- cross beams with sharpened stakes leaning at the enemy
	for i = 0, 2 do
		local x = -5.4 + i * 5.4
		bar(m, v(x - 1.6, 0, -1.6), v(x + 1.6, 4, 1.6), 0.6, WOOD, M.Wood, true)
		bar(m, v(x + 1.6, 0, -1.6), v(x - 1.6, 4, 1.6), 0.6, WOOD, M.Wood, true)
	end
	log(m, 0.4, 16, v(0, 2, 0), "X", WOOD, M.Wood)
	local n = 7 + l * 2
	for i = 0, n - 1 do
		local x = -7.2 + i * 14.4 / (n - 1)
		local tip = v(x, 3.4 + (i % 3) * 0.4, -4.6)
		bar(m, v(x, 0.2, -0.8), tip, 0.42, PLANK, M.Wood)
		part(
			m,
			v(0.34, 0.34, 1.1),
			tip + v(0, 0.35, -0.42),
			l == 1 and WOOD or STEEL,
			l == 1 and M.Wood or M.Metal,
			{
				rot = v(41, 0, 0),
				solid = false,
				wedge = true,
			}
		)
	end
	sandbags(m, v(-7.6, 0, 3), v(7.6, 0, 3), l == 1 and 1 or 2)
	if l >= 2 then -- armour plates and wire coils
		for i = 0, 3 do
			part(
				m,
				v(3.4, 3, 0.25),
				v(-5.7 + i * 3.8, 1.9, 1.1),
				i % 2 == 0 and RUST or STEEL,
				M.CorrodedMetal,
				{
					rot = v(-12, 0, (i * 7) % 5 - 2),
				}
			)
		end
		for i = 0, 9 do
			log(
				m,
				0.9,
				0.12,
				v(-7 + i * 1.55, 0.9, -5.4),
				"X",
				STEEL,
				M.Metal,
				{ solid = false, alpha = 0.35 }
			)
		end
	end
	if l >= 3 then -- turning blade drum
		for _, s in { -1, 1 } do
			part(m, v(0.5, 3, 1), v(8 * s, 1.6, -3), DARK, M.Metal)
		end
		local drum = rotor(m, v(0, 2.4, -3), "X", 11)
		log(drum, 0.5, 15.4, v(0, 2.4, -3), "X", DARK, M.Metal)
		for i = 0, 11 do
			part(
				drum,
				v(0.2, 3.4, 0.6),
				v(-7 + i * 1.27, 2.4, -3),
				STEEL,
				M.Metal,
				{ rot = v(i * 37, 0, 0), solid = false }
			)
		end
	end
end

-- a soldier at a post; Aim = turned towards the target by FortBuildController
local function gunner(m: Instance, at: Vector3, uniform: Color3)
	local g = Instance.new("Model")
	g.Name = "Gunner"
	g:SetAttribute("At", at)
	g.Parent = m
	local skin = rgb(176, 136, 108)
	local function put(
		size: Vector3,
		p: Vector3,
		color: Color3,
		mat: Enum.Material?,
		rot: Vector3?,
		name: string?,
		shape: Enum.PartType?
	)
		part(
			g,
			size,
			at + p,
			color,
			mat or M.Fabric,
			{ rot = rot, solid = false, name = name, shape = shape }
		)
	end
	for _, s in { -1, 1 } do
		put(v(0.75, 2, 0.8), v(0.42 * s, 1, 0.1), uniform:Lerp(BLACK, 0.25))
		put(v(0.8, 0.45, 1.1), v(0.42 * s, 0.2, 0), BLACK, M.SmoothPlastic)
	end
	put(v(1.8, 1.9, 0.95), v(0, 2.95, 0.1), uniform)
	put(v(1.95, 1.4, 1.15), v(0, 3.1, 0.1), DARK)
	put(v(1.05, 1.05, 1.05), v(0, 4.55, 0), skin, M.SmoothPlastic, nil, nil, Enum.PartType.Ball)
	put(v(1.3, 0.65, 1.4), v(0, 4.95, 0.05), OLIVE, M.SmoothPlastic)
	put(v(0.95, 0.3, 0.3), v(0, 4.62, -0.45), BLACK, M.Glass)
	put(v(0.55, 0.55, 1.6), v(0.8, 3.35, -0.75), uniform, nil, v(6, 14, 0))
	put(v(0.55, 0.55, 1.9), v(-0.7, 3.25, -0.9), uniform, nil, v(6, -28, 0))
	put(v(0.3, 0.45, 2.2), v(0.35, 3.6, -1.5), BLACK, M.Metal)
	put(v(0.16, 0.16, 1.6), v(0.35, 3.68, -3.2), DARK, M.Metal, nil, "Muzzle")
	put(v(0.2, 0.8, 0.4), v(0.35, 3.15, -1.5), DARK, M.Metal)
	put(v(0.18, 0.25, 0.7), v(0.35, 3.95, -1.3), DARK, M.Metal)
end

build.tower = function(m, l)
	local h, legs, mat = 11, if l == 3 then STEEL else WOOD, if l == 3 then M.Metal else M.Wood
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			bar(m, v(4.2 * x, 0, 4.2 * z), v(3.2 * x, h, 3.2 * z), 0.75, legs, mat, true)
			part(m, v(1.5, 0.6, 1.5), v(4.2 * x, 0.3, 4.2 * z), CONCRETE, M.Concrete)
		end
	end
	for _, s in { -1, 1 } do
		bar(m, v(-4, 1.2, 4 * s), v(3.4, 8.8, 3.4 * s), 0.3, legs, mat)
		bar(m, v(4, 1.2, 4 * s), v(-3.4, 8.8, 3.4 * s), 0.3, legs, mat)
		bar(m, v(4 * s, 1.2, -4), v(3.4 * s, 8.8, 3.4), 0.3, legs, mat)
	end
	-- platform, parapet, ladder
	part(m, v(8.6, 0.5, 8.6), v(0, h + 0.25, 0), PLANK, if l == 3 then M.DiamondPlate else M.WoodPlanks)
	for _, s in { -1, 1 } do
		part(
			m,
			v(8.6, 2.2, 0.35),
			v(0, h + 1.6, 4.1 * s),
			l == 1 and PLANK or OLIVE,
			l == 1 and M.WoodPlanks or M.Metal
		)
		part(
			m,
			v(0.35, 2.2, 8.6),
			v(4.1 * s, h + 1.6, 0),
			l == 1 and PLANK or OLIVE,
			l == 1 and M.WoodPlanks or M.Metal
		)
	end
	for _, s in { -1, 1 } do
		bar(m, v(0.8 * s, 0, 5.3), v(0.8 * s, h + 1.5, 4.5), 0.2, WOOD, M.Wood)
	end
	for i = 1, 9 do
		part(m, v(1.6, 0.18, 0.25), v(0, i * 1.25, 5.3 - i * 0.075), WOOD, M.Wood, { solid = false })
	end
	-- roof
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			bar(m, v(3.9 * x, h + 0.5, 3.9 * z), v(3.9 * x, h + 7.2, 3.9 * z), 0.35, legs, mat)
		end
		part(
			m,
			v(5.4, 0.25, 9.8),
			v(2.45 * x, h + 8.1, 0),
			l == 1 and RUST or DARK,
			M.CorrodedMetal,
			{ rot = v(0, 0, -20 * x) }
		)
	end
	sandbags(m, v(-3.8, h + 2.6, -4.1), v(3.8, h + 2.6, -4.1), 1)
	gunner(m, v(l == 1 and 0 or -1.9, h + 0.5, -1.6), OLIVE)
	if l >= 2 then
		gunner(m, v(1.9, h + 0.5, -1.6), rgb(92, 84, 58))
		part(m, v(1.8, 1.2, 1.2), v(2.6, h + 1.1, 2.6), OLIVE, M.Metal)
		sandbags(m, v(-6.4, 0, -5.6), v(6.4, 0, -5.6), 2)
	end
	if l >= 3 then -- searchlight, antenna, red beacon
		local sweep = rotor(m, v(0, h + 9.9, -2.6), "Y", 0.6)
		local head = part(sweep, v(1.5, 1.5, 1.7), v(0, h + 9.9, -2.6), DARK, M.Metal, { solid = false })
		part(sweep, v(1.2, 1.2, 0.15), v(0, h + 9.9, -3.5), rgb(255, 246, 214), M.Neon, { solid = false })
		local spot = Instance.new("SpotLight")
		spot.Range, spot.Angle, spot.Brightness, spot.Shadows, spot.Face =
			60, 40, 3, false, Enum.NormalId.Front
		spot.Parent = head
		bar(m, v(0, h + 8.6, 0), v(0, h + 15.5, 0), 0.18, STEEL, M.Metal)
		part(m, v(0.5, 0.5, 0.5), v(0, h + 15.6, 0), RED, M.Neon, { solid = false, light = { 14, 1.5 } })
	end
end

build.flame = function(m, l)
	-- tanks behind sandbags feed a row of nozzles
	for i = 0, l do
		local x = -4.2 + i * 2.8
		pole(m, 1.1, 4, v(x, 0.4, 4.4), i % 2 == 0 and RED or rgb(186, 120, 40), M.Metal)
		part(
			m,
			v(1.7, 0.9, 1.7),
			v(x, 4.5, 4.4),
			DARK,
			M.Metal,
			{ shape = Enum.PartType.Ball, solid = false }
		)
		bar(m, v(x, 4.8, 4.4), v(x, 2, 0.6), 0.25, COPPER, M.Metal)
	end
	part(m, v(13, 0.4, 3.4), v(0, 0.2, 4.4), CONCRETE, M.Concrete)
	log(m, 0.4, 14, v(0, 2, 0.6), "X", COPPER, M.Metal)
	for _, x in { -6, -2, 2, 6 } do
		part(m, v(0.4, 2, 0.4), v(x, 1, 0.6), DARK, M.Metal)
	end
	local n = 2 + l
	for i = 0, n - 1 do
		local x = -5.6 + i * 11.2 / (n - 1)
		log(m, 0.32, 3, v(x, 2.1, -1.1), "Z", DARK, M.Metal)
		log(m, 0.55, 0.9, v(x, 2.1, -2.9), "Z", RUST, M.CorrodedMetal, { name = "Nozzle", solid = false })
		part(m, v(0.28, 0.28, 0.28), v(x, 2.9, -2.8), HOT, M.Neon, { solid = false, light = { 7, 1 } })
	end
	sandbags(m, v(-7.6, 0, -0.6), v(7.6, 0, -0.6), 2)
	-- warning board
	part(m, v(2.8, 1.8, 0.2), v(6.4, 3.8, 2.6), AMBER, M.Metal, { solid = false })
	part(m, v(0.35, 1, 0.24), v(6.4, 4, 2.58), BLACK, M.SmoothPlastic, { solid = false })
	part(m, v(0.35, 0.3, 0.24), v(6.4, 3.2, 2.58), BLACK, M.SmoothPlastic, { solid = false })
	bar(m, v(6.4, 0, 2.7), v(6.4, 3, 2.7), 0.25, DARK, M.Metal)
	if l >= 2 then
		for _, s in { -1, 1 } do
			part(m, v(0.4, 3.4, 5.6), v(7.6 * s, 1.7, 3), RUST, M.CorrodedMetal)
		end
	end
	if l >= 3 then -- dragon head: the crew's own idea
		part(m, v(2.6, 2.2, 2.6), v(0, 5.4, 0.2), RUST, M.CorrodedMetal)
		part(m, v(2.2, 0.9, 2.8), v(0, 5.6, -2.2), RUST, M.CorrodedMetal, { rot = v(8, 0, 0), solid = false })
		part(m, v(2, 0.6, 2.4), v(0, 4.4, -2), RUST, M.CorrodedMetal, { rot = v(-14, 0, 0), solid = false })
		part(
			m,
			v(1.1, 0.7, 0.8),
			v(0, 5, -2.6),
			HOT,
			M.Neon,
			{ name = "Nozzle", solid = false, light = { 12, 1.6 } }
		)
		for _, s in { -1, 1 } do
			part(m, v(0.5, 0.45, 0.2), v(0.75 * s, 6.3, -1.15), HOT, M.Neon, { solid = false })
			bar(m, v(0.9 * s, 6.3, 0.8), v(2 * s, 8.3, 2.4), 0.45, DARK, M.Metal)
			for i = 0, 2 do
				part(
					m,
					v(0.22, 0.6, 0.22),
					v(0.85 * s, 4.95, -1.4 - i * 0.7),
					WHITE,
					M.Metal,
					{ solid = false }
				)
			end
		end
		bar(m, v(0, 2, 0.6), v(0, 4.6, 0.4), 0.9, COPPER, M.Metal)
	end
end

build.tesla = function(m, l)
	slab(m, 10, 10)
	local h = 7 + l * 2
	part(m, v(4.6, 1.4, 4.6), v(0, 1.2, 0), DARK, M.Metal)
	-- copper winding around an insulator column
	pole(m, 1.05, h - 2, v(0, 1.9, 0), rgb(196, 190, 176), M.Marble)
	for i = 0, 6 + l * 2 do
		pole(m, 1.45, 0.3, v(0, 2.3 + i * (h - 3) / (7 + l * 2), 0), COPPER, M.Metal, { solid = false })
	end
	-- ring of balls = torus, and the glowing head
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		part(m, v(1.5, 1.5, 1.5), v(math.cos(a) * 2.2, h + 0.6, math.sin(a) * 2.2), STEEL, M.Metal, {
			shape = Enum.PartType.Ball,
			solid = false,
		})
	end
	part(m, v(2, 2, 2), v(0, h + 1.9, 0), SPARK, M.Neon, {
		name = "Coil",
		shape = Enum.PartType.Ball,
		solid = false,
		light = { 26, 2.2 },
	})
	-- transformer boxes and cables
	for _, s in { -1, 1 } do
		part(m, v(1.8, 2.8, 2.4), v(4 * s, 1.9, 3), OLIVE, M.Metal)
		pole(m, 0.22, 0.9, v(4 * s, 3.3, 3), WHITE, M.Marble, { solid = false })
		bar(m, v(4 * s, 4.1, 3), v(1.2 * s, 2.6, 0.8), 0.18, BLACK, M.Fabric)
	end
	part(m, v(1.6, 1.4, 0.15), v(0, 1.3, -2.4), AMBER, M.Metal, { solid = false })
	if l >= 2 then
		for i = 0, 3 do -- small pylons at the corners
			local x, z = (i % 2 * 2 - 1) * 6.4, (math.floor(i / 2) * 2 - 1) * 6.4
			pole(m, 0.35, 5, v(x, 0, z), DARK, M.Metal)
			for k = 0, 2 do
				pole(m, 0.6, 0.25, v(x, 2.6 + k * 0.7, z), COPPER, M.Metal, { solid = false })
			end
			part(
				m,
				v(0.9, 0.9, 0.9),
				v(x, 5.4, z),
				SPARK,
				M.Neon,
				{ shape = Enum.PartType.Ball, solid = false, light = { 9, 1 } }
			)
		end
	end
	if l >= 3 then
		local ring = rotor(m, v(0, h + 1.9, 0), "Y", 2.2)
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			part(ring, v(0.3, 2.2, 0.8), v(math.cos(a) * 3.7, h + 1.9, math.sin(a) * 3.7), COPPER, M.Metal, {
				rot = v(0, -math.deg(a), 18),
				solid = false,
			})
		end
	end
end

build.mortar = function(m, l)
	-- round sandbag pit
	for r = 0, 1 do
		for i = 0, 15 do
			local a = (i + r * 0.5) / 16 * math.pi * 2
			if not (r == 1 and (i == 3 or i == 4)) then
				part(
					m,
					v(2.7, 0.8, 1.3),
					v(math.cos(a) * 6.4, 0.4 + r * 0.75, math.sin(a) * 6.4),
					SAND,
					M.Fabric,
					{
						rot = v(0, 90 - math.deg(a), 0),
					}
				)
			end
		end
	end
	part(m, v(9, 0.25, 9), v(0, 0.12, 0), SOIL, M.Ground, { solid = true })
	for i = 1, l do
		local x = (i - (l + 1) / 2) * 3.6
		pole(m, 1.2, 0.25, v(x, 0.2, 0.6), DARK, M.Metal, { solid = false })
		local a, b = v(x, 0.5, 0.8), v(x, 4.6, -1.3)
		local tube = log(m, 0.48, 4.6, (a + b) / 2, "X", OLIVE, M.Metal, { solid = false })
		tube.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
		part(m, v(0.5, 0.5, 0.5), b, BLACK, M.Metal, { name = "Muzzle", solid = false })
		bar(m, v(x - 1.1, 0.2, -1.6), v(x, 3.3, -0.7), 0.16, DARK, M.Metal)
		bar(m, v(x + 1.1, 0.2, -1.6), v(x, 3.3, -0.7), 0.16, DARK, M.Metal)
	end
	-- shells and range table
	crate(m, v(-3.2, 0.2, 3.6), 1.7, nil, 12)
	for i = 0, 2 + l do
		pole(m, 0.26, 1, v(0 + i * 0.75, 0.2, 3.8), OLIVE, M.Metal, { solid = false })
		part(
			m,
			v(0.5, 0.6, 0.5),
			v(0 + i * 0.75, 1.35, 3.8),
			AMBER,
			M.Metal,
			{ shape = Enum.PartType.Ball, solid = false }
		)
	end
	if l >= 2 then -- net roof over the crew's shells
		for _, x in { -4.6, 4.6 } do
			bar(m, v(x, 0.2, 4.8), v(x, 6, 4.8), 0.25, WOOD, M.Wood)
			bar(m, v(x, 0.2, 1.6), v(x, 6.6, 1.6), 0.25, WOOD, M.Wood)
		end
		part(
			m,
			v(10.4, 0.15, 4.4),
			v(0, 6.3, 3.2),
			rgb(84, 92, 56),
			M.Fabric,
			{ rot = v(-10, 0, 0), alpha = 0.15, solid = false }
		)
	end
	if l >= 3 then -- radar
		pole(m, 0.35, 7, v(5.6, 0, -4.6), STEEL, M.Metal)
		local dish = rotor(m, v(5.6, 7.6, -4.6), "Y", 1.6)
		part(dish, v(4.4, 1.8, 0.25), v(5.6, 7.6, -5), OLIVE, M.Metal, { rot = v(-12, 0, 0), solid = false })
		part(dish, v(0.3, 0.3, 1.4), v(5.6, 7.6, -5.8), DARK, M.Metal, { solid = false })
	end
end

------------------------------------------------------------------ shared pieces

function S.build(kind: string, level: number): Model
	local m = Instance.new("Model")
	m.Name = kind
	-- invisible foot: the pivot, always the first piece to stand
	m.PrimaryPart = part(
		m,
		v(1, 0.2, 1),
		v(0, 0.1, 0),
		CONCRETE,
		M.Concrete,
		{ name = "Foot", alpha = 1, solid = false }
	) :: any
	build[kind](m, level)
	for _, d in m:GetDescendants() do
		if d:IsA("Model") then
			local at = d:GetAttribute("At")
			d.WorldPivot = if typeof(at) == "CFrame"
				then at
				elseif typeof(at) == "Vector3" then CFrame.new(at)
				else CFrame.identity
		end
	end
	return m
end

function S.kinds(): { string }
	local out = {}
	for k in build do
		table.insert(out, k)
	end
	return out
end

-- every visible piece from the ground up: the order in which a site grows
function S.order(m: Model): { BasePart }
	local out: { BasePart } = {}
	local base = m:GetPivot().Position.Y
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d ~= m.PrimaryPart then
			table.insert(out, d)
		end
	end
	local function low(p: BasePart): number
		return p.Position.Y - base - p.Size.Y * 0.3 -- long uprights before what they carry
	end
	table.sort(out, function(a, b)
		return low(a) < low(b)
	end)
	return out
end

-- marked ground of a free plot: stakes, rope and a board
function S.empty(field: boolean): Model
	local m = Instance.new("Model")
	m.Name = "empty"
	m.PrimaryPart = part(
		m,
		v(1, 0.2, 1),
		v(0, 0.1, 0),
		CONCRETE,
		M.Concrete,
		{ name = "Foot", alpha = 1, solid = false }
	) :: any
	part(m, v(15.4, 0.12, 15.4), v(0, 0.06, 0), rgb(116, 98, 74), M.Ground, { solid = false })
	for i = 0, 3 do
		local x, z = (i % 2 * 2 - 1) * 7.6, (math.floor(i / 2) * 2 - 1) * 7.6
		part(m, v(0.35, 2.2, 0.35), v(x, 1.1, z), WOOD, M.Wood)
		part(m, v(0.42, 0.4, 0.42), v(x, 2.05, z), field and RED or AMBER, M.Fabric, { solid = false })
	end
	for _, s in { -1, 1 } do
		part(m, v(15.2, 0.1, 0.1), v(0, 1.7, 7.6 * s), WHITE, M.Fabric, { solid = false })
		part(m, v(0.1, 0.1, 15.2), v(7.6 * s, 1.7, 0), WHITE, M.Fabric, { solid = false })
	end
	-- a pallet of timber, bricks and a barrow say "build here"
	for i = 0, 3 do
		part(
			m,
			v(4.4, 0.35, 0.7),
			v(-3.6, 0.35 + i * 0.36, 2.4 + (i % 2) * 0.5),
			PLANK,
			M.WoodPlanks,
			{ rot = v(0, i * 4, 0), solid = i == 0 }
		)
	end
	for i = 0, 4 do
		part(
			m,
			v(1.1, 0.5, 0.6),
			v(2.6 + (i % 3) * 1.15, 0.35 + math.floor(i / 3) * 0.5, 2.8),
			rgb(140, 74, 56),
			M.Brick,
			{ solid = false }
		)
	end
	part(m, v(4, 2.4, 0.2), v(0, 3.2, -5), PLANK, M.WoodPlanks, { name = "Board" })
	for _, s in { -1, 1 } do
		part(m, v(0.3, 3.4, 0.3), v(1.5 * s, 1.7, -4.9), WOOD, M.Wood)
	end
	return m
end

-- poles and planks around a building site of this size
function S.scaffold(size: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "Scaffold"
	local w, h, d =
		math.min(size.X, 17) / 2 + 0.6, math.clamp(size.Y * 0.75, 5, 13), math.min(size.Z, 17) / 2 + 0.6
	for i = 0, 3 do
		local x, z = (i % 2 * 2 - 1) * w, (math.floor(i / 2) * 2 - 1) * d
		part(m, v(0.3, h, 0.3), v(x, h / 2, z), WOOD, M.Wood, { solid = false })
	end
	for _, s in { -1, 1 } do
		for k = 1, 2 do
			part(m, v(w * 2, 0.25, 0.25), v(0, h * k / 2, d * s), WOOD, M.Wood, { solid = false })
			part(m, v(0.25, 0.25, d * 2), v(w * s, h * k / 2, 0), WOOD, M.Wood, { solid = false })
		end
	end
	part(m, v(w * 2, 0.2, 1.6), v(0, h / 2 + 0.2, d), PLANK, M.WoodPlanks, { solid = false })
	return m
end

-- turns a finished model into its own wreck: what stood high lies broken around, burnt dark
function S.wreck(m: Model, seed: number): Model
	local rng, base = Random.new(seed), m:GetPivot()
	for _, p in S.order(m) do
		local rel = base:PointToObjectSpace(p.Position)
		for _, x in p:GetChildren() do
			x:Destroy() -- lights
		end
		if
			p.Material == M.Neon
			or p.Material == M.Glass
			or p.Name == "Smoke"
			or rng:NextNumber() < 0.42 and rel.Y > 1.4
		then
			p:Destroy()
			continue
		end
		p.Color = p.Color:Lerp(rgb(34, 30, 27), 0.35 + rng:NextNumber() * 0.4)
		p.Name = "Rubble"
		if rel.Y > 1.4 or p.Size.Y > 3 then
			local long = math.max(p.Size.X, p.Size.Y, p.Size.Z)
			local small = math.min(p.Size.X, p.Size.Y, p.Size.Z)
			local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0.5, 6)
			if long > 7 then
				-- a long beam breaks: keep a shorter half
				p.Size = Vector3.new(math.min(p.Size.X, 5), math.min(p.Size.Y, 5), math.min(p.Size.Z, 5))
				r *= 0.6
			end
			local flat = if p.Size.Y >= p.Size.X and p.Size.Y >= p.Size.Z then 90 else 0
			p.CFrame = base
				* CFrame.new(math.cos(a) * r, small / 2 + rng:NextNumber(0, 1.1), math.sin(a) * r)
				* CFrame.Angles(
					math.rad(rng:NextNumber(-22, 22)),
					rng:NextNumber(0, 6.2),
					math.rad(flat + rng:NextNumber(-22, 22))
				)
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("Model") then
			d:SetAttribute("Spin", nil)
		end
	end
	-- dog houses fall, dogs do not: they ran inside the Fort
	for _, name in { "Dog", "Gunner" } do
		for _, d in m:GetDescendants() do
			if d.Name == name and d:IsA("Model") then
				d:Destroy()
			end
		end
	end
	local smoke =
		part(m, v(1, 0.2, 1), v(0, 1, 0), BLACK, M.Slate, { name = "Smoke", alpha = 1, solid = false })
	smoke.CFrame = base * CFrame.new(0, 1.4, 0)
	m.Name = "Wreck"
	return m
end

return S
