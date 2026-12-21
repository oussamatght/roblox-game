--!strict
-- Phase E4 fort pieces (procedural, no asset ids): gate turret (~18 parts, head part named "Head" is re-aimed by
-- FortDefenseService), emergency gate barricade, searchlight mast, obstacle-course pieces.
local CollectionService = game:GetService("CollectionService")
local Palette = require(script.Parent.Palette)
local B = require(script.Parent.Build)
local C, M = Palette.Color, Palette.Mat

local Fort = {}

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- auto-turret: pedestal + yawing head. Head pivot = the "Head" part; all head parts are listed in model attribute.
function Fort.turret(parent: Instance, cf: CFrame, name: string): Model
	local m = B.model(parent, name, "PROP_TURRET")
	local base = B.part(
		m,
		V(4, 0.6, 4),
		cf * CFrame.new(0, 0.3, 0),
		{ name = "Base", color = C.DarkSteel, mat = M.Metal }
	)
	B.part(m, V(3.2, 0.3, 3.2), cf * CFrame.new(0, 0.75, 0), { color = C.Amber, mat = M.Plastic })
	B.cylinder(m, 0.6, 2.6, cf * CFrame.new(0, 2.1, 0), { color = C.Steel, mat = M.Metal })
	local head = Instance.new("Model")
	head.Name = "HeadRig"
	head.Parent = m
	local h = B.part(
		head,
		V(2.2, 1.4, 2.6),
		cf * CFrame.new(0, 3.9, 0),
		{ name = "Head", color = C.Olive, mat = M.Metal }
	)
	B.part(head, V(2.3, 0.25, 2.7), cf * CFrame.new(0, 4.65, 0), { color = C.DarkOlive, mat = M.Metal })
	for _, x in { -0.45, 0.45 } do
		B.cylinder(
			head,
			0.18,
			3,
			cf * CFrame.new(x, 3.85, -2.6) * CFrame.Angles(math.rad(90), 0, 0),
			{ color = C.Black, mat = M.Metal }
		)
		B.cylinder(
			head,
			0.24,
			0.5,
			cf * CFrame.new(x, 3.85, -4.0) * CFrame.Angles(math.rad(90), 0, 0),
			{ color = C.DarkSteel, mat = M.Metal }
		)
	end
	B.part(
		head,
		V(0.9, 0.9, 1.2),
		cf * CFrame.new(1.5, 3.7, 0.2),
		{ name = "AmmoBox", color = C.DarkOlive, mat = M.Metal }
	)
	local eye = B.part(
		head,
		V(0.5, 0.3, 0.1),
		cf * CFrame.new(0, 4.2, -1.34),
		{ name = "Eye", color = C.Red, mat = M.Neon, canCollide = false }
	)
	local flash = B.part(
		head,
		V(0.6, 0.6, 0.6),
		cf * CFrame.new(0, 3.85, -4.4),
		{ name = "Flash", color = C.Amber, mat = M.Neon, canCollide = false, transparency = 1 }
	)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Enabled = C.Amber, 12, 3, false
	l.Parent = flash
	local el = Instance.new("PointLight")
	el.Color, el.Range, el.Brightness = C.Red, 5, 1
	el.Parent = eye
	head.PrimaryPart = h
	return B.finish(m, base, { "Prop", "FortTurret" })
end

-- emergency steel barricade across the gate opening (front = local -Z = outside). Returns model + front part.
function Fort.gateBarricade(parent: Instance, cf: CFrame, width: number): Model
	local m = B.model(parent, "GateBarricade", "PROP_GATEBARRICADE")
	local panels = math.max(2, math.floor(width / 7))
	local pw = width / panels
	local root: BasePart? = nil
	for i = 0, panels - 1 do
		local x = -width / 2 + pw * (i + 0.5)
		local p = B.part(
			m,
			V(pw - 0.3, 10, 1.2),
			cf * CFrame.new(x, 5, 0),
			{ name = "Panel", color = C.DarkSteel, mat = M.Metal }
		)
		root = root or p
		for j, y in { 2.2, 7.8 } do
			B.part(
				m,
				V(pw - 0.3, 0.6, 0.1),
				cf * CFrame.new(x, y, -0.65),
				{ color = j == 1 and C.Amber or C.Black, mat = M.Plastic, canCollide = false }
			)
		end
		B.part(
			m,
			V(0.4, 10.4, 1.6),
			cf * CFrame.new(x - pw / 2 + 0.2, 5.2, 0),
			{ color = C.Steel, mat = M.Metal }
		)
	end
	local hp = B.part(
		m,
		V(1, 1, 1),
		cf * CFrame.new(0, 11.5, -1),
		{ name = "HealthAnchor", transparency = 1, canCollide = false }
	)
	return B.finish(m, root or hp, { "Prop", "GateBarricade" })
end

-- searchlight mast; the "Lamp" part is swept by FortDefenseService
function Fort.searchlight(parent: Instance, cf: CFrame): Model
	local m = B.model(parent, "Searchlight", "PROP_SEARCHLIGHT")
	local base = B.part(m, V(2, 0.4, 2), cf * CFrame.new(0, 0.2, 0), { color = C.DarkSteel, mat = M.Metal })
	B.cylinder(m, 0.25, 3, cf * CFrame.new(0, 1.9, 0), { color = C.DarkSteel, mat = M.Metal })
	local lamp = B.part(
		m,
		V(1.6, 1.6, 1.4),
		cf * CFrame.new(0, 3.8, 0),
		{ name = "Lamp", color = C.DarkSteel, mat = M.Metal }
	)
	local lens = B.part(
		m,
		V(1.3, 1.3, 0.1),
		cf * CFrame.new(0, 3.8, -0.75),
		{ name = "Lens", color = C.White, mat = M.Neon, canCollide = false }
	)
	local s = Instance.new("SpotLight")
	s.Range, s.Angle, s.Brightness, s.Face, s.Shadows, s.Enabled =
		90, 24, 5, Enum.NormalId.Front, false, false
	s.Parent = lamp
	CollectionService:AddTag(lamp, "Searchlight")
	return B.finish(m, base, { "Prop" })
end

------------------------------------------------------------------ obstacle course pieces

function Fort.vaultWall(parent: Instance, cf: CFrame)
	B.part(parent, V(8, 2.6, 1), cf * CFrame.new(0, 1.3, 0), { color = C.Wood, mat = M.Wood })
	B.part(parent, V(8.2, 0.3, 1.2), cf * CFrame.new(0, 2.7, 0), { color = C.Amber, mat = M.Plastic })
end

function Fort.steps(parent: Instance, cf: CFrame)
	for i, h in { 2, 3.6, 2.2 } do
		B.part(
			parent,
			V(4, h, 4),
			cf * CFrame.new(0, h / 2, (i - 2) * 5.5),
			{ color = C.Concrete, mat = M.Concrete }
		)
		B.part(
			parent,
			V(4.1, 0.2, 4.1),
			cf * CFrame.new(0, h + 0.1, (i - 2) * 5.5),
			{ color = C.Olive, mat = M.Fabric }
		)
	end
end

-- crouch-under laser bar: two posts + glowing beam at 3.6 studs
function Fort.laser(parent: Instance, cf: CFrame)
	for _, x in { -4.5, 4.5 } do
		B.part(parent, V(0.6, 5, 0.6), cf * CFrame.new(x, 2.5, 0), { color = C.DarkSteel, mat = M.Metal })
	end
	B.part(
		parent,
		V(9, 0.15, 0.15),
		cf * CFrame.new(0, 3.6, 0),
		{ name = "Laser", color = C.Red, mat = M.Neon, canCollide = false }
	)
	B.part(
		parent,
		V(9, 0.15, 0.15),
		cf * CFrame.new(0, 4.6, 0),
		{ name = "Laser", color = C.Red, mat = M.Neon, canCollide = false }
	)
end

function Fort.tires(parent: Instance, cf: CFrame)
	for row = 0, 3 do
		for col = -1, 1 do
			B.cylinder(
				parent,
				1.1,
				0.7,
				cf * CFrame.new(col * 2.6 + (row % 2) * 1.3, 0.35, row * 2.6 - 4),
				{ color = C.Black, mat = M.Rock }
			)
		end
	end
end

function Fort.climbWall(parent: Instance, cf: CFrame)
	B.part(parent, V(8, 5, 1), cf * CFrame.new(0, 2.5, 0), { color = C.Wood, mat = M.Wood })
	B.wedge(
		parent,
		V(8, 5, 5),
		cf * CFrame.new(0, 2.5, -3) * CFrame.Angles(0, math.rad(180), 0),
		{ color = C.Wood, mat = M.Wood }
	)
	B.wedge(parent, V(8, 5, 5), cf * CFrame.new(0, 2.5, 3), { color = C.Wood, mat = M.Wood })
end

-- checkpoint ring on the ground + numbered post
function Fort.checkpoint(parent: Instance, cf: CFrame, index: number, radius: number)
	local ring = B.cylinder(
		parent,
		radius,
		0.12,
		cf * CFrame.new(0, 0.08, 0),
		{ name = "Checkpoint", color = C.Amber, mat = M.Neon, canCollide = false, transparency = 0.55 }
	)
	ring:SetAttribute("Index", index)
	local post =
		B.part(parent, V(0.4, 4, 0.4), cf * CFrame.new(radius, 2, 0), { color = C.DarkSteel, mat = M.Metal })
	local flag = B.part(
		parent,
		V(1.6, 1, 0.08),
		cf * CFrame.new(radius + 0.8, 3.4, 0),
		{ color = C.Amber, mat = M.Fabric, canCollide = false }
	)
	flag:SetAttribute("LocKey", "course.cp" .. math.min(index, 7))
	flag:SetAttribute("Surface", true)
	CollectionService:AddTag(flag, "ZoneLabel")
	return post
end

function Fort.arch(parent: Instance, cf: CFrame, signKey: string)
	for _, x in { -5, 5 } do
		B.part(parent, V(0.8, 8, 0.8), cf * CFrame.new(x, 4, 0), { color = C.DarkSteel, mat = M.Metal })
	end
	local board = B.part(
		parent,
		V(11, 1.6, 0.4),
		cf * CFrame.new(0, 8.4, 0),
		{ color = C.DarkOlive, mat = M.Metal, canCollide = false }
	)
	board:SetAttribute("LocKey", signKey)
	board:SetAttribute("Surface", true)
	CollectionService:AddTag(board, "ZoneLabel")
end

return Fort
