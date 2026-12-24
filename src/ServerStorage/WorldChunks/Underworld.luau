--!strict
-- Phase E43: builds the underground regions of Config/Underworld (worlds 1 and 2): chambers with walls, ceilings,
-- floors and dressing per kind, tunnels between them (walls cut exactly where a tunnel meets a chamber, a lintel
-- above it), zombie / loot markers and the way-up prompts. Procedural parts only, no asset ids.
-- The surface entrances are placed by UnderworldService (they need the built surface to find open ground).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Buildings = require(MF.Buildings)
local Config = require(ReplicatedStorage.Shared.Config)
local U = require(ReplicatedStorage.Shared.Logic.Underworld)
local Horror = require(script.Parent.Horror) -- E48 looks and dressing of the horror places

local C, M = Palette.Color, Palette.Mat
local V = Vector3.new
local W = {}

local WALL_T = 6 -- wall thickness
local FLOOR_T = 4

type Opening = { side: string, at: number, half: number } -- along-side coordinate (world) and half-width

-- look per kind: floor / wall colours and materials, light colour, rough (jittered rock) walls
local LOOK = {
	hub = { floor = C.Concrete, fmat = M.Concrete, wall = C.Concrete, wmat = M.Concrete, light = C.Amber },
	villas = {
		floor = C.Dirt,
		fmat = M.Brick,
		wall = C.DarkSteel,
		wmat = M.Rock,
		light = Color3.fromRGB(150, 220, 160),
		rough = true,
	},
	ruins = {
		floor = C.Khaki,
		fmat = M.Rock,
		wall = C.Steel,
		wmat = M.Rock,
		light = Color3.fromRGB(255, 190, 120),
		rough = true,
	},
	jungle = {
		floor = C.Grass,
		fmat = M.Grass,
		wall = C.DarkOlive,
		wmat = M.Rock,
		light = Color3.fromRGB(190, 255, 170),
		rough = true,
	},
	bunker = {
		floor = C.Gravel,
		fmat = M.Concrete,
		wall = C.Concrete,
		wmat = M.Concrete,
		light = Color3.fromRGB(255, 80, 60),
	},
	ravine = {
		floor = C.Dirt,
		fmat = M.Rock,
		wall = C.DarkSteel,
		wmat = M.Rock,
		light = Color3.fromRGB(255, 160, 90),
		rough = true,
	},
	camp = {
		floor = C.Dirt,
		fmat = M.Quarry,
		wall = C.DarkSteel,
		wmat = M.Rock,
		light = Color3.fromRGB(255, 170, 80),
		rough = true,
	},
	cave = {
		floor = C.DarkSteel,
		fmat = M.Rock,
		wall = C.DarkSteel,
		wmat = M.Rock,
		light = C.Glow,
		rough = true,
	},
	mine = { floor = C.Quarry, fmat = M.Quarry, wall = C.Rust, wmat = M.Rock, light = C.Amber, rough = true },
}

local function light(parent: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness, false
	l.Parent = parent
end

-- a hanging bulb with a light that is always on (not a NightLight)
local function bulb(parent: Instance, at: Vector3, color: Color3, range: number)
	B.part(
		parent,
		V(0.15, 4, 0.15),
		CFrame.new(at + V(0, 2, 0)),
		{ name = "Cord", color = C.Black, canCollide = false }
	)
	local b = B.part(
		parent,
		V(1, 1, 1),
		CFrame.new(at),
		{ name = "Bulb", color = color, mat = M.Neon, canCollide = false }
	)
	b.Shape = Enum.PartType.Ball
	light(b, color, range, 1.4)
end

local function marker(parent: Instance, tag: string, at: Vector3, zone: string, lootTable: string?)
	local m = B.part(
		parent,
		V(1, 1, 1),
		CFrame.new(at),
		{ name = tag, canCollide = false, canQuery = false, transparency = 1, tag = tag }
	)
	m:SetAttribute("Zone", zone)
	if lootTable then
		m:SetAttribute("LootTable", lootTable)
	end
	m:SetAttribute("Underground", true)
end

-- free intervals of [a, b] once the openings are cut out
local function cut(a: number, b: number, holes: { { number } }): { { number } }
	table.sort(holes, function(x, y)
		return x[1] < y[1]
	end)
	local out, cur = {}, a
	for _, h in holes do
		if h[1] > cur then
			table.insert(out, { cur, math.min(h[1], b) })
		end
		cur = math.max(cur, h[2])
	end
	if cur < b then
		table.insert(out, { cur, b })
	end
	return out
end

-- one side of a chamber: wall pieces between the openings (rough = rock chunks of varied depth), and a lintel over
-- each opening up to the ceiling
local function side(
	parent: Instance,
	r: U.Rect,
	s: string,
	floorY: number,
	bottom: number,
	h: number,
	look: any,
	openings: { Opening },
	tunnelH: number,
	rng: Random,
	step: number
)
	local along = (s == "x0" or s == "x1") -- wall runs along Z
	local fixed = if s == "x0" then r.x0 elseif s == "x1" then r.x1 elseif s == "z0" then r.z0 else r.z1
	local a0, a1 = if along then r.z0 else r.x0, if along then r.z1 else r.x1
	a0 -= WALL_T / 2
	a1 += WALL_T / 2
	local holes = {}
	for _, o in openings do
		if o.side == s then
			table.insert(holes, { o.at - o.half, o.at + o.half })
		end
	end
	local outward = if s == "x0" or s == "z0" then -1 else 1
	local function piece(c: number, len: number, y0: number, y1: number, name: string)
		local depth = WALL_T + (if look.rough then rng:NextNumber(0, 5) else 0)
		local off = fixed + outward * (depth / 2 - WALL_T / 2)
		local size = if along then V(depth, y1 - y0, len) else V(len, y1 - y0, depth)
		local pos = if along then V(off, (y0 + y1) / 2, c) else V(c, (y0 + y1) / 2, off)
		B.part(parent, size, CFrame.new(pos), { name = name, color = look.wall, mat = look.wmat })
	end
	for _, seg in cut(a0, a1, holes) do
		local len = seg[2] - seg[1]
		local n = math.max(1, math.floor(len / step + 0.5))
		local each = len / n
		for i = 0, n - 1 do
			piece(seg[1] + each * (i + 0.5), each + 0.05, bottom, floorY + h, "CaveWall")
		end
	end
	for _, hole in holes do
		piece((hole[1] + hole[2]) / 2, hole[2] - hole[1], floorY + tunnelH, floorY + h, "Lintel")
	end
end

local function tunnel(parent: Instance, t: any, tunnelH: number, look: any, horror: boolean?)
	local from, to = t.from, t.to
	-- run into both chambers far enough that, even when the tunnel meets the wall at an angle, both tunnel walls
	-- reach past the wall's thickness (otherwise a slit to the outside shows the sky)
	local function reach(sideId: string): number
		local along = (sideId == "x0" or sideId == "x1")
		local cross = math.max(math.abs(if along then t.dir.X else t.dir.Z), 0.35)
		local slant = math.sqrt(math.max(0, 1 - cross * cross)) / cross -- tan of the angle to the wall's normal
		return math.min(WALL_T / cross + (t.width / 2 + WALL_T) * slant + 1, 40)
	end
	local a = from - t.dir * reach(t.sideA)
	local b = to + t.dir * reach(t.sideB)
	local len = (b - a).Magnitude
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, mid + t.dir)
	local y = from.Y
	local base = CFrame.new(mid.X, y, mid.Z) * (cf - cf.Position)
	B.part(parent, V(t.width, FLOOR_T, len), base * CFrame.new(0, -FLOOR_T / 2 - 0.12, 0), {
		name = "TunnelFloor",
		color = look.floor,
		mat = look.fmat,
	})
	B.part(parent, V(t.width + WALL_T * 2, FLOOR_T, len), base * CFrame.new(0, tunnelH + FLOOR_T / 2, 0), {
		name = "TunnelRoof",
		color = look.wall,
		mat = look.wmat,
	})
	for _, sgn in { -1, 1 } do
		B.part(
			parent,
			V(WALL_T, tunnelH, len),
			base * CFrame.new(sgn * (t.width / 2 + WALL_T / 2), tunnelH / 2, 0),
			{ name = "TunnelWall", color = look.wall, mat = look.wmat }
		)
	end
	-- support frames and a lamp in the middle
	local n = math.max(1, math.floor(len / 24))
	for i = 1, n do
		local f = base * CFrame.new(0, 0, -len / 2 + i * len / (n + 1))
		for _, sgn in { -1, 1 } do
			B.part(
				parent,
				V(1, tunnelH - 1, 1),
				f * CFrame.new(sgn * (t.width / 2 - 0.6), (tunnelH - 1) / 2, 0),
				{
					name = "Prop",
					color = C.Wood,
					mat = M.Wood,
				}
			)
		end
		B.part(
			parent,
			V(t.width, 1, 1),
			f * CFrame.new(0, tunnelH - 1, 0),
			{ name = "Prop", color = C.Wood, mat = M.Wood }
		)
	end
	if not horror then
		bulb(parent, (base * CFrame.new(0, tunnelH - 3, 0)).Position, C.Amber, 26)
	elseif not t.hidden then
		local glow = B.part(
			parent,
			V(1.6, 0.4, 1.6),
			base * CFrame.new(0, tunnelH - 0.4, 0),
			{ name = "Bulb", color = look.light, mat = M.Neon, canCollide = false, tag = "FlickerLight" }
		)
		light(glow, look.light, 24, 1)
	end
	-- E48 false wall: looks like the chamber's wall, you walk through it (a secret room behind)
	if t.hidden then
		B.part(
			parent,
			V(t.width + 6, tunnelH + 2, 1.2),
			CFrame.lookAt(from, from + t.dir) * CFrame.new(0, tunnelH / 2, 0),
			{ name = "FalseWall", color = look.wall, mat = look.wmat, canCollide = false }
		)
	end
end

-- spots on the floor of a room, away from the walls (rng-driven, deterministic)
local function spot(rng: Random, r: U.Rect, margin: number): (number, number)
	return rng:NextNumber(r.x0 + margin, r.x1 - margin), rng:NextNumber(r.z0 + margin, r.z1 - margin)
end

-- per-kind dressing ---------------------------------------------------------------------------------------------
local DRESS: { [string]: (Instance, any, U.Rect, number, Random, any, string) -> () } = {}

DRESS.hub = function(f, room, r, y, rng, look, _zone)
	for _ = 1, 6 do
		local x, z = spot(rng, r, 8)
		Kits.crate(f, CFrame.new(x, y, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0))
	end
	for i = 0, 3 do
		Kits.barrel(f, CFrame.new(r.x0 + 6 + i * 3, y, r.z1 - 6))
	end
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	for _, d in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		bulb(f, V(cx + d[1] * room.size[1] / 4, y + room.h - 4, cz + d[2] * room.size[2] / 4), look.light, 40)
	end
	Kits.sign(f, CFrame.new(cx + room.size[1] / 3, y, r.z0 + 6), room.locKey)
end

DRESS.villas = function(f, room, r, y, rng, look, zone)
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	-- an old cobbled street through the middle
	B.part(
		f,
		V(room.size[1] - 12, 0.3, 14),
		CFrame.new(cx, y + 0.15, cz),
		{ name = "OldStreet", color = C.Concrete, mat = M.Brick }
	)
	local n = room.villas or 3
	local doorDefaults = Config.get("Shelter").door
	local interior =
		{ pieces = Config.get("Shelter").interiors.residential, opts = Config.get("Shelter").furnish }
	for i = 1, n do
		local x = r.x0 + room.size[1] * i / (n + 1)
		local z = if i % 2 == 0 then cz + 34 else cz - 34
		local face = if i % 2 == 0 then math.pi else 0
		local bld = Buildings.build(f, CFrame.new(x, y, z) * CFrame.Angles(0, face, 0), {
			name = "InfectedVilla",
			w = 30,
			d = 24,
			floors = 2,
			color = if i % 2 == 0 then C.CivCream else C.Khaki,
			roofColor = C.Rust,
			loot = 2,
			zombies = 2,
			zone = zone,
			locKey = room.locKey,
			door = doorDefaults,
			interior = interior,
		})
		bld:SetAttribute("Underground", true)
		Kits.fence(f, CFrame.new(x, y, z + (if i % 2 == 0 then -18 else 18)), 30)
		-- an old street lamp with a sickly glow and spore growths
		local lampAt = V(x + 18, y, cz + (if i % 2 == 0 then 10 else -10))
		B.cylinder(
			f,
			0.35,
			11,
			CFrame.new(lampAt + V(0, 5.5, 0)),
			{ name = "Prop", color = C.Black, mat = M.Metal }
		)
		local glass = B.part(f, V(1.4, 1.8, 1.4), CFrame.new(lampAt + V(0, 11.6, 0)), {
			name = "LampGlass",
			color = look.light,
			mat = M.Neon,
			canCollide = false,
		})
		light(glass, look.light, 34, 1.3)
		for _ = 1, 4 do
			local sx, sz = spot(rng, r, 6)
			B.ball(f, V(2, 1.4, 2) * rng:NextNumber(0.6, 1.4), CFrame.new(sx, y + 0.5, sz), {
				name = "Spores",
				color = Color3.fromRGB(140, 210, 120),
				mat = M.Neon,
				canCollide = false,
			})
		end
	end
	for _ = 1, 6 do
		local x, z = spot(rng, r, 8)
		Kits.rock(f, CFrame.new(x, y, z), rng:NextNumber(0.8, 1.8))
	end
end

DRESS.ruins = function(f, room, r, y, rng, look, _zone)
	for _ = 1, 14 do
		local x, z = spot(rng, r, 10)
		local hgt = rng:NextNumber(6, room.h - 10)
		B.cylinder(
			f,
			2.2,
			hgt,
			CFrame.new(x, y + hgt / 2, z),
			{ name = "Column", color = C.Bone, mat = M.Rock }
		)
	end
	for _ = 1, 5 do
		local x, z = spot(rng, r, 14)
		B.cylinder(
			f,
			2.2,
			16,
			CFrame.new(x, y + 2.2, z) * CFrame.Angles(math.rad(90), rng:NextNumber(0, 6), 0),
			{ name = "FallenColumn", color = C.Bone, mat = M.Rock }
		)
	end
	for _ = 1, 6 do
		local x, z = spot(rng, r, 12)
		B.part(
			f,
			V(rng:NextNumber(10, 24), rng:NextNumber(4, 12), 2),
			CFrame.new(x, y + 3, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
			{ name = "BrokenWall", color = C.Khaki, mat = M.Brick }
		)
	end
	for _ = 1, 10 do
		local x, z = spot(rng, r, 6)
		Kits.rock(f, CFrame.new(x, y, z), rng:NextNumber(0.5, 1.4))
	end
	-- an arch
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	for _, d in { -7, 7 } do
		B.part(f, V(3, 18, 3), CFrame.new(cx + d, y + 9, cz), { name = "Arch", color = C.Bone, mat = M.Rock })
	end
	B.part(f, V(17, 3, 3), CFrame.new(cx, y + 19.5, cz), { name = "Arch", color = C.Bone, mat = M.Rock })
	for _ = 1, 4 do
		local x, z = spot(rng, r, 20)
		local brazier = B.part(
			f,
			V(2, 2, 2),
			CFrame.new(x, y + 1, z),
			{ name = "Brazier", color = C.Amber, mat = M.Neon }
		)
		light(brazier, look.light, 36, 1.5)
	end
end

DRESS.jungle = function(f, room, r, y, rng, look, _zone)
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	-- the light shaft: a glowing crack in the roof and a wide beam down
	local crack = B.part(f, V(1, 26, 26), CFrame.new(cx, y + room.h - 0.5, cz), {
		name = "LightShaft",
		color = Color3.fromRGB(230, 255, 210),
		mat = M.Neon,
		canCollide = false,
	})
	crack.Shape = Enum.PartType.Cylinder
	crack.CFrame = CFrame.new(cx, y + room.h - 0.5, cz) * CFrame.Angles(0, 0, math.rad(90))
	local sp = Instance.new("SpotLight")
	sp.Face, sp.Angle, sp.Range, sp.Brightness, sp.Color =
		Enum.NormalId.Left, 90, room.h + 20, 5, Color3.fromRGB(230, 255, 210)
	sp.Parent = crack
	-- soft green light from the canopy so the whole cavern reads, not only the shaft
	for _, d in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local glow = B.part(
			f,
			V(1, 1, 1),
			CFrame.new(cx + d[1] * room.size[1] / 4, y + room.h * 0.6, cz + d[2] * room.size[2] / 4),
			{ name = "CanopyGlow", transparency = 1, canCollide = false, canQuery = false }
		)
		light(glow, look.light, 60, 1.2)
	end
	for _ = 1, 18 do
		local x, z = spot(rng, r, 10)
		if (V(x, 0, z) - V(cx, 0, cz)).Magnitude > 12 then
			Kits.tree(f, CFrame.new(x, y, z), rng:NextNumber(1.5, 2.6))
		end
	end
	for _ = 1, 22 do
		local x, z = spot(rng, r, 4)
		local len = rng:NextNumber(8, room.h - 12)
		B.part(f, V(0.4, len, 0.4), CFrame.new(x, y + room.h - len / 2, z), {
			name = "Vine",
			color = C.Grass,
			mat = M.Grass,
			canCollide = false,
		})
	end
	for _ = 1, 24 do
		local x, z = spot(rng, r, 4)
		B.wedge(
			f,
			V(3, rng:NextNumber(1.5, 3), 4),
			CFrame.new(x, y + 1, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
			{
				name = "Fern",
				color = C.Grass,
				mat = M.Grass,
				canCollide = false,
			}
		)
	end
	B.part(f, V(34, 0.6, 22), CFrame.new(cx + room.size[1] / 4, y + 0.3, cz - room.size[2] / 4), {
		name = "Pond",
		color = Color3.fromRGB(40, 90, 80),
		mat = Enum.Material.Glass,
		canCollide = false,
	}).Transparency =
		0.3
	for _ = 1, 8 do
		local x, z = spot(rng, r, 6)
		local m = B.ball(f, V(1.6, 1.2, 1.6), CFrame.new(x, y + 0.6, z), {
			name = "GlowCap",
			color = look.light,
			mat = M.Neon,
			canCollide = false,
		})
		if rng:NextNumber() < 0.4 then
			light(m, look.light, 18, 1)
		end
	end
end

DRESS.bunker = function(f, room, r, y, rng, look, _zone)
	for i = 0, 5 do
		Kits.bed(f, CFrame.new(r.x0 + 10 + i * 9, y, r.z1 - 8))
	end
	for i = 0, 3 do
		Kits.shelf(f, CFrame.new(r.x1 - 6, y, r.z0 + 10 + i * 12) * CFrame.Angles(0, math.rad(90), 0))
	end
	for _ = 1, 6 do
		local x, z = spot(rng, r, 10)
		Kits.militaryCrate(f, CFrame.new(x, y, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0))
	end
	for _ = 1, 3 do
		local x, z = spot(rng, r, 16)
		Kits.sandbags(f, CFrame.new(x, y, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), 10)
	end
	-- red emergency lights and a few white work lights
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	for _, d in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
		bulb(f, V(cx + d[1] * room.size[1] / 3, y + room.h - 3, cz + d[2] * room.size[2] / 3), look.light, 30)
	end
	bulb(f, V(cx, y + room.h - 3, cz), Color3.fromRGB(230, 235, 255), 40)
	Kits.generator(f, CFrame.new(r.x0 + 10, y, r.z0 + 10))
	Kits.sign(f, CFrame.new(cx, y, r.z0 + 4), room.locKey)
end

DRESS.ravine = function(f, room, r, y, rng, look, _zone)
	for _ = 1, 12 do
		local x, z = spot(rng, r, 8)
		Kits.rock(f, CFrame.new(x, y, z), rng:NextNumber(0.8, 2.2))
	end
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	for _, d in { { -1, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 } } do
		local fire = B.part(
			f,
			V(2, 1, 2),
			CFrame.new(cx + d[1] * room.size[1] / 3, y + 0.5, cz + d[2] * room.size[2] / 2.6),
			{ name = "Embers", color = C.Amber, mat = M.Neon, canCollide = false }
		)
		light(fire, look.light, 40, 1.6)
	end
end

DRESS.camp = function(f, room, r, y, rng, look, _zone)
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	for i = 0, 3 do
		Kits.tent(f, CFrame.new(r.x0 + 14 + i * 22, y, r.z1 - 14) * CFrame.Angles(0, math.pi, 0))
	end
	local fire = B.part(
		f,
		V(3, 1, 3),
		CFrame.new(cx, y + 0.5, cz),
		{ name = "Campfire", color = C.Amber, mat = M.Neon, canCollide = false }
	)
	light(fire, look.light, 44, 2)
	local flame = Instance.new("Fire")
	flame.Size, flame.Heat = 5, 6
	flame.Parent = fire
	for i = 0, 2 do
		Kits.bench(f, CFrame.new(cx - 8 + i * 8, y, cz + 7))
	end
	for _ = 1, 5 do
		local x, z = spot(rng, r, 8)
		Kits.crate(f, CFrame.new(x, y, z))
	end
	Kits.sandbags(f, CFrame.new(cx, y, r.z0 + 8), 20)
	Kits.sign(f, CFrame.new(cx + 16, y, r.z0 + 6), room.locKey)
end

DRESS.cave = function(f, room, r, y, rng, look, _zone)
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	for _, d in { { -1, 0 }, { 1, 0 }, { 0, 1 } } do
		local glow = B.part(
			f,
			V(1, 1, 1),
			CFrame.new(cx + d[1] * room.size[1] / 3, y + room.h * 0.5, cz + d[2] * room.size[2] / 3),
			{ name = "CaveGlow", transparency = 1, canCollide = false, canQuery = false }
		)
		light(glow, look.light, 55, 1)
	end
	for _ = 1, 16 do
		local x, z = spot(rng, r, 6)
		local hgt = rng:NextNumber(4, 12)
		B.wedge(f, V(3, hgt, 3), CFrame.new(x, y + hgt / 2, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), {
			name = "Stalagmite",
			color = C.Steel,
			mat = M.Rock,
		})
	end
	for _ = 1, 16 do
		local x, z = spot(rng, r, 6)
		local hgt = rng:NextNumber(4, 10)
		B.wedge(
			f,
			V(3, hgt, 3),
			CFrame.new(x, y + room.h - hgt / 2, z) * CFrame.Angles(math.pi, rng:NextNumber(0, 6), 0),
			{ name = "Stalactite", color = C.Steel, mat = M.Rock, canCollide = false }
		)
	end
	for _ = 1, 10 do
		local x, z = spot(rng, r, 6)
		local c = B.part(
			f,
			V(1.2, rng:NextNumber(2, 5), 1.2),
			CFrame.new(x, y + 1.5, z) * CFrame.Angles(0.3, rng:NextNumber(0, 6), 0.2),
			{
				name = "Crystal",
				color = look.light,
				mat = M.Neon,
				canCollide = false,
			}
		)
		if rng:NextNumber() < 0.5 then
			light(c, look.light, 22, 1.2)
		end
	end
	for _ = 1, 8 do
		local x, z = spot(rng, r, 8)
		Kits.rock(f, CFrame.new(x, y, z), rng:NextNumber(0.8, 2))
	end
end

DRESS.mine = function(f, room, r, y, rng, look, _zone)
	local long = room.size[1] >= room.size[2]
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	local len = if long then room.size[1] else room.size[2]
	local wid = if long then room.size[2] else room.size[1]
	local function at(a: number, b: number): Vector3
		return if long then V(cx + a, y, cz + b) else V(cx + b, y, cz + a)
	end
	-- timber frames along the gallery
	for a = -len / 2 + 12, len / 2 - 12, 20 do
		for _, b in { -wid / 2 + 6, wid / 2 - 6 } do
			B.part(
				f,
				V(1.4, room.h, 1.4),
				CFrame.new(at(a, b) + V(0, room.h / 2, 0)),
				{ name = "MineTimber", color = C.Wood, mat = M.Wood }
			)
		end
		local beam = if long then V(1.4, 1.4, wid - 10) else V(wid - 10, 1.4, 1.4)
		B.part(
			f,
			beam,
			CFrame.new(at(a, 0) + V(0, room.h - 1, 0)),
			{ name = "MineTimber", color = C.Wood, mat = M.Wood }
		)
	end
	-- rails and carts
	for _, b in { -2, 2 } do
		local size = if long then V(len - 10, 0.4, 0.4) else V(0.4, 0.4, len - 10)
		B.part(
			f,
			size,
			CFrame.new(at(0, b) + V(0, 0.3, 0)),
			{ name = "Rail", color = C.DarkSteel, mat = M.Metal }
		)
	end
	for k = -1, 1 do
		B.part(
			f,
			V(5, 3, 4),
			CFrame.new(at(k * len / 4, 0) + V(0, 2, 0)),
			{ name = "MineCart", color = C.Rust, mat = M.Metal }
		)
	end
	for a = -len / 2 + 22, len / 2 - 22, 40 do
		bulb(f, at(a, 0) + V(0, room.h - 4, 0), look.light, 34)
	end
	for _ = 1, 8 do
		local x, z = spot(rng, r, 8)
		Kits.rock(f, CFrame.new(x, y, z), rng:NextNumber(0.6, 1.6))
	end
end

-- the ravine floor: two ledges and a deep band in the middle with a bridge across and a ramp out of the bottom
local function ravineFloor(f: Instance, room: any, r: U.Rect, y: number, look: any)
	local drop = room.drop or 24
	local band = 40
	local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
	local w, d = room.size[1], room.size[2]
	local ledge = (d - band) / 2
	for _, sgn in { -1, 1 } do
		B.part(
			f,
			V(w, drop + FLOOR_T, ledge),
			CFrame.new(cx, y - (drop + FLOOR_T) / 2, cz + sgn * (band / 2 + ledge / 2)),
			{
				name = "Ledge",
				color = look.floor,
				mat = look.fmat,
			}
		)
	end
	B.part(
		f,
		V(w, FLOOR_T, band),
		CFrame.new(cx, y - drop - FLOOR_T / 2, cz),
		{ name = "RavineBottom", color = C.DarkSteel, mat = M.Rock }
	)
	-- bridge: planks and rope rails
	local bx = cx - w / 5
	B.part(
		f,
		V(8, 0.6, band + 4),
		CFrame.new(bx, y - 0.3, cz),
		{ name = "Bridge", color = C.Wood, mat = M.Wood }
	)
	for _, sgn in { -1, 1 } do
		B.part(
			f,
			V(0.3, 0.3, band + 4),
			CFrame.new(bx + sgn * 4, y + 3, cz),
			{ name = "Rope", color = C.Khaki, mat = M.Fabric, canCollide = false }
		)
		for _, e in { -1, 1 } do
			B.part(
				f,
				V(0.6, 4, 0.6),
				CFrame.new(bx + sgn * 4, y + 2, cz + e * (band / 2 + 1)),
				{ name = "Post", color = C.Wood, mat = M.Wood }
			)
		end
	end
	-- ramp out of the bottom: runs east along the foot of the south ledge, its high end level with the ledge (a wedge
	-- is high at its local +Z end; turned 90 degrees that end points east)
	local rampLen = drop * 1.8
	B.wedge(
		f,
		V(10, drop, rampLen),
		CFrame.new(cx + w / 2 - rampLen / 2 - 2, y - drop / 2, cz - band / 2 + 5)
			* CFrame.Angles(0, math.pi / 2, 0),
		{ name = "RavineRamp", color = look.floor, mat = look.fmat }
	)
	return band, drop
end

-- where a way-up prompt stands: the middle of a side with no tunnel mouth, 9 studs in
local function exitSpot(r: U.Rect, openings: { Opening }): (Vector3, string)
	for _, s in { "z0", "x0", "x1", "z1" } do
		local used = false
		for _, o in openings do
			if o.side == s then
				used = true
			end
		end
		if not used then
			local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
			if s == "z0" then
				return V(cx, 0, r.z0 + 9), s
			elseif s == "z1" then
				return V(cx, 0, r.z1 - 9), s
			elseif s == "x0" then
				return V(r.x0 + 9, 0, cz), s
			else
				return V(r.x1 - 9, 0, cz), s
			end
		end
	end
	return V((r.x0 + r.x1) / 2, 0, (r.z0 + r.z1) / 2), "z0"
end

-- stairs that climb into the rock with a glowing exit sign; returns the prompt part
local function wayUp(f: Instance, at: Vector3, s: string, regionKey: string): BasePart
	local face = if s == "z0"
		then 0
		elseif s == "z1" then math.pi
		elseif s == "x0" then math.pi / 2
		else -math.pi / 2
	local cf = CFrame.new(at) * CFrame.Angles(0, face, 0)
	for i = 0, 5 do
		B.part(
			f,
			V(8, 1, 2),
			cf * CFrame.new(0, 0.5 + i, -2 - i * 2),
			{ name = "Stair", color = C.Concrete, mat = M.Concrete }
		)
	end
	local sign = B.part(
		f,
		V(5, 1.4, 0.3),
		cf * CFrame.new(0, 9, -6),
		{ name = "ExitSign", color = Color3.fromRGB(80, 220, 120), mat = M.Neon, canCollide = false }
	)
	light(sign, Color3.fromRGB(80, 220, 120), 16, 1)
	local p = B.part(
		f,
		V(3, 3, 3),
		cf * CFrame.new(0, 2.5, 2),
		{ name = "WayUp", canCollide = false, transparency = 1 }
	)
	p:SetAttribute("LocKey", regionKey)
	p:SetAttribute("ActionKey", "uw.up")
	CollectionService:AddTag(p, "UnderworldExit")
	return p
end

-- builds one region; returns { [roomId] = exit prompt part } and the part count
function W.buildRegion(parent: Instance, region: any): ({ [string]: BasePart }, number)
	local cfg = Config.get("Underworld")
	local folder = Instance.new("Folder")
	folder.Name = "Underworld_" .. region.id
	local y = -region.depth
	-- mouths per room
	local openings: { [string]: { Opening } } = {}
	local tunnels = {}
	for _, t in region.tunnels do
		local tt = U.tunnel(region, t)
		if tt then
			tt.hidden = t.hidden
			table.insert(tunnels, tt)
			for _, end_ in
				{ { room = t.a, p = tt.from, side = tt.sideA }, { room = t.b, p = tt.to, side = tt.sideB } }
			do
				openings[end_.room] = openings[end_.room] or {}
				local along = (end_.side == "x0" or end_.side == "x1")
				local at = if along then end_.p.Z else end_.p.X
				-- the tunnel crosses the side at an angle: the opening along the side is wider than the tunnel
				local cross = math.abs(if along then tt.dir.X else tt.dir.Z)
				local half = (tt.width / 2 + WALL_T) / math.max(cross, 0.35)
				table.insert(openings[end_.room], { side = end_.side, at = at, half = half })
			end
		end
	end
	local exits: { [string]: BasePart } = {}
	for i, room in region.rooms do
		local look = LOOK[room.kind] or Horror.LOOK[room.kind] or LOOK.cave
		local rng = Random.new(#region.id * 131 + i * 17)
		local r = U.rect(region, room)
		local f = Instance.new("Folder")
		f.Name = room.id
		f.Parent = folder
		local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
		local band, drop = 0, 0
		if room.kind == "ravine" then
			band, drop = ravineFloor(f, room, r, y, look)
		else
			B.part(
				f,
				V(room.size[1] + WALL_T * 2, FLOOR_T, room.size[2] + WALL_T * 2),
				CFrame.new(cx, y - FLOOR_T / 2, cz),
				{
					name = "CaveFloor",
					color = look.floor,
					mat = look.fmat,
				}
			)
		end
		B.part(
			f,
			V(room.size[1] + WALL_T * 2, FLOOR_T, room.size[2] + WALL_T * 2),
			CFrame.new(cx, y + room.h + FLOOR_T / 2, cz),
			{ name = "CaveRoof", color = look.wall, mat = look.wmat }
		)
		local mine = openings[room.id] or {}
		for _, s in { "x0", "x1", "z0", "z1" } do
			side(f, r, s, y, y - drop, room.h, look, mine, cfg.tunnelHeight, rng, cfg.wallStep)
		end
		local dress = DRESS[room.kind] or (if region.horror then Horror.dress else nil)
		if dress then
			dress(f, room, r, y, rng, look, region.zone)
		end
		-- zombie and loot markers (on the ledges in a ravine)
		local function floorSpot(): (number, number)
			for _ = 1, 20 do
				local x, z = spot(rng, r, 10)
				if band == 0 or math.abs(z - cz) > band / 2 + 4 then
					return x, z
				end
			end
			return cx, r.z0 + 10
		end
		for _ = 1, room.zombies or 0 do
			local x, z = floorSpot()
			marker(f, "ZombieSpawn", V(x, y + 2, z), region.zone)
		end
		for _ = 1, room.loot or 0 do
			local x, z = floorSpot()
			marker(f, "LootSpawn", V(x, y + 1, z), region.zone, room.lootTable)
		end
		if region.exitRooms and not table.find(region.exitRooms, room.id) then
			continue -- E48: a horror place has one way out
		end
		local at, s = exitSpot(r, mine)
		exits[room.id] = wayUp(f, V(at.X, y, at.Z), s, region.nameKey)
		exits[room.id]:SetAttribute("Room", room.id)
		exits[room.id]:SetAttribute("Region", region.id)
	end
	local tf = Instance.new("Folder")
	tf.Name = "Tunnels"
	tf.Parent = folder
	for _, t in tunnels do
		tunnel(
			tf,
			t,
			cfg.tunnelHeight,
			if region.horror then Horror.LOOK[region.horror.theme] else LOOK.cave,
			region.horror ~= nil
		)
	end
	folder.Parent = parent
	return exits, B.partCount(folder)
end

-- every region; returns region id -> room id -> exit prompt, and the total part count
function W.build(parent: Instance): ({ [string]: { [string]: BasePart } }, number)
	local root = Instance.new("Folder")
	root.Name = "Underworld"
	root.Parent = parent
	local all, total = {}, 0
	for _, region in U.all() do -- E43 regions, E48 horror places
		local exits, n = W.buildRegion(root, region)
		all[region.id] = exits
		total += n
	end
	return all, total
end

return W
