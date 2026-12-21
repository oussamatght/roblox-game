--!strict
-- Visible upgrade tiers (Phase E4): procedural dressing placed in front of a facility, growing with its tier.
-- Built on the client (presentation only), anchored, ~8-40 parts per facility. `front` = CFrame at the building's
-- front-left corner on the ground; local +X along the front, local +Z away from the wall.
local FortDecor = {}

local MAT = Enum.Material
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local OLIVE, DARK, STEEL, SAND, CONCRETE, WOOD =
	rgb(75, 83, 32),
	rgb(45, 48, 52),
	rgb(96, 104, 110),
	rgb(150, 132, 92),
	rgb(140, 140, 134),
	rgb(110, 80, 52)

local function part(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	collide: boolean?
): Part
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Material = mat or MAT.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, collide == true, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CastShadow = size.Magnitude > 3
	p.Parent = parent
	return p
end

local function flagpole(m: Instance, cf: CFrame, color: Color3)
	part(m, Vector3.new(0.35, 12, 0.35), cf * CFrame.new(0, 6, 0), STEEL, MAT.Metal, true)
	part(m, Vector3.new(0.6, 0.3, 0.6), cf * CFrame.new(0, 12.1, 0), rgb(200, 170, 60), MAT.Metal)
	-- two-tone flag with a darker stripe
	part(m, Vector3.new(0.08, 2.2, 3.6), cf * CFrame.new(0, 10.6, 1.95), color, MAT.Fabric)
	part(
		m,
		Vector3.new(0.09, 0.5, 3.6),
		cf * CFrame.new(0, 10.6, 1.95),
		color:Lerp(rgb(0, 0, 0), 0.4),
		MAT.Fabric
	)
end

local function sandbags(m: Instance, cf: CFrame, length: number)
	local n = math.floor(length / 1.6)
	for row = 0, 2 do
		for i = 0, n - 1 - (row % 2) do
			local x = -length / 2 + 0.8 + i * 1.6 + (row % 2) * 0.8
			part(
				m,
				Vector3.new(1.55, 0.7, 0.95),
				cf * CFrame.new(x, 0.35 + row * 0.68, 0) * CFrame.Angles(0, math.rad((i * 37) % 7 - 3), 0),
				SAND,
				MAT.Fabric,
				true
			)
		end
	end
end

local function floodMast(m: Instance, cf: CFrame)
	part(m, Vector3.new(0.4, 9, 0.4), cf * CFrame.new(0, 4.5, 0), DARK, MAT.Metal, true)
	for _, x in { -0.8, 0.8 } do
		local lamp = part(
			m,
			Vector3.new(1.2, 0.8, 0.5),
			cf * CFrame.new(x, 9, -0.3) * CFrame.Angles(math.rad(-25), 0, 0),
			rgb(255, 240, 200),
			MAT.Neon
		)
		local l = Instance.new("SpotLight")
		l.Range, l.Angle, l.Brightness, l.Face, l.Shadows = 40, 70, 1.6, Enum.NormalId.Front, false
		l.Parent = lamp
		lamp:AddTag("NightLight")
	end
end

local function crates(m: Instance, cf: CFrame)
	for i, off in { Vector3.new(0, 1, 0), Vector3.new(2.1, 1, 0.2), Vector3.new(1, 3, 0.1) } do
		local c = part(
			m,
			Vector3.new(2, 2, 2),
			cf * CFrame.new(off) * CFrame.Angles(0, math.rad(i * 9), 0),
			i == 3 and OLIVE or WOOD,
			i == 3 and MAT.Metal or MAT.Wood,
			true
		)
		part(m, Vector3.new(2.05, 0.2, 2.05), c.CFrame * CFrame.new(0, 0.6, 0), DARK, MAT.Metal)
	end
end

local function camoNet(m: Instance, cf: CFrame)
	for _, x in { -4, 4 } do
		for _, z in { -3, 3 } do
			part(m, Vector3.new(0.3, 5, 0.3), cf * CFrame.new(x, 2.5, z), DARK, MAT.Metal, true)
		end
	end
	for i = 0, 4 do
		part(
			m,
			Vector3.new(9.2, 0.15, 1.5),
			cf * CFrame.new(0, 5.1 + (i % 2) * 0.12, -3 + i * 1.5),
			i % 2 == 0 and OLIVE or rgb(90, 96, 50),
			MAT.Fabric
		)
	end
end

local function jersey(m: Instance, cf: CFrame)
	part(m, Vector3.new(6, 2.6, 1.2), cf * CFrame.new(0, 1.3, 0), CONCRETE, MAT.Concrete, true)
	part(m, Vector3.new(6, 0.3, 1.25), cf * CFrame.new(0, 2.2, 0), rgb(235, 160, 30), MAT.SmoothPlastic)
end

local function roofMast(m: Instance, cf: CFrame, tier: number)
	local h = 4 + tier * 2
	part(m, Vector3.new(0.3, h, 0.3), cf * CFrame.new(0, h / 2, 0), STEEL, MAT.Metal)
	for i = 1, tier do
		part(
			m,
			Vector3.new(2 - i * 0.3, 0.12, 0.12),
			cf * CFrame.new(0, i * (h / (tier + 1)), 0),
			STEEL,
			MAT.Metal
		)
	end
	local tip =
		part(m, Vector3.new(0.4, 0.4, 0.4), cf * CFrame.new(0, h + 0.2, 0), rgb(220, 40, 40), MAT.Neon)
	tip.Shape = Enum.PartType.Ball
end

local function dish(m: Instance, cf: CFrame, size: number)
	part(m, Vector3.new(0.5, 2, 0.5), cf * CFrame.new(0, 1, 0), STEEL, MAT.Metal)
	local d = part(
		m,
		Vector3.new(0.5, size, size),
		cf * CFrame.new(0, 2.2 + size / 2, 0) * CFrame.Angles(0, 0, math.rad(35)),
		rgb(220, 220, 214),
		MAT.SmoothPlastic
	)
	d.Shape = Enum.PartType.Cylinder
end

-- tier plaque: dark board with a coloured edge; the caller writes stars/name with a SurfaceGui
function FortDecor.plaque(parent: Instance, cf: CFrame, color: Color3): Part
	local b = part(parent, Vector3.new(4.2, 1.6, 0.2), cf, rgb(30, 34, 26), MAT.Metal)
	part(parent, Vector3.new(4.4, 0.15, 0.22), cf * CFrame.new(0, -0.85, 0), color, MAT.Neon)
	return b
end

-- two ground posts holding a free-standing plaque (open-air anchors)
function FortDecor.posts(parent: Instance, cf: CFrame)
	local h = cf.Position.Y
	for _, x in { -1.8, 1.8 } do
		local base = cf * CFrame.new(x, 0, 0.18)
		part(
			parent,
			Vector3.new(0.25, h, 0.25),
			CFrame.new(base.Position.X, h / 2, base.Position.Z),
			DARK,
			MAT.Metal,
			true
		)
	end
end

-- Build the dressing for `tier` (0 = nothing). front: CFrame on the ground at the facility's front-left corner,
-- local +X runs along the building front and local +Z points away from the building.
-- roof: CFrame on the roof centre (nil for open-air anchors). kind: upgrade id (radio gets a dish).
function FortDecor.build(
	parent: Instance,
	front: CFrame,
	roof: CFrame?,
	tier: number,
	color: Color3,
	kind: string
): Model
	local m = Instance.new("Model")
	m.Name = "Decor_" .. kind
	if tier >= 1 then
		flagpole(m, front * CFrame.new(1.5, 0, 3), color)
		sandbags(m, front * CFrame.new(6, 0, 7), 6.4)
	end
	if tier >= 2 then
		floodMast(m, front * CFrame.new(1.2, 0, 9) * CFrame.Angles(0, math.rad(200), 0))
		crates(m, front * CFrame.new(10, 0, 2.5))
	end
	if tier >= 3 then
		camoNet(m, front * CFrame.new(14, 0, 9))
		jersey(m, front * CFrame.new(6, 0, 12))
	end
	if roof then
		if kind == "radio" and tier >= 1 then
			dish(m, roof * CFrame.new(-3, 0, 0), 2 + tier * 1.2)
		end
		if tier >= 2 then
			roofMast(m, roof * CFrame.new(4, 0, 2), tier)
		end
	end
	m.Parent = parent
	return m
end

return FortDecor
