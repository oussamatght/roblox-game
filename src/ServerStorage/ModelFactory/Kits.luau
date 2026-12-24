--!strict
-- Modular kit pieces. Every function: (parent, cf, opts?) -> Model, with PrimaryPart set and part count <= 40.
local Palette = require(script.Parent.Palette)
local B = require(script.Parent.Build)
local Art = require(script.Parent.PropArt)
local C, M = Palette.Color, Palette.Mat

local K = {}
local LEAF_TINT = Vector3.new(0.5, 0.5, 0.26) -- E47: the leaf texture is minty; a dry, dusty green fits the ruins

local function V(x: number, y: number, z: number)
	return Vector3.new(x, y, z)
end
local function at(cf: CFrame, x: number, y: number, z: number)
	return cf * CFrame.new(x, y, z)
end

-- Wall along local X, base at y=0. openings: { {x=center, w=width, y0=bottom, y1=top} } sorted by x.
function K.wall(
	parent: Instance,
	cf: CFrame,
	length: number,
	height: number,
	thick: number,
	openings: { any }?,
	color: Color3?,
	mat: Enum.Material?
)
	local m = B.model(parent, "Wall")
	local col, mt = color or C.Concrete, mat or M.Concrete
	local ops = openings or {}
	table.sort(ops, function(a, b)
		return a.x < b.x
	end)
	local cursor = -length / 2
	local primary: Part? = nil
	local function seg(x0: number, x1: number, y0: number, y1: number)
		if x1 - x0 < 0.05 or y1 - y0 < 0.05 then
			return
		end
		local p = B.part(
			m,
			V(x1 - x0, y1 - y0, thick),
			at(cf, (x0 + x1) / 2, (y0 + y1) / 2, 0),
			{ name = "Seg", color = col, mat = mt }
		)
		primary = primary or p
	end
	for _, o in ops do
		seg(cursor, o.x - o.w / 2, 0, height)
		seg(o.x - o.w / 2, o.x + o.w / 2, 0, o.y0)
		seg(o.x - o.w / 2, o.x + o.w / 2, o.y1, height)
		cursor = o.x + o.w / 2
	end
	seg(cursor, length / 2, 0, height)
	return B.finish(m, primary :: BasePart)
end

function K.crate(parent: Instance, cf: CFrame, size: number?)
	local s = size or 3
	local m = B.model(parent, "Crate", "PROP_CRATE")
	local body = B.part(m, V(s, s, s), at(cf, 0, s / 2, 0), { color = C.Wood, mat = M.Wood })
	B.part(m, V(s + 0.1, 0.3, s + 0.1), at(cf, 0, 0.15, 0), { color = C.DarkSteel, mat = M.Metal })
	B.part(m, V(s + 0.1, 0.3, s + 0.1), at(cf, 0, s - 0.15, 0), { color = C.DarkSteel, mat = M.Metal })
	return B.finish(m, body, { "Prop" })
end

function K.militaryCrate(parent: Instance, cf: CFrame)
	local m = B.model(parent, "MilCrate", "PROP_MILCRATE")
	local body = B.part(m, V(4, 2, 2), at(cf, 0, 1, 0), { color = C.Olive, mat = M.Metal })
	B.part(m, V(4.1, 0.2, 0.4), at(cf, 0, 1.6, 0), { color = C.Amber, mat = M.Plastic })
	return B.finish(m, body, { "Prop" })
end

function K.barrel(parent: Instance, cf: CFrame, explosive: boolean?)
	local m = B.model(parent, "Barrel", "PROP_BARREL")
	local body =
		B.cylinder(m, 1.1, 3, at(cf, 0, 1.5, 0), { color = explosive and C.Red or C.Rust, mat = M.Metal })
	B.cylinder(m, 1.15, 0.2, at(cf, 0, 2.9, 0), { color = C.DarkSteel, mat = M.Metal })
	if explosive then
		m:SetAttribute("Explosive", true)
		m:SetAttribute("Health", 40)
	end
	return B.finish(m, body, { "Prop" })
end

function K.barrier(parent: Instance, cf: CFrame)
	local m = B.model(parent, "Barrier", "PROP_BARRIER")
	local base = B.part(m, V(6, 1, 2), at(cf, 0, 0.5, 0), { color = C.Concrete })
	B.wedge(m, V(1.2, 2, 6), at(cf, 0, 2, 0) * CFrame.Angles(0, math.rad(90), 0), { color = C.Concrete })
	B.part(m, V(6.05, 0.4, 2.05), at(cf, 0, 1.2, 0), { color = C.Amber, mat = M.Plastic })
	return B.finish(m, base, { "Prop" })
end

function K.sandbags(parent: Instance, cf: CFrame, length: number?)
	local m = B.model(parent, "Sandbags", "PROP_SANDBAGS")
	local n = math.max(2, math.floor((length or 8) / 2))
	local first: Part? = nil
	for row = 0, 1 do
		for i = 1, n - row do
			local p = B.part(
				m,
				V(2, 0.9, 1.2),
				at(cf, (i - 0.5 - n / 2) * 2 + row, 0.45 + row * 0.9, 0),
				{ color = C.Khaki, mat = M.Fabric }
			)
			first = first or p
		end
	end
	return B.finish(m, first :: BasePart, { "Prop", "Cover" })
end

function K.tent(parent: Instance, cf: CFrame)
	local m = B.model(parent, "Tent", "PROP_TENT")
	local floor = B.part(m, V(10, 0.3, 8), at(cf, 0, 0.15, 0), { color = C.DarkOlive, mat = M.Fabric })
	B.wedge(
		m,
		V(8, 3.5, 5),
		at(cf, 0, 2, -2.5) * CFrame.Angles(0, math.rad(180), 0),
		{ color = C.Olive, mat = M.Fabric }
	)
	B.wedge(m, V(8, 3.5, 5), at(cf, 0, 2, 2.5), { color = C.Olive, mat = M.Fabric })
	B.part(m, V(0.3, 4, 0.3), at(cf, -4, 2, 0), { color = C.Wood, mat = M.Wood })
	B.part(m, V(0.3, 4, 0.3), at(cf, 4, 2, 0), { color = C.Wood, mat = M.Wood })
	return B.finish(m, floor, { "Prop" })
end

function K.tower(parent: Instance, cf: CFrame, height: number?)
	local h = height or 22
	local m = B.model(parent, "WatchTower", "PROP_TOWER")
	local base = B.part(m, V(8, 0.6, 8), at(cf, 0, 0.3, 0), { color = C.Concrete })
	for _, s in { { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } } do
		B.part(m, V(0.8, h, 0.8), at(cf, s[1], h / 2, s[2]), { color = C.DarkSteel, mat = M.Metal })
	end
	B.part(m, V(9, 0.6, 9), at(cf, 0, h, 0), { color = C.Wood, mat = M.Wood })
	for _, w in { { 0, 4.3, 9, 0.4 }, { 0, -4.3, 9, 0.4 } } do
		B.part(m, V(w[3], 1.2, w[4]), at(cf, w[1], h + 0.9, w[2]), { color = C.DarkOlive, mat = M.Wood })
	end
	B.part(m, V(0.4, 1.2, 9), at(cf, 4.3, h + 0.9, 0), { color = C.DarkOlive, mat = M.Wood })
	B.part(m, V(0.4, 1.2, 9), at(cf, -4.3, h + 0.9, 0), { color = C.DarkOlive, mat = M.Wood })
	B.part(m, V(10, 0.5, 10), at(cf, 0, h + 4.2, 0), { color = C.DarkOlive, mat = M.Metal })
	for _, s in { { -4.5, -4.5 }, { 4.5, -4.5 }, { -4.5, 4.5 }, { 4.5, 4.5 } } do
		B.part(m, V(0.3, 3.5, 0.3), at(cf, s[1], h + 2.4, s[2]), { color = C.DarkSteel, mat = M.Metal })
	end
	-- ladder (climbable via TrussPart)
	local ladder = Instance.new("TrussPart")
	ladder.Size = V(2, h, 2)
	ladder.CFrame = at(cf, 0, h / 2, 5)
	ladder.Anchored = true
	ladder.Color = C.Steel
	ladder.Parent = m
	local spot = B.part(
		m,
		V(1, 1, 1),
		at(cf, 0, h + 3.8, 0),
		{ name = "Floodlight", color = C.White, mat = M.Neon, canCollide = false }
	)
	local light = Instance.new("SpotLight")
	light.Range, light.Angle, light.Brightness = 90, 70, 2
	light.Face = Enum.NormalId.Front
	light.Enabled = false
	light.Parent = spot
	game:GetService("CollectionService"):AddTag(spot, "NightLight")
	return B.finish(m, base, { "Prop", "Tower" })
end

function K.tree(parent: Instance, cf: CFrame, scale: number?)
	local s = scale or 1
	local m = B.model(parent, "Tree", "PROP_TREE")
	local trunk = B.cylinder(m, 0.7 * s, 9 * s, at(cf, 0, 4.5 * s, 0), { color = C.Wood, mat = M.Wood })
	B.ball(
		m,
		V(9, 8, 9) * s,
		at(cf, 0, 11 * s, 0),
		{ color = C.DarkOlive, mat = M.Grass, canCollide = false }
	)
	B.ball(
		m,
		V(6, 6, 6) * s,
		at(cf, 2 * s, 14 * s, 1 * s),
		{ color = C.Grass, mat = M.Grass, canCollide = false }
	)
	Art.dress(m, "Pine", cf, 12 * s, { trunk }, LEAF_TINT)
	return B.finish(m, trunk, { "Prop", "Foliage" })
end

function K.rock(parent: Instance, cf: CFrame, scale: number?)
	local s = scale or 1
	local m = B.model(parent, "Rock", "PROP_ROCK")
	local r = B.ball(m, V(6, 4, 5) * s, at(cf, 0, 1.2 * s, 0), { color = C.Steel, mat = M.Rock })
	B.ball(m, V(3, 2.5, 3) * s, at(cf, 2.5 * s, 0.8 * s, 1 * s), { color = C.DarkSteel, mat = M.Rock })
	return B.finish(m, r, { "Prop" })
end

function K.fence(parent: Instance, cf: CFrame, length: number?)
	local len = length or 12
	local m = B.model(parent, "Fence", "PROP_FENCE")
	local mesh =
		B.part(m, V(len, 6, 0.2), at(cf, 0, 3.5, 0), { color = C.Steel, mat = M.Metal, transparency = 0.45 })
	game:GetService("CollectionService"):AddTag(mesh, "Wire") -- bullets pass (E58)
	for i = 0, math.floor(len / 6) do
		B.part(m, V(0.4, 7, 0.4), at(cf, -len / 2 + i * 6, 3.5, 0), { color = C.DarkSteel, mat = M.Metal })
	end
	B.part(m, V(len, 0.3, 0.3), at(cf, 0, 6.8, 0), { color = C.DarkSteel, mat = M.Metal })
	return B.finish(m, mesh, { "Prop" })
end

function K.lamp(parent: Instance, cf: CFrame, color: Color3?)
	local m = B.model(parent, "Lamp", "PROP_LAMP")
	local pole = B.cylinder(m, 0.35, 14, at(cf, 0, 7, 0), { color = C.DarkSteel, mat = M.Metal })
	B.part(m, V(3, 0.4, 0.5), at(cf, 1.2, 13.8, 0), { color = C.DarkSteel, mat = M.Metal })
	local head = B.part(
		m,
		V(1.6, 0.4, 1.2),
		at(cf, 2.4, 13.5, 0),
		{ name = "Bulb", color = color or C.Amber, mat = M.Neon, canCollide = false }
	)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Enabled = 28, 1.6, color or C.Amber, false
	light.Parent = head
	game:GetService("CollectionService"):AddTag(head, "NightLight")
	return B.finish(m, pole, { "Prop" })
end

function K.generator(parent: Instance, cf: CFrame)
	local m = B.model(parent, "Generator", "PROP_GENERATOR")
	local body = B.part(m, V(5, 3.5, 3), at(cf, 0, 1.75, 0), { color = C.Olive, mat = M.Metal })
	B.part(m, V(4, 0.4, 2), at(cf, 0, 3.7, 0), { color = C.DarkSteel, mat = M.Metal })
	B.cylinder(m, 0.3, 1.5, at(cf, 1.5, 4.3, 0), { color = C.DarkSteel, mat = M.Metal })
	B.part(m, V(1, 0.8, 0.2), at(cf, -1.5, 2.2, 1.55), { color = C.Amber, mat = M.Plastic })
	return B.finish(m, body, { "Prop", "Generator" })
end

function K.vehicleWreck(parent: Instance, cf: CFrame, color: Color3?)
	local m = B.model(parent, "CarWreck", "PROP_CAR")
	local body = B.part(m, V(5.5, 1.8, 11), at(cf, 0, 1.6, 0), { color = color or C.Rust, mat = M.Metal })
	local cabin = B.part(m, V(5, 1.6, 5.5), at(cf, 0, 3.2, -0.5), { color = color or C.Rust, mat = M.Metal })
	B.part(m, V(4.6, 1.2, 0.2), at(cf, 0, 3.3, 2.3), { color = C.Black, mat = M.Plastic, transparency = 0.3 })
	for _, w in { { -2.8, -3.6 }, { 2.8, -3.6 }, { -2.8, 3.6 }, { 2.8, 3.6 } } do
		B.cylinder(
			m,
			1.1,
			0.8,
			at(cf, w[1], 1.1, w[2]) * CFrame.Angles(0, 0, math.rad(90)),
			{ color = C.Black, mat = M.Plastic }
		)
	end
	-- E47: a rusted 3D car; the paint colour washes over the rust
	local tint = color and Vector3.new(color.R, color.G, color.B) * 0.9 + Vector3.one * 0.45
	Art.dress(m, "BurntCar", cf, 12.4, { body, cabin }, tint)
	return B.finish(m, body, { "Prop", "Wreck" })
end

function K.container(parent: Instance, cf: CFrame, color: Color3?)
	local m = B.model(parent, "Container", "PROP_CONTAINER")
	local body = B.part(m, V(8, 8.5, 20), at(cf, 0, 4.25, 0), { color = color or C.Rust, mat = M.Metal })
	for i = -4, 4 do
		B.part(m, V(8.2, 8.7, 0.3), at(cf, 0, 4.25, i * 2.2), { color = C.DarkSteel, mat = M.Metal })
	end
	return B.finish(m, body, { "Prop" })
end

function K.bed(parent: Instance, cf: CFrame)
	local m = B.model(parent, "HospitalBed", "PROP_BED")
	local frame = B.part(m, V(3, 0.4, 6.5), at(cf, 0, 2, 0), { color = C.White, mat = M.Plastic })
	B.part(m, V(2.8, 0.4, 4), at(cf, 0, 2.4, 0.8), { color = C.Khaki, mat = M.Fabric })
	for _, l in { { -1.3, -3 }, { 1.3, -3 }, { -1.3, 3 }, { 1.3, 3 } } do
		B.part(m, V(0.3, 1.8, 0.3), at(cf, l[1], 0.9, l[2]), { color = C.Steel, mat = M.Metal })
	end
	return B.finish(m, frame, { "Prop" })
end

function K.shelf(parent: Instance, cf: CFrame)
	local m = B.model(parent, "Shelf", "PROP_SHELF")
	local back = B.part(m, V(6, 7, 0.3), at(cf, 0, 3.5, 0), { color = C.DarkSteel, mat = M.Metal })
	for i = 0, 3 do
		B.part(m, V(6, 0.3, 2), at(cf, 0, 0.5 + i * 2, 1), { color = C.Steel, mat = M.Metal })
	end
	B.part(m, V(0.3, 7, 2), at(cf, -2.9, 3.5, 1), { color = C.DarkSteel, mat = M.Metal })
	B.part(m, V(0.3, 7, 2), at(cf, 2.9, 3.5, 1), { color = C.DarkSteel, mat = M.Metal })
	return B.finish(m, back, { "Prop" })
end

function K.vendingMachine(parent: Instance, cf: CFrame)
	local m = B.model(parent, "VendingMachine", "PROP_VENDING")
	local body = B.part(m, V(3.5, 6, 2.5), at(cf, 0, 3, 0), { color = C.Red, mat = M.Metal })
	B.part(
		m,
		V(2.4, 3.5, 0.1),
		at(cf, -0.3, 3.6, 1.28),
		{ color = C.Glow, mat = M.Neon, transparency = 0.2, canCollide = false }
	)
	return B.finish(m, body, { "Prop" })
end

function K.sign(parent: Instance, cf: CFrame, locKey: string)
	local m = B.model(parent, "Sign", "PROP_SIGN")
	local post = B.part(m, V(0.5, 8, 0.5), at(cf, 0, 4, 0), { color = C.DarkSteel, mat = M.Metal })
	local board = B.part(m, V(8, 2.4, 0.3), at(cf, 0, 8.2, 0), { color = C.DarkOlive, mat = M.Metal })
	board:SetAttribute("LocKey", locKey)
	game:GetService("CollectionService"):AddTag(board, "ZoneLabel")
	return B.finish(m, post, { "Prop" })
end

function K.radioTower(parent: Instance, cf: CFrame, height: number?)
	local h = height or 60
	local m = B.model(parent, "RadioTower", "PROP_RADIOTOWER")
	local base = B.part(m, V(10, 1, 10), at(cf, 0, 0.5, 0), { color = C.Concrete })
	for _, l in { { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } } do
		B.part(m, V(0.6, h, 0.6), at(cf, l[1] * 0.4, h / 2, l[2] * 0.4), { color = C.Steel, mat = M.Metal })
	end
	for i = 1, 8 do
		B.part(m, V(3.6, 0.3, 3.6), at(cf, 0, i * h / 9, 0), { color = C.Red, mat = M.Metal })
	end
	local beacon =
		B.part(m, V(1, 1, 1), at(cf, 0, h + 0.5, 0), { color = C.Red, mat = M.Neon, canCollide = false })
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = C.Red, 30, 2
	l.Parent = beacon
	return B.finish(m, base, { "Prop", "RadioTower" })
end

function K.helipad(parent: Instance, cf: CFrame)
	local m = B.model(parent, "Helipad", "PROP_HELIPAD")
	local pad = B.cylinder(m, 20, 0.6, at(cf, 0, 0.3, 0), { color = C.DarkSteel, mat = M.Concrete })
	B.part(m, V(3, 0.05, 20), at(cf, -4, 0.65, 0), { color = C.White, mat = M.Plastic, canCollide = false })
	B.part(m, V(3, 0.05, 20), at(cf, 4, 0.65, 0), { color = C.White, mat = M.Plastic, canCollide = false })
	B.part(m, V(8, 0.05, 3), at(cf, 0, 0.65, 0), { color = C.White, mat = M.Plastic, canCollide = false })
	return B.finish(m, pad, { "Prop", "Helipad" })
end

function K.roadSegment(parent: Instance, cf: CFrame, length: number, width: number)
	local m = B.model(parent, "Road", "PROP_ROAD")
	local r = B.part(m, V(width, 0.4, length), at(cf, 0, 0.2, 0), { color = C.Asphalt, mat = M.Asphalt })
	B.part(
		m,
		V(0.4, 0.05, length * 0.9),
		at(cf, 0, 0.42, 0),
		{ color = C.Amber, mat = M.Plastic, canCollide = false }
	)
	return B.finish(m, r, { "Road" })
end

function K.dumpster(parent: Instance, cf: CFrame)
	local m = B.model(parent, "Dumpster", "PROP_DUMPSTER")
	local b = B.part(m, V(6, 3.5, 3), at(cf, 0, 1.75, 0), { color = C.DarkOlive, mat = M.Metal })
	B.part(m, V(6.2, 0.3, 3.2), at(cf, 0, 3.6, 0), { color = C.DarkSteel, mat = M.Metal })
	Art.dress(m, "Dumpster", cf, 6.2, { b })
	return B.finish(m, b, { "Prop" })
end

function K.bench(parent: Instance, cf: CFrame)
	local m = B.model(parent, "Bench", "PROP_BENCH")
	local seat = B.part(m, V(5, 0.3, 1.4), at(cf, 0, 1.6, 0), { color = C.Wood, mat = M.Wood })
	B.part(m, V(5, 1.2, 0.3), at(cf, 0, 2.4, -0.6), { color = C.Wood, mat = M.Wood })
	B.part(m, V(0.3, 1.6, 1.4), at(cf, -2.2, 0.8, 0), { color = C.DarkSteel, mat = M.Metal })
	B.part(m, V(0.3, 1.6, 1.4), at(cf, 2.2, 0.8, 0), { color = C.DarkSteel, mat = M.Metal })
	return B.finish(m, seat, { "Prop" })
end

function K.memorialWall(parent: Instance, cf: CFrame)
	local m = B.model(parent, "MemorialWall", "PROP_MEMORIAL")
	local w = B.part(m, V(24, 7, 1.5), at(cf, 0, 3.5, 0), { color = C.DarkSteel, mat = M.Concrete })
	for i = 1, 10 do
		B.part(
			m,
			V(1.8, 0.4, 0.1),
			at(cf, -10.8 + (i - 1) * 2.4, 1 + (i % 3) * 1.6, 0.8),
			{ color = C.White, mat = M.Plastic, canCollide = false }
		)
	end
	return B.finish(m, w, { "Prop", "Memorial" })
end

function K.floodlightPost(parent: Instance, cf: CFrame)
	local m = B.model(parent, "FloodPost", "PROP_FLOODPOST")
	local pole = B.cylinder(m, 0.4, 20, at(cf, 0, 10, 0), { color = C.DarkSteel, mat = M.Metal })
	local lamp = B.part(
		m,
		V(3, 1.5, 1),
		at(cf, 0, 20.5, 0),
		{ name = "Bulb", color = C.White, mat = M.Neon, canCollide = false }
	)
	local sl = Instance.new("SpotLight")
	sl.Range, sl.Angle, sl.Brightness, sl.Face, sl.Enabled = 80, 90, 2.5, Enum.NormalId.Bottom, false
	sl.Parent = lamp
	game:GetService("CollectionService"):AddTag(lamp, "NightLight")
	return B.finish(m, pole, { "Prop" })
end

-- Registry for tests / debug: every kit that takes (parent, cf).
K.simple = {
	"crate",
	"militaryCrate",
	"barrel",
	"barrier",
	"sandbags",
	"tent",
	"tower",
	"tree",
	"rock",
	"fence",
	"lamp",
	"generator",
	"vehicleWreck",
	"container",
	"bed",
	"shelf",
	"vendingMachine",
	"radioTower",
	"helipad",
	"dumpster",
	"bench",
	"memorialWall",
	"floodlightPost",
}

return K
