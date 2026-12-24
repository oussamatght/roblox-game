--!strict
-- Building blocks for procedural models (E61 FortStructures, E63 ModelFactory/Surprises): anchored parts, upright and
-- lying cylinders, bars between two points, turning sub-models. Offsets are model space, the model stands at 0,0,0.
local Shapes = {}

local M = Enum.Material
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local OLIVE, DARK, CONCRETE, SAND = rgb(75, 83, 50), rgb(45, 48, 52), rgb(134, 132, 124), rgb(154, 138, 98)

export type Opt = {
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

Shapes.rgb, Shapes.v, Shapes.part, Shapes.pole, Shapes.log, Shapes.bar = rgb, v, part, pole, log, bar
Shapes.rotor, Shapes.slab, Shapes.crate, Shapes.sandbags, Shapes.lamp = rotor, slab, crate, sandbags, lamp

return Shapes
