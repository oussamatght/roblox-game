--!strict
-- Phase E48: looks and dressing of the 18 horror places (Config/Horror). WorldChunks/Underworld builds the chambers,
-- tunnels and markers; this module says what each theme looks like and fills Entry / Hall / Side / Vault / Den.
-- Props keep clear of the two centre lines of every room (the tunnel mouths are there) and of the middle of the Den
-- (the boss fight). Procedural parts only, no asset ids; deterministic (seeded by the room).
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)

local C, M = Palette.Color, Palette.Mat
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local EM = Enum.Material
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local H = {}

-- room context handed to every piece
type Ctx = {
	f: Instance,
	r: any,
	y: number, -- floor
	h: number,
	cx: number,
	cz: number,
	w: number,
	d: number,
	rng: Random,
	look: any,
	part: string,
}
type Piece = (Ctx, number) -> ()

-- floor / wall colours, light = the theme's lamps, glow = its accent, rough = rock walls
H.LOOK = {
	hospital = {
		floor = rgb(96, 108, 104),
		fmat = EM.CeramicTiles,
		wall = rgb(112, 126, 118),
		wmat = EM.Plaster,
		light = rgb(190, 255, 225),
		glow = rgb(170, 30, 30),
	},
	furnace = {
		floor = rgb(44, 36, 34),
		fmat = EM.DiamondPlate,
		wall = rgb(66, 46, 38),
		wmat = EM.CorrodedMetal,
		light = rgb(255, 120, 40),
		glow = rgb(255, 90, 20),
	},
	forest = {
		floor = rgb(46, 50, 34),
		fmat = EM.LeafyGrass,
		wall = rgb(34, 36, 30),
		wmat = M.Rock,
		light = rgb(120, 150, 220),
		glow = rgb(150, 220, 120),
		rough = true,
	},
	alien = {
		floor = rgb(34, 38, 48),
		fmat = EM.Metal,
		wall = rgb(40, 48, 58),
		wmat = EM.Foil,
		light = rgb(80, 255, 200),
		glow = rgb(60, 255, 170),
	},
	ice = {
		floor = rgb(150, 180, 205),
		fmat = EM.Glacier,
		wall = rgb(120, 155, 185),
		wmat = EM.Ice,
		light = rgb(150, 210, 255),
		glow = rgb(120, 200, 255),
		rough = true,
	},
	drowned = {
		floor = rgb(48, 66, 62),
		fmat = EM.Cobblestone,
		wall = rgb(44, 64, 66),
		wmat = M.Brick,
		light = rgb(70, 190, 200),
		glow = rgb(60, 220, 200),
	},
	nursery = {
		floor = rgb(120, 128, 132),
		fmat = M.Plastic,
		wall = rgb(84, 92, 98),
		wmat = M.Metal,
		light = rgb(150, 255, 120),
		glow = rgb(120, 255, 90),
	},
	trench = {
		floor = rgb(70, 58, 42),
		fmat = EM.Mud,
		wall = rgb(74, 62, 46),
		wmat = EM.WoodPlanks,
		light = rgb(255, 190, 110),
		glow = rgb(170, 200, 90),
	},
	glow = {
		floor = rgb(62, 62, 52),
		fmat = EM.CrackedLava,
		wall = rgb(70, 74, 58),
		wmat = M.Concrete,
		light = rgb(170, 255, 70),
		glow = rgb(160, 255, 50),
	},
	train = {
		floor = rgb(52, 50, 48),
		fmat = M.Concrete,
		wall = rgb(84, 82, 74),
		wmat = EM.CeramicTiles,
		light = rgb(255, 214, 130),
		glow = rgb(255, 60, 40),
	},
	bone = {
		floor = rgb(120, 104, 82),
		fmat = EM.Sandstone,
		wall = rgb(96, 82, 64),
		wmat = EM.Sandstone,
		light = rgb(255, 180, 110),
		glow = rgb(255, 150, 60),
		rough = true,
	},
	harvest = {
		floor = rgb(110, 88, 50),
		fmat = M.Quarry,
		wall = rgb(86, 60, 38),
		wmat = EM.WoodPlanks,
		light = rgb(255, 160, 60),
		glow = rgb(255, 120, 20),
	},
	mirror = {
		floor = rgb(215, 215, 222),
		fmat = EM.Marble,
		wall = rgb(196, 196, 206),
		wmat = M.Plastic,
		light = rgb(230, 225, 255),
		glow = rgb(150, 70, 255),
	},
	angel = {
		floor = rgb(136, 136, 146),
		fmat = EM.Marble,
		wall = rgb(108, 110, 124),
		wmat = EM.Limestone,
		light = rgb(200, 215, 255),
		glow = rgb(255, 225, 150),
	},
	static = {
		floor = rgb(48, 50, 54),
		fmat = EM.DiamondPlate,
		wall = rgb(60, 62, 66),
		wmat = M.Concrete,
		light = rgb(110, 170, 255),
		glow = rgb(90, 160, 255),
	},
	prison = {
		floor = rgb(74, 74, 72),
		fmat = M.Concrete,
		wall = rgb(82, 80, 74),
		wmat = M.Brick,
		light = rgb(255, 230, 170),
		glow = rgb(200, 40, 30),
	},
	wreck = {
		floor = rgb(70, 52, 36),
		fmat = EM.WoodPlanks,
		wall = rgb(52, 48, 42),
		wmat = EM.CorrodedMetal,
		light = rgb(80, 180, 190),
		glow = rgb(90, 230, 190),
	},
	hell = {
		floor = rgb(40, 18, 16),
		fmat = EM.Basalt,
		wall = rgb(58, 20, 18),
		wmat = EM.Basalt,
		light = rgb(255, 60, 30),
		glow = rgb(255, 50, 10),
		rough = true,
	},
} :: { [string]: any }

-- helpers -------------------------------------------------------------------------------------------------------
local function lamp(p: BasePart, color: Color3, range: number, bright: number, flicker: boolean?)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, bright, false
	l.Parent = p
	if flicker then
		CollectionService:AddTag(p, "FlickerLight")
	end
end

local function box(
	c: Ctx,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	ghost: boolean?
): Part
	return B.part(c.f, size, cf, { name = "Horror", color = color, mat = mat, canCollide = not ghost })
end

-- a free floor spot: off both centre lines, away from the walls, and outside the ring of the Den
local function spot(c: Ctx, margin: number): (number, number)
	for _ = 1, 30 do
		local x = c.rng:NextNumber(c.r.x0 + margin, c.r.x1 - margin)
		local z = c.rng:NextNumber(c.r.z0 + margin, c.r.z1 - margin)
		local clear = math.abs(x - c.cx) > 11 and math.abs(z - c.cz) > 11
		if clear and (c.part ~= "Den" or V(x - c.cx, 0, z - c.cz).Magnitude > 44) then
			return x, z
		end
	end
	return c.r.x0 + margin, c.r.z0 + margin
end

local function many(fn: (Ctx, CFrame, number) -> (), margin: number): Piece
	return function(c, n)
		for i = 1, n do
			local x, z = spot(c, margin)
			fn(c, CF(x, c.y, z) * ANG(0, c.rng:NextNumber(0, math.pi * 2), 0), i)
		end
	end
end

-- evenly spaced along both long sides, facing the middle
local function lined(fn: (Ctx, CFrame, number) -> (), inset: number): Piece
	return function(c, n)
		local alongX = c.w >= c.d
		local len = (if alongX then c.w else c.d) - 24
		local half = (if alongX then c.d else c.w) / 2 - inset
		for i = 1, n do
			local a = -len / 2 + len * (i - 0.5) / n
			if math.abs(a) > 11 then
				for _, s in { -1, 1 } do
					local at = if alongX
						then V(c.cx + a, c.y, c.cz + s * half)
						else V(c.cx + s * half, c.y, c.cz + a)
					local to = if alongX then V(at.X, c.y, c.cz) else V(c.cx, c.y, at.Z)
					fn(c, CFrame.lookAt(at, to), i)
				end
			end
		end
	end
end

local function glowBall(c: Ctx, at: Vector3, d: number, color: Color3, range: number, flicker: boolean?)
	local p =
		B.ball(c.f, V(d, d, d), CF(at), { name = "Horror", color = color, mat = M.Neon, canCollide = false })
	lamp(p, color, range, 1.3, flicker)
end

-- pieces --------------------------------------------------------------------------------------------------------
local P: { [string]: Piece } = {}

-- four weak ceiling lamps (two flicker) so a room reads without the player's own light
P.lamps = function(c, n)
	for i = 1, n do
		local a = i / n * math.pi * 2 + 0.78
		local at = V(c.cx + math.cos(a) * c.w * 0.32, c.y + c.h - 3, c.cz + math.sin(a) * c.d * 0.32)
		local p = box(c, V(3, 0.4, 1.2), CF(at), c.look.light, M.Neon, true)
		lamp(p, c.look.light, 34, 0.9, i % 2 == 0)
	end
end
P.candles = many(function(c, cf)
	for i = 0, 3 do
		local at = cf * CF(math.cos(i * 1.7) * 1.1, 0, math.sin(i * 1.7) * 1.1)
		local h = 0.7 + i * 0.35
		B.cylinder(
			c.f,
			0.22,
			h,
			at * CF(0, h / 2, 0),
			{ name = "Horror", color = C.Bone, mat = M.Plastic, canCollide = false }
		)
	end
	glowBall(c, (cf * CF(0, 1.9, 0)).Position, 0.5, rgb(255, 170, 80), 16, true)
end, 8)
P.stains = many(function(c, cf)
	box(
		c,
		V(c.rng:NextNumber(3, 8), 0.06, c.rng:NextNumber(2, 6)),
		cf * CF(0, 0.05 + c.rng:NextNumber(0, 0.05), 0),
		rgb(52, 14, 14),
		EM.Glass,
		true
	)
end, 6)
P.rocks = many(function(c, cf)
	Kits.rock(c.f, cf, c.rng:NextNumber(0.7, 1.9))
end, 8)
P.webs = many(function(c, cf)
	local len = c.rng:NextNumber(5, 12)
	box(c, V(0.12, len, 0.12), CF(cf.X, c.y + c.h - len / 2, cf.Z), rgb(170, 170, 165), M.Fabric, true)
end, 6)
-- a circle of short glowing strokes on the floor, with standing stones around it
P.sigil = function(c, n)
	local rad = if c.part == "Den" then 26 else 12
	local ox, oz = if c.part == "Den" then 0 else c.w * 0.27, if c.part == "Den" then 0 else c.d * 0.27
	for i = 1, n do
		local a = i / n * math.pi * 2
		local at = V(c.cx + ox + math.cos(a) * rad, c.y + 0.08, c.cz + oz + math.sin(a) * rad)
		box(c, V(rad * 0.42, 0.1, 0.5), CF(at) * ANG(0, -a + math.pi / 2, 0), c.look.glow, M.Neon, true)
		if i % 2 == 0 then
			box(
				c,
				V(rad * 0.9, 0.09, 0.3),
				CF(at:Lerp(V(c.cx + ox, at.Y, c.cz + oz), 0.5)) * ANG(0, -a, 0),
				c.look.glow,
				M.Neon,
				true
			)
		end
	end
end
P.eyes = many(function(c, cf)
	-- pairs of dim eyes high in the dark corners (they only glow, nothing is there)
	local at = cf.Position + V(0, c.rng:NextNumber(5, 9), 0)
	for _, s in { -0.45, 0.45 } do
		B.ball(
			c.f,
			V(0.3, 0.3, 0.3),
			CF(at) * cf.Rotation * CF(s, 0, 0),
			{ name = "Eyes", color = rgb(255, 60, 40), mat = M.Neon, canCollide = false }
		)
	end
end, 5)

-- hospital
P.beds = lined(function(c, cf, i)
	Kits.bed(c.f, cf * CF(0, 0, -2))
	if i % 2 == 0 then
		box(c, V(1.6, 0.9, 5), cf * CF(0, 2.6, -2), rgb(205, 205, 198), M.Fabric, true) -- someone under the sheet
	end
end, 8)
P.curtains = many(function(c, cf)
	box(c, V(0.2, 8, 7), cf * CF(0, 5, 0), rgb(150, 172, 160), M.Fabric, true)
	box(c, V(0.2, 0.2, 7.4), cf * CF(0, 9.1, 0), C.Steel, M.Metal, true)
end, 12)
P.surgery = function(c, _n)
	local cf = CF(c.cx, c.y, c.cz + c.d * 0.3)
	box(c, V(3.4, 0.7, 8), cf * CF(0, 3.2, 0), C.Steel, M.Metal)
	box(c, V(1, 3, 1), cf * CF(0, 1.5, 0), C.DarkSteel, M.Metal)
	local ring = B.cylinder(
		c.f,
		2.6,
		0.5,
		cf * CF(0, 12, 0),
		{ name = "Horror", color = rgb(235, 245, 240), mat = M.Neon, canCollide = false }
	)
	lamp(ring, rgb(215, 255, 240), 40, 1.6, true)
	box(c, V(0.4, c.h - 12, 0.4), cf * CF(0, 12 + (c.h - 12) / 2, 0), C.Steel, M.Metal, true)
	for _, s in { -1, 1 } do
		box(c, V(2, 3, 4), cf * CF(s * 6, 1.5, 0), C.Steel, M.Metal)
	end
end
P.morgue = lined(function(c, cf, _i)
	for j = 0, 2 do
		box(c, V(6, 3.2, 3), cf * CF(0, 1.8 + j * 3.4, 3), C.Steel, M.Metal)
		box(c, V(0.4, 0.4, 0.2), cf * CF(0, 1.8 + j * 3.4, 1.4), C.Black, M.Metal, true)
	end
end, 7)
-- furnace / hell
P.lava = function(c, n)
	for i = 1, n do
		local s = if i % 2 == 0 then 1 else -1
		local x = c.cx + s * c.w * (0.3 + 0.08 * math.floor((i - 1) / 2))
		local p = box(
			c,
			V(7, 0.3, c.d * 0.34),
			CF(x, c.y + 0.1, c.cz + (if i > 2 then -1 else 1) * c.d * 0.28),
			c.look.glow,
			EM.CrackedLava,
			true
		)
		p.Color = rgb(255, 80, 20)
		p.Material = M.Neon
		lamp(p, c.look.glow, 38, 1.4)
		box(c, V(8, 0.6, 0.8), p.CFrame * CF(0, 0.2, c.d * 0.17), C.Black, EM.Basalt)
		box(c, V(8, 0.6, 0.8), p.CFrame * CF(0, 0.2, -c.d * 0.17), C.Black, EM.Basalt)
	end
end
P.crucible = many(function(c, cf)
	B.cylinder(
		c.f,
		3.4,
		5,
		cf * CF(0, 4, 0),
		{ name = "Horror", color = rgb(60, 50, 46), mat = EM.CorrodedMetal }
	)
	local top = B.cylinder(
		c.f,
		2.9,
		0.3,
		cf * CF(0, 6.5, 0),
		{ name = "Horror", color = rgb(255, 130, 30), mat = M.Neon, canCollide = false }
	)
	lamp(top, c.look.glow, 30, 1.4)
	for _, s in { -1, 1 } do
		box(c, V(0.4, c.h - 5, 0.4), cf * CF(s * 3.2, 5 + (c.h - 5) / 2, 0), C.Black, M.Metal, true)
	end
end, 14)
P.chains = many(function(c, cf, i)
	local len = c.rng:NextNumber(6, c.h * 0.7)
	box(c, V(0.35, len, 0.35), CF(cf.X, c.y + c.h - len / 2, cf.Z), rgb(70, 62, 56), EM.CorrodedMetal, true)
	if i % 3 == 0 then
		box(c, V(1.4, 1.4, 0.4), CF(cf.X, c.y + c.h - len - 0.5, cf.Z), rgb(90, 80, 70), M.Metal, true)
	end
end, 8)
P.cages = many(function(c, cf)
	local y = c.h * 0.42
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		box(
			c,
			V(0.25, 6, 0.25),
			cf * CF(math.cos(a) * 1.9, y, math.sin(a) * 1.9),
			C.Rust,
			EM.CorrodedMetal,
			true
		)
	end
	for _, dy in { -3, 3 } do
		B.cylinder(
			c.f,
			2.2,
			0.3,
			cf * CF(0, y + dy, 0),
			{ name = "Horror", color = C.Rust, mat = EM.CorrodedMetal, canCollide = false }
		)
	end
	box(c, V(0.3, c.h - y - 3, 0.3), cf * CF(0, y + 3 + (c.h - y - 3) / 2, 0), C.Black, M.Metal, true)
end, 14)
P.spikes = many(function(c, cf)
	for i = 1, 3 do
		local h = c.rng:NextNumber(5, 13)
		B.wedge(
			c.f,
			V(2.2, h, 2.6),
			cf * CF((i - 2) * 2.2, h / 2, c.rng:NextNumber(-1.5, 1.5)) * ANG(0, i * 2, 0),
			{ name = "Horror", color = c.look.wall, mat = EM.Basalt }
		)
	end
end, 9)
P.gate = function(c, _n)
	-- a giant arch on the far wall with a swirling light inside: what the place was built around
	local cf = CF(c.cx, c.y, c.r.z1 - 5)
	if math.abs(c.w - c.d) < 0.1 or c.w < c.d then
		cf = CF(c.r.x1 - 5, c.y, c.cz) * ANG(0, math.pi / 2, 0)
	end
	for _, s in { -1, 1 } do
		box(c, V(5, 28, 5), cf * CF(s * 13, 14, 0), rgb(34, 14, 14), EM.Basalt)
		B.wedge(
			c.f,
			V(4, 9, 8),
			cf * CF(s * 12, 32, 0) * ANG(0, 0, 0),
			{ name = "Horror", color = rgb(34, 14, 14), mat = EM.Basalt }
		)
	end
	box(c, V(31, 5, 5), cf * CF(0, 28, 0), rgb(34, 14, 14), EM.Basalt)
	local veil = box(c, V(21, 26, 0.4), cf * CF(0, 13, 0), c.look.glow, EM.ForceField, true)
	lamp(veil, c.look.glow, 55, 2.2)
	for i = 1, 5 do
		box(
			c,
			V(20 - i * 3.4, 0.4, 0.5),
			cf * CF(0, 13, -0.3) * ANG(0, 0, i * 1.26),
			c.look.glow,
			M.Neon,
			true
		)
	end
end
P.thrones = function(c, _n)
	local cf = CF(c.cx + c.w * 0.3, c.y, c.cz + c.d * 0.36)
	box(c, V(9, 2, 9), cf * CF(0, 1, 0), c.look.wall, c.look.wmat)
	box(c, V(6, 3, 5), cf * CF(0, 3.5, 0), c.look.wall, c.look.wmat)
	box(c, V(7, 14, 1.6), cf * CF(0, 9, 3), c.look.wall, c.look.wmat)
	for i = -2, 2 do
		B.wedge(
			c.f,
			V(1, 5, 1.2),
			cf * CF(i * 1.4, 18 - math.abs(i), 3),
			{ name = "Horror", color = C.Bone, mat = EM.Limestone }
		)
	end
end
-- forest
P.deadTrees = many(function(c, cf)
	local h = c.rng:NextNumber(12, c.h * 0.8)
	B.cylinder(
		c.f,
		0.9,
		h,
		cf * CF(0, h / 2, 0) * ANG(0, 0, c.rng:NextNumber(-0.12, 0.12)),
		{ name = "Horror", color = rgb(50, 44, 38), mat = M.Wood }
	)
	for i = 1, 4 do
		local a = i * 1.7
		local l = c.rng:NextNumber(4, 8)
		B.cylinder(
			c.f,
			0.28,
			l,
			cf
				* CF(math.cos(a) * l * 0.4, h * (0.45 + i * 0.12), math.sin(a) * l * 0.4)
				* ANG(math.sin(a) * 0.9, 0, -math.cos(a) * 0.9),
			{ name = "Horror", color = rgb(50, 44, 38), mat = M.Wood, canCollide = false }
		)
	end
end, 8)
P.effigies = many(function(c, cf)
	-- stick figures hanging from the roots of the ceiling
	local y = c.h * 0.45
	box(c, V(0.15, c.h - y, 0.15), cf * CF(0, y + (c.h - y) / 2, 0), C.Khaki, M.Fabric, true)
	box(c, V(0.3, 3.2, 0.3), cf * CF(0, y - 1.6, 0), C.Wood, M.Wood, true)
	box(c, V(2.4, 0.3, 0.3), cf * CF(0, y - 0.9, 0), C.Wood, M.Wood, true)
	box(c, V(0.3, 1.9, 0.3), cf * CF(-0.5, y - 3.6, 0) * ANG(0, 0, -0.5), C.Wood, M.Wood, true)
	box(c, V(0.3, 1.9, 0.3), cf * CF(0.5, y - 3.6, 0) * ANG(0, 0, 0.5), C.Wood, M.Wood, true)
end, 8)
P.mushrooms = many(function(c, cf, i)
	for k = 0, 2 do
		local s = c.rng:NextNumber(0.6, 1.6)
		local at = cf * CF(k * 1.4 - 1.4, 0, (k % 2) * 1.2)
		B.cylinder(
			c.f,
			0.18 * s,
			s,
			at * CF(0, s / 2, 0),
			{ name = "Horror", color = C.Bone, mat = M.Plastic, canCollide = false }
		)
		B.ball(
			c.f,
			V(s, s * 0.6, s),
			at * CF(0, s, 0),
			{ name = "Horror", color = c.look.glow, mat = M.Neon, canCollide = false }
		)
	end
	if i % 3 == 0 then
		glowBall(c, (cf * CF(0, 1.5, 0)).Position, 0.3, c.look.glow, 18)
	end
end, 6)
P.moon = function(c, _n)
	local p = B.ball(
		c.f,
		V(12, 12, 12),
		CF(c.cx + c.w * 0.28, c.y + c.h - 7, c.cz - c.d * 0.28),
		{ name = "Horror", color = rgb(205, 215, 235), mat = M.Neon, canCollide = false }
	)
	lamp(p, c.look.light, 60, 1.6)
end
-- alien ship
P.ribs = function(c, n)
	for i = 1, n do
		local z = c.r.z0 + c.d * i / (n + 1)
		for _, s in { -1, 1 } do
			local x = c.cx + s * (c.w / 2 - 3)
			if math.abs(z - c.cz) > 12 then
				box(
					c,
					V(3, c.h * 0.75, 2.2),
					CF(x, c.y + c.h * 0.37, z) * ANG(0, 0, s * 0.16),
					c.look.wall:Lerp(C.Black, 0.4),
					c.look.wmat
				)
				box(
					c,
					V(0.4, c.h * 0.6, 0.5),
					CF(x - s * 2, c.y + c.h * 0.36, z) * ANG(0, 0, s * 0.16),
					c.look.glow,
					M.Neon,
					true
				)
			end
		end
	end
end
P.pods = many(function(c, cf, i)
	box(c, V(4.6, 1, 4.6), cf * CF(0, 0.5, 0), C.Black, M.Metal)
	local shell =
		B.ball(c.f, V(4, 8, 4), cf * CF(0, 5, 0), { name = "Horror", color = c.look.glow, mat = EM.Glass })
	shell.Transparency = 0.55
	B.ball(
		c.f,
		V(1.8, 4.6, 1.8),
		cf * CF(0, 4.6, 0),
		{ name = "Horror", color = rgb(60, 70, 72), mat = M.Plastic, canCollide = false }
	)
	if i % 2 == 0 then
		lamp(shell, c.look.glow, 18, 1)
	end
end, 10)
P.consoles = many(function(c, cf)
	box(c, V(6, 3, 2.4), cf * CF(0, 1.5, 0), rgb(30, 34, 42), M.Metal)
	box(c, V(5.4, 0.3, 1.8), cf * CF(0, 3.2, 0) * ANG(0.35, 0, 0), c.look.glow, M.Neon, true)
	for i = -1, 1 do
		box(c, V(1.4, 1.8, 0.1), cf * CF(i * 1.8, 5.4, 0.6), c.look.light, EM.ForceField, true)
	end
end, 12)
P.core = function(c, _n)
	-- a floating core over a pit of light, off the arena
	local at = V(c.cx + c.w * 0.32, c.y, c.cz + c.d * 0.32)
	B.cylinder(c.f, 6, 1, CF(at + V(0, 0.5, 0)), { name = "Horror", color = C.Black, mat = M.Metal })
	glowBall(c, at + V(0, 10, 0), 6, c.look.glow, 50)
	for i = 0, 2 do
		B.cylinder(
			c.f,
			5 - i,
			0.4,
			CF(at + V(0, 5 + i * 5, 0)),
			{ name = "Horror", color = c.look.wall, mat = M.Metal, canCollide = false }
		)
	end
end
-- ice
P.frozen = many(function(c, cf)
	-- a dark figure inside a block of ice
	local h = c.rng:NextNumber(8, 11)
	local ice = box(c, V(5, h, 4), cf * CF(0, h / 2, 0), rgb(165, 210, 240), EM.Glass)
	ice.Transparency = 0.45
	box(c, V(2, 2.6, 1), cf * CF(0, 4.6, 0), rgb(40, 44, 52), M.Fabric, true)
	B.ball(
		c.f,
		V(1.2, 1.3, 1.2),
		cf * CF(0, 6.7, 0),
		{ name = "Horror", color = rgb(120, 140, 160), mat = M.Plastic, canCollide = false }
	)
	box(c, V(1.8, 3, 0.9), cf * CF(0, 1.9, 0), rgb(32, 36, 44), M.Fabric, true)
end, 9)
P.icicles = many(function(c, cf)
	local len = c.rng:NextNumber(5, 14)
	B.wedge(
		c.f,
		V(1.8, len, 1.8),
		CF(cf.X, c.y + c.h - len / 2, cf.Z) * ANG(math.pi, cf.Y, 0),
		{ name = "Horror", color = rgb(190, 225, 245), mat = EM.Ice }
	)
end, 6)
-- drowned chapel / wreck
P.pews = function(c, n)
	for i = 1, n do
		local z = c.r.z0 + 14 + (c.d - 28) * (i - 1) / math.max(1, n - 1)
		if math.abs(z - c.cz) > 11 then
			for _, s in { -1, 1 } do
				local tilt = c.rng:NextNumber(-0.25, 0.25)
				box(
					c,
					V(c.w * 0.26, 1.2, 2.2),
					CF(c.cx + s * c.w * 0.24, c.y + 1.6, z) * ANG(0, tilt, 0),
					rgb(62, 48, 36),
					M.Wood
				)
				box(
					c,
					V(c.w * 0.26, 3, 0.5),
					CF(c.cx + s * c.w * 0.24, c.y + 3, z + 1.2) * ANG(0, tilt, 0),
					rgb(62, 48, 36),
					M.Wood
				)
			end
		end
	end
end
P.water = function(c, _n)
	-- the lake pressing on the roof: a lit, moving-looking ceiling and wet floor
	local top =
		box(c, V(c.w - 4, 0.6, c.d - 4), CF(c.cx, c.y + c.h - 0.6, c.cz), rgb(40, 130, 150), EM.Glass, true)
	top.Transparency = 0.35
	lamp(top, c.look.light, 50, 1.1)
	local wet = box(c, V(c.w - 2, 0.15, c.d - 2), CF(c.cx, c.y + 0.2, c.cz), rgb(26, 70, 76), EM.Glass, true)
	wet.Transparency = 0.5
	for _ = 1, 4 do
		local x, z = spot(c, 8)
		local vent = box(c, V(1, 0.4, 1), CF(x, c.y + 0.2, z), C.Black, M.Rock, true)
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(rgb(170, 235, 245))
		e.Size, e.Rate, e.Lifetime = NumberSequence.new(0.35), 5, NumberRange.new(4, 6)
		e.Speed, e.SpreadAngle = NumberRange.new(4, 6), Vector2.new(8, 8)
		e.Parent = vent
	end
end
P.coral = many(function(c, cf, i)
	local col = if i % 2 == 0 then rgb(170, 70, 80) else rgb(60, 130, 120)
	for k = 1, 3 do
		local h = c.rng:NextNumber(1.5, 5)
		box(
			c,
			V(0.7, h, 0.7),
			cf * CF(k - 2, h / 2, (k % 2) * 0.8) * ANG(0.2 * (k - 2), 0, 0.25 * (k - 2)),
			col,
			EM.Pebble,
			true
		)
	end
end, 6)
P.altar = function(c, _n)
	local cf = CF(c.cx + c.w * 0.33, c.y, c.cz + c.d * 0.33) * ANG(0, 0.78, 0)
	box(c, V(12, 1.2, 8), cf * CF(0, 0.6, 0), c.look.wall, c.look.wmat)
	box(c, V(7, 3, 3), cf * CF(0, 2.7, 0), c.look.floor, EM.Marble)
	for _, s in { -1, 1 } do
		B.cylinder(
			c.f,
			0.35,
			5,
			cf * CF(s * 4.6, 3.7, 0),
			{ name = "Horror", color = C.Amber, mat = M.Metal, canCollide = false }
		)
		glowBall(c, (cf * CF(s * 4.6, 6.6, 0)).Position, 0.7, c.look.light, 18, true)
	end
	box(c, V(10, 14, 0.8), cf * CF(0, 8, 4), c.look.glow, EM.Glass, true).Transparency = 0.35
end
P.hull = function(c, n)
	-- the ship's own frames bending over the room
	for i = 1, n do
		local z = c.r.z0 + c.d * i / (n + 1)
		if math.abs(z - c.cz) > 12 then
			for _, s in { -1, 1 } do
				box(
					c,
					V(1.6, c.h * 0.95, 1.6),
					CF(c.cx + s * (c.w / 2 - 7), c.y + c.h * 0.45, z) * ANG(0, 0, s * 0.3),
					rgb(74, 56, 40),
					M.Wood
				)
			end
			box(c, V(c.w * 0.72, 1.4, 1.4), CF(c.cx, c.y + c.h - 2, z), rgb(74, 56, 40), M.Wood, true)
		end
	end
end
P.cargo = many(function(c, cf, i)
	if i % 3 == 0 then
		Kits.barrel(c.f, cf)
	else
		Kits.crate(c.f, cf * ANG(c.rng:NextNumber(-0.2, 0.2), 0, c.rng:NextNumber(-0.2, 0.2)))
	end
end, 8)
P.anchor = function(c, _n)
	local cf = CF(c.cx - c.w * 0.32, c.y, c.cz - c.d * 0.3) * ANG(0, 0.6, 0.35)
	box(c, V(1.6, 16, 1.6), cf * CF(0, 8, 0), rgb(76, 54, 42), EM.CorrodedMetal)
	box(c, V(11, 1.6, 1.6), cf * CF(0, 2, 0), rgb(76, 54, 42), EM.CorrodedMetal)
	box(c, V(7, 1.2, 1.2), cf * CF(0, 14, 0), rgb(76, 54, 42), EM.CorrodedMetal)
end
-- laboratory
P.vats = lined(function(c, cf, i)
	B.cylinder(c.f, 3, 1.4, cf * CF(0, 0.7, 0), { name = "Horror", color = C.DarkSteel, mat = M.Metal })
	local glass =
		B.cylinder(c.f, 2.6, 9, cf * CF(0, 5.9, 0), { name = "Horror", color = c.look.glow, mat = EM.Glass })
	glass.Transparency = 0.6
	B.cylinder(c.f, 3, 1.4, cf * CF(0, 11, 0), { name = "Horror", color = C.DarkSteel, mat = M.Metal })
	B.ball(
		c.f,
		V(2, 3.4 + (i % 3) * 0.6, 2),
		cf * CF(0, 5.4, 0),
		{ name = "Horror", color = rgb(120, 96, 90), mat = M.Plastic, canCollide = false }
	)
	if i % 2 == 1 then
		lamp(glass, c.look.glow, 20, 1.1)
	end
end, 9)
P.cribs = many(function(c, cf)
	box(c, V(4, 0.4, 2.4), cf * CF(0, 2, 0), C.White, M.Metal)
	for i = -2, 2 do
		for _, s in { -1.1, 1.1 } do
			box(c, V(0.15, 1.8, 0.15), cf * CF(i * 0.9, 3, s), C.White, M.Metal, true)
		end
	end
	B.ball(
		c.f,
		V(1.1, 1.5, 1.1),
		cf * CF(0, 2.9, 0),
		{ name = "Horror", color = c.look.glow, mat = M.Neon, canCollide = false }
	)
end, 9)
-- trench
P.sandbagLines = many(function(c, cf)
	Kits.sandbags(c.f, cf, 12)
end, 14)
P.graves = many(function(c, cf)
	box(
		c,
		V(2, 4.4, 0.7),
		cf * CF(0, 2, 0) * ANG(c.rng:NextNumber(-0.15, 0.15), 0, c.rng:NextNumber(-0.12, 0.12)),
		rgb(96, 98, 92),
		EM.Limestone
	)
	B.ball(
		c.f,
		V(2, 1.1, 5),
		cf * CF(0, 0.1, -3.2),
		{ name = "Horror", color = C.Dirt, mat = M.Quarry, canCollide = false }
	)
end, 8)
P.wire = many(function(c, cf)
	for i = -1, 1 do
		B.cylinder(
			c.f,
			1.3,
			0.2,
			cf * CF(i * 3, 1.3, 0) * ANG(0, 0, math.pi / 2),
			{ name = "Horror", color = C.Rust, mat = EM.CorrodedMetal, canCollide = false }
		).Transparency =
			0.4
		box(c, V(0.4, 3.2, 0.4), cf * CF(i * 3, 1.6, 0) * ANG(0, 0, 0.5), C.Wood, M.Wood, true)
	end
end, 9)
P.coats = many(function(c, cf)
	-- empty coats and masks standing upright
	box(c, V(2.2, 4.2, 1.2), cf * CF(0, 3, 0), rgb(56, 56, 44), M.Fabric)
	B.ball(
		c.f,
		V(1.4, 1.5, 1.4),
		cf * CF(0, 5.9, 0),
		{ name = "Horror", color = rgb(34, 34, 30), mat = M.Plastic, canCollide = false }
	)
	for _, s in { -0.32, 0.32 } do
		B.ball(
			c.f,
			V(0.45, 0.45, 0.45),
			cf * CF(s, 6, -0.6),
			{ name = "Horror", color = c.look.glow, mat = M.Neon, canCollide = false }
		)
	end
end, 8)
-- reactor / electrics
P.drums = many(function(c, cf, i)
	Kits.barrel(c.f, cf)
	if i % 2 == 0 then
		box(c, V(4.5, 0.1, 3.4), cf * CF(1.8, 0.1, 0.8), c.look.glow, M.Neon, true).Transparency = 0.25
	end
	if i % 4 == 0 then
		glowBall(c, (cf * CF(0, 4.2, 0)).Position, 0.4, c.look.glow, 20)
	end
end, 8)
P.rods = function(c, n)
	local at = V(c.cx - c.w * 0.32, c.y, c.cz + c.d * 0.32)
	B.cylinder(c.f, 9, 1.4, CF(at + V(0, 0.7, 0)), { name = "Horror", color = C.Concrete, mat = M.Concrete })
	for i = 1, n do
		local a = i / n * math.pi * 2
		B.cylinder(c.f, 0.6, 10 + (i % 3) * 2, CF(at + V(math.cos(a) * 5, 6, math.sin(a) * 5)), {
			name = "Horror",
			color = if i % 2 == 0 then c.look.glow else C.Steel,
			mat = if i % 2 == 0 then M.Neon else M.Metal,
		})
	end
	glowBall(c, at + V(0, 8, 0), 3, c.look.glow, 50, true)
end
P.coils = many(function(c, cf, i)
	B.cylinder(c.f, 1.6, 9, cf * CF(0, 4.5, 0), { name = "Horror", color = rgb(150, 92, 56), mat = M.Metal })
	for k = 0, 3 do
		B.cylinder(
			c.f,
			2.1,
			0.35,
			cf * CF(0, 1.5 + k * 2, 0),
			{ name = "Horror", color = C.Black, mat = M.Plastic, canCollide = false }
		)
	end
	glowBall(c, (cf * CF(0, 10.2, 0)).Position, 2.2, c.look.glow, 24, i % 2 == 0)
end, 11)
P.cables = many(function(c, cf)
	local len = c.rng:NextNumber(12, 26)
	box(c, V(0.5, 0.4, len), cf * CF(0, 0.3, 0), C.Black, M.Plastic, true)
	box(c, V(3, 6, 1.6), cf * CF(0, 3, len / 2), C.DarkSteel, M.Metal)
	box(c, V(0.6, 0.6, 0.2), cf * CF(0.6, 4.4, len / 2 - 0.9), c.look.glow, M.Neon, true)
end, 15)
-- metro
P.rails = function(c, _n)
	for _, s in { -1, 1 } do
		local x = c.cx + s * c.w * 0.3
		for _, o in { -2, 2 } do
			box(c, V(0.4, 0.4, c.d - 6), CF(x + o, c.y + 0.4, c.cz), C.Steel, M.Metal, true)
		end
		for i = 0, 7 do
			box(c, V(7, 0.25, 1), CF(x, c.y + 0.12, c.r.z0 + 6 + i * (c.d - 12) / 7), C.Wood, M.Wood, true)
		end
	end
end
P.carriage = function(c, n)
	for i = 1, n do
		local s = if i % 2 == 0 then 1 else -1
		local z = c.cz + (if i > 2 then -1 else 1) * c.d * 0.29
		local cf = CF(c.cx + s * c.w * 0.3, c.y, z)
		local col = rgb(96, 40, 36)
		local len = c.d * 0.3
		box(c, V(9, 0.8, len), cf * CF(0, 2.2, 0), C.DarkSteel, M.Metal)
		box(c, V(9, 0.7, len), cf * CF(0, 11.4, 0), col, EM.CorrodedMetal)
		for _, w in { -1, 1 } do
			box(c, V(0.5, 3.4, len), cf * CF(w * 4.4, 4.2, 0), col, EM.CorrodedMetal)
			box(c, V(0.3, 3.4, len), cf * CF(w * 4.4, 7.6, 0), rgb(255, 220, 140), EM.Glass, true).Transparency =
				0.5
			box(c, V(0.5, 2, len), cf * CF(w * 4.4, 10.2, 0), col, EM.CorrodedMetal)
		end
		local inside = box(c, V(0.6, 0.3, len * 0.7), cf * CF(0, 10.8, 0), c.look.light, M.Neon, true)
		lamp(inside, c.look.light, 26, 1.1, true)
	end
end
P.benches = lined(function(c, cf, _i)
	Kits.bench(c.f, cf * CF(0, 0, -1))
end, 8)
-- bones
P.ribcage = function(c, n)
	local cf = CF(c.cx, c.y, c.cz) * (if c.w >= c.d then ANG(0, math.pi / 2, 0) else CFrame.identity)
	local len = math.max(c.w, c.d) * 0.8
	for i = 1, n do
		local z = -len / 2 + len * (i - 0.5) / n
		if math.abs(z) > 12 then
			for _, s in { -1, 1 } do
				local reach = math.min(c.w, c.d) * 0.36
				box(
					c,
					V(2, c.h * 0.62, 2),
					cf * CF(s * reach, c.h * 0.3, z) * ANG(0, 0, s * 0.12),
					C.Bone,
					EM.Limestone
				)
				box(
					c,
					V(reach * 0.95, 1.7, 1.7),
					cf * CF(s * reach * 0.56, c.h * 0.72, z) * ANG(0, 0, -s * 0.55),
					C.Bone,
					EM.Limestone,
					true
				)
			end
		end
	end
	box(c, V(2.6, 2.6, len), cf * CF(0, c.h * 0.86, 0), C.Bone, EM.Limestone, true)
end
P.skulls = many(function(c, cf)
	for i = 1, 4 do
		local at = cf * CF(c.rng:NextNumber(-2, 2), if i == 4 then 1.7 else 0.7, c.rng:NextNumber(-1.6, 1.6))
		B.ball(
			c.f,
			V(1.5, 1.6, 1.8),
			at,
			{ name = "Horror", color = C.Bone, mat = M.Plastic, canCollide = false }
		)
		for _, s in { -0.3, 0.3 } do
			B.ball(
				c.f,
				V(0.45, 0.45, 0.45),
				at * CF(s, 0.1, -0.75),
				{ name = "Horror", color = C.Black, mat = M.Plastic, canCollide = false }
			)
		end
	end
end, 7)
-- harvest
P.corn = many(function(c, cf)
	for i = -2, 2 do
		local h = c.rng:NextNumber(7, 9)
		box(c, V(0.3, h, 0.3), cf * CF(i * 1.5, h / 2, 0), rgb(150, 140, 70), M.Grass, true)
		B.wedge(
			c.f,
			V(0.2, 2.2, 3),
			cf * CF(i * 1.5, h * 0.6, 0.6),
			{ name = "Horror", color = rgb(130, 130, 60), mat = M.Grass }
		).CanCollide =
			false
	end
end, 7)
P.scarecrows = many(function(c, cf)
	box(c, V(0.6, 9, 0.6), cf * CF(0, 4.5, 0), C.Wood, M.Wood)
	box(c, V(7, 0.5, 0.5), cf * CF(0, 6.6, 0), C.Wood, M.Wood, true)
	box(c, V(2.4, 3.2, 1.3), cf * CF(0, 5.6, -0.2), rgb(88, 58, 40), M.Fabric, true)
	B.ball(
		c.f,
		V(1.7, 1.9, 1.7),
		cf * CF(0, 8.3, -0.2),
		{ name = "Horror", color = rgb(176, 148, 100), mat = M.Fabric, canCollide = false }
	)
	for _, s in { -0.35, 0.35 } do
		B.ball(
			c.f,
			V(0.35, 0.35, 0.35),
			cf * CF(s, 8.5, -1),
			{ name = "Horror", color = c.look.glow, mat = M.Neon, canCollide = false }
		)
	end
	B.cylinder(
		c.f,
		1.7,
		0.3,
		cf * CF(0, 9.3, -0.2),
		{ name = "Horror", color = rgb(150, 122, 62), mat = M.Fabric, canCollide = false }
	)
end, 8)
P.hay = many(function(c, cf)
	B.cylinder(
		c.f,
		2.6,
		4.4,
		cf * CF(0, 2.6, 0) * ANG(0, 0, math.pi / 2),
		{ name = "Horror", color = rgb(186, 156, 82), mat = M.Grass }
	)
end, 9)
P.pumpkins = many(function(c, cf, i)
	local s = c.rng:NextNumber(1.4, 3)
	local p = B.ball(
		c.f,
		V(s, s * 0.8, s),
		cf * CF(0, s * 0.38, 0),
		{ name = "Horror", color = rgb(214, 104, 26), mat = M.Plastic }
	)
	if i % 2 == 0 then
		for _, x in { -0.2, 0.2 } do
			box(
				c,
				V(s * 0.18, s * 0.18, 0.2),
				cf * CF(x * s, s * 0.5, -s * 0.46),
				rgb(255, 200, 60),
				M.Neon,
				true
			)
		end
		lamp(p, c.look.light, 16, 1, true)
	end
end, 7)
-- mirror ward / statues
P.mirrors = many(function(c, cf)
	box(c, V(6, 11, 0.5), cf * CF(0, 5.5, 0), rgb(50, 46, 60), M.Metal)
	local g = box(c, V(5.2, 10.2, 0.2), cf * CF(0, 5.5, -0.3), rgb(200, 205, 225), EM.Glass, true)
	g.Reflectance = 0.85
end, 11)
P.mannequins = many(function(c, cf, i)
	local col = rgb(228, 226, 230)
	box(c, V(1.8, 2.4, 0.9), cf * CF(0, 4.2, 0), col, M.Plastic)
	B.ball(
		c.f,
		V(1.1, 1.4, 1.1),
		cf * CF(0, 6.2, 0),
		{ name = "Horror", color = col, mat = M.Plastic, canCollide = false }
	)
	for _, s in { -1, 1 } do
		box(c, V(0.6, 3, 0.6), cf * CF(s * 0.5, 1.5, 0), col, M.Plastic, true)
		box(
			c,
			V(0.5, 2.8, 0.5),
			cf
				* CF(s * 1.3, 4.3, if i % 2 == 0 then -0.9 else 0)
				* ANG(if i % 2 == 0 then 1.2 else 0, 0, s * 0.12),
			col,
			M.Plastic,
			true
		)
	end
end, 8)
P.statues = many(function(c, cf, i)
	local col = rgb(150, 150, 158)
	box(c, V(4, 3, 4), cf * CF(0, 1.5, 0), col, EM.Limestone)
	box(c, V(2.4, 5, 1.6), cf * CF(0, 5.5, 0), col, EM.Marble)
	if i % 3 ~= 0 then
		B.ball(
			c.f,
			V(1.7, 1.9, 1.7),
			cf * CF(0, 8.8, 0),
			{ name = "Horror", color = col, mat = EM.Marble, canCollide = false }
		)
	end
	for _, s in { -1, 1 } do
		if i % 2 == 0 or s == 1 then
			B.wedge(
				c.f,
				V(0.6, 7, 4.4),
				cf * CF(s * 2.2, 7.4, 1.6) * ANG(0.35, s * 0.6, 0),
				{ name = "Horror", color = col, mat = EM.Marble }
			)
		end
	end
end, 9)
P.columns = lined(function(c, cf, i)
	local h = if i % 3 == 0 then c.h * 0.45 else c.h
	B.cylinder(
		c.f,
		2,
		h,
		cf * CF(0, h / 2, 0),
		{ name = "Horror", color = c.look.wall:Lerp(C.White, 0.12), mat = c.look.wmat }
	)
	box(c, V(5.2, 1.2, 5.2), cf * CF(0, 0.6, 0), c.look.wall, c.look.wmat)
end, 14)
P.feathers = many(function(c, cf)
	B.wedge(
		c.f,
		V(0.8, 0.2, 3),
		cf * CF(0, 0.15, 0),
		{ name = "Horror", color = rgb(226, 226, 232), mat = M.Fabric }
	).CanCollide =
		false
end, 5)
-- prison
P.cells = lined(function(c, cf, _i)
	for k = -3, 3 do
		box(c, V(0.3, 10, 0.3), cf * CF(k * 1.4, 5, -4), C.DarkSteel, M.Metal)
	end
	box(c, V(10, 0.5, 0.5), cf * CF(0, 10, -4), C.DarkSteel, M.Metal, true)
	for _, s in { -1, 1 } do
		box(c, V(0.6, 10, 9), cf * CF(s * 5, 5, 0.4), c.look.wall, c.look.wmat)
	end
	box(c, V(3, 0.6, 6), cf * CF(-2.6, 2, 1), C.Steel, M.Metal, true)
end, 6)
P.gallows = many(function(c, cf)
	box(c, V(9, 1.2, 9), cf * CF(0, 2, 0), C.Wood, M.Wood)
	box(c, V(1, 14, 1), cf * CF(-3.6, 9, 0), C.Wood, M.Wood)
	box(c, V(8, 1, 1), cf * CF(0, 15.6, 0), C.Wood, M.Wood, true)
	box(c, V(0.2, 5, 0.2), cf * CF(2.4, 12.8, 0), C.Khaki, M.Fabric, true)
end, 14)

-- recipes: theme -> room part -> { piece, count, piece, count, ... } --------------------------------------------
local ANY = { "lamps", 3, "stains", 4, "webs", 5 }
local RECIPE: { [string]: { [string]: { any } } } = {
	hospital = {
		Entry = { "beds", 2, "candles", 1 },
		Hall = { "beds", 7, "curtains", 8, "eyes", 2 },
		Side = { "morgue", 5, "candles", 2 },
		Den = { "surgery", 1, "curtains", 8, "morgue", 7, "sigil", 12 },
	},
	furnace = {
		Entry = { "chains", 5, "drums", 2 },
		Hall = { "lava", 4, "crucible", 3, "chains", 14 },
		Side = { "cages", 3, "chains", 6, "candles", 2 },
		Den = { "crucible", 4, "lava", 4, "chains", 14, "sigil", 12 },
	},
	forest = {
		Entry = { "deadTrees", 3, "mushrooms", 3 },
		Hall = { "deadTrees", 13, "effigies", 7, "moon", 1, "mushrooms", 6, "eyes", 5 },
		Side = { "deadTrees", 5, "graves", 4, "mushrooms", 5 },
		Den = { "deadTrees", 9, "effigies", 8, "sigil", 12, "moon", 1, "candles", 3 },
	},
	alien = {
		Entry = { "ribs", 2, "consoles", 1 },
		Hall = { "ribs", 6, "pods", 7, "consoles", 3 },
		Side = { "pods", 5, "consoles", 2 },
		Den = { "ribs", 7, "core", 1, "pods", 5, "sigil", 12 },
	},
	ice = {
		Entry = { "icicles", 5, "frozen", 1 },
		Hall = { "frozen", 9, "icicles", 14, "candles", 2 },
		Side = { "frozen", 4, "graves", 3, "icicles", 5 },
		Den = { "frozen", 8, "thrones", 1, "icicles", 12, "sigil", 12 },
	},
	drowned = {
		Entry = { "coral", 4, "water", 1 },
		Hall = { "pews", 6, "columns", 4, "coral", 9, "water", 1 },
		Side = { "graves", 5, "coral", 5, "water", 1 },
		Den = { "altar", 1, "columns", 5, "coral", 10, "water", 1, "sigil", 12 },
	},
	nursery = {
		Entry = { "consoles", 2, "cribs", 1 },
		Hall = { "vats", 7, "cribs", 5, "cables", 2 },
		Side = { "cribs", 6, "consoles", 2 },
		Den = { "vats", 7, "core", 1, "cables", 3, "sigil", 12 },
	},
	trench = {
		Entry = { "sandbagLines", 2, "coats", 1 },
		Hall = { "sandbagLines", 6, "wire", 6, "coats", 6 },
		Side = { "graves", 8, "coats", 2, "candles", 2 },
		Den = { "sandbagLines", 5, "coats", 9, "wire", 5, "candles", 3, "sigil", 12 },
	},
	glow = {
		Entry = { "drums", 4 },
		Hall = { "drums", 12, "cables", 4, "rods", 9 },
		Side = { "drums", 6, "coats", 2, "consoles", 1 },
		Den = { "rods", 12, "drums", 9, "cables", 3, "sigil", 12 },
	},
	train = {
		Entry = { "benches", 2 },
		Hall = { "rails", 1, "carriage", 4, "benches", 3, "mannequins", 4 },
		Side = { "benches", 3, "mannequins", 5, "candles", 2 },
		Den = { "rails", 1, "carriage", 2, "mannequins", 5, "columns", 5, "sigil", 12 },
	},
	bone = {
		Entry = { "skulls", 3 },
		Hall = { "ribcage", 7, "skulls", 7, "rocks", 6 },
		Side = { "skulls", 7, "candles", 3, "rocks", 3 },
		Den = { "ribcage", 9, "skulls", 8, "sigil", 12, "candles", 3 },
	},
	harvest = {
		Entry = { "hay", 2, "pumpkins", 2 },
		Hall = { "corn", 16, "scarecrows", 5, "pumpkins", 5 },
		Side = { "hay", 4, "pumpkins", 5, "effigies", 3 },
		Den = { "corn", 9, "scarecrows", 7, "hay", 4, "pumpkins", 6, "sigil", 12 },
	},
	mirror = {
		Entry = { "mirrors", 2, "mannequins", 1 },
		Hall = { "mirrors", 9, "mannequins", 9 },
		Side = { "mannequins", 9, "beds", 2 },
		Den = { "mirrors", 9, "mannequins", 8, "sigil", 12 },
	},
	angel = {
		Entry = { "feathers", 5, "statues", 1 },
		Hall = { "columns", 5, "statues", 6, "feathers", 9 },
		Side = { "statues", 3, "candles", 4, "feathers", 4 },
		Den = { "columns", 6, "statues", 7, "altar", 1, "feathers", 8, "sigil", 12 },
	},
	static = {
		Entry = { "cables", 2 },
		Hall = { "coils", 7, "cables", 6, "consoles", 3 },
		Side = { "coils", 2, "consoles", 3, "cables", 2 },
		Den = { "coils", 9, "cables", 5, "core", 1, "sigil", 12 },
	},
	prison = {
		Entry = { "chains", 4 },
		Hall = { "cells", 9, "chains", 8, "eyes", 5 },
		Side = { "cages", 3, "chains", 6, "candles", 2 },
		Den = { "cells", 7, "gallows", 3, "chains", 10, "sigil", 12 },
	},
	wreck = {
		Entry = { "cargo", 4, "water", 1 },
		Hall = { "hull", 7, "cargo", 12, "coral", 7, "water", 1 },
		Side = { "cargo", 7, "skulls", 2, "coral", 4 },
		Den = { "hull", 8, "anchor", 1, "cargo", 8, "coral", 8, "water", 1, "sigil", 12 },
	},
	hell = {
		Entry = { "spikes", 3, "skulls", 2 },
		Hall = { "lava", 4, "spikes", 8, "chains", 10, "skulls", 4 },
		Side = { "cages", 4, "skulls", 5, "candles", 3 },
		Den = { "gate", 1, "thrones", 1, "lava", 4, "spikes", 7, "chains", 8, "sigil", 12 },
	},
}
local VAULT = { "cargo", 5, "candles", 3, "skulls", 1 }
H.RECIPE = RECIPE

-- broken inner walls: blind corners to be hunted around. They stand on a grid of cells, never in the middle lane
-- (door to door) and never near a wall, so every item and door stays reachable; a third of them has a doorway
local function maze(c: Ctx)
	local cell, lane = 28, 13
	for gx = -math.floor(c.w / 2 / cell), math.floor(c.w / 2 / cell) do
		for gz = -math.floor(c.d / 2 / cell), math.floor(c.d / 2 / cell) do
			local x, z = (gx + 0.5) * cell, (gz + 0.5) * cell
			local clear = math.abs(x) > lane
				and math.abs(z) > lane
				and math.abs(x) < c.w / 2 - 16
				and math.abs(z) < c.d / 2 - 16
			if clear and c.rng:NextNumber() < 0.72 then
				local along = c.rng:NextNumber() < 0.5
				local len, tall = c.rng:NextNumber(14, 20), c.rng:NextNumber(9, 15)
				local base = CFrame.new(c.cx + x, c.y, c.cz + z)
					* CFrame.Angles(
						0,
						(if along then 0 else math.pi / 2) + math.rad(c.rng:NextNumber(-7, 7)),
						0
					)
				local function slab(w: number, h: number, at: CFrame)
					local p = box(c, Vector3.new(w, h, 1.4), base * at, c.look.wall, c.look.wmat)
					p.CanCollide, p.CanQuery = true, true
				end
				if c.rng:NextNumber() < 0.34 then
					slab(len * 0.32, tall, CFrame.new(-len * 0.34, tall / 2, 0))
					slab(len * 0.32, tall * 0.8, CFrame.new(len * 0.34, tall * 0.4, 0))
					slab(len, 1.6, CFrame.new(0, tall * 0.8 + 0.8, 0) * CFrame.Angles(0, 0, math.rad(3)))
				else
					slab(len * 0.6, tall, CFrame.new(-len * 0.2, tall / 2, 0))
					slab(len * 0.4, tall * 0.55, CFrame.new(len * 0.3, tall * 0.275, 0))
				end
			end
		end
	end
end

function H.dress(f: Instance, room: any, r: any, y: number, rng: Random, look: any, _zone: string)
	local c: Ctx = {
		f = f,
		r = r,
		y = y,
		h = room.h,
		cx = (r.x0 + r.x1) / 2,
		cz = (r.z0 + r.z1) / 2,
		w = r.x1 - r.x0,
		d = r.z1 - r.z0,
		rng = rng,
		look = look,
		part = room.part,
	}
	local function run(list: { any })
		for i = 1, #list, 2 do
			P[list[i]](c, list[i + 1])
		end
	end
	if room.part == "Hall" or room.part == "Den" then
		maze(c)
	end
	run(ANY)
	run(if room.part == "Vault" then VAULT else RECIPE[room.kind][room.part])
end

return H
