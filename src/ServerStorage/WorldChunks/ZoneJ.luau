--!strict
-- Phase E21: World 8, Military Bunker (north-west, beyond the Dam). A walled base: perimeter wall with a south gate and
-- corner towers, the half-buried Command Bunker under an earth mound, barracks, armory depot, motor pool, radar hut
-- with a dish, a helipad, rows of tank traps before the gate and a firing range. Buildings, outpost, scatter and
-- markers come from Config.ZoneLayouts.J (LayoutBuilder). The bunker's "IronBunker" interact starts General Ironclad.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneJ = {}

-- a "czech hedgehog": three crossed steel beams
local function hedgehog(parent: Instance, cf: CFrame)
	local steel = { name = "TankTrap", color = Palette.Color.DarkSteel, mat = Palette.Mat.Metal }
	B.part(
		parent,
		Vector3.new(0.8, 0.8, 7),
		cf * CFrame.new(0, 2, 0) * CFrame.Angles(math.rad(45), 0, 0),
		steel
	)
	B.part(
		parent,
		Vector3.new(7, 0.8, 0.8),
		cf * CFrame.new(0, 2, 0) * CFrame.Angles(0, 0, math.rad(45)),
		steel
	)
	B.part(
		parent,
		Vector3.new(0.8, 7, 0.8),
		cf * CFrame.new(0, 2, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0),
		steel
	)
end

function ZoneJ.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "J")
	local ex = Config.get("ZoneLayouts").J.extras
	local size = Config.get("Zones").J.size
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local base = Instance.new("Folder")
	base.Name = "Base"
	base.Parent = zone

	-- perimeter wall (concrete with a dark cap), gate gap in the middle of the south side
	local w = ex.wall
	local half = size[1] / 2 - w.inset
	local wallOpts = { name = "BaseWall", color = C.Concrete, mat = M.Concrete }
	local capOpts = { name = "WallCap", color = C.DarkSteel, mat = M.Metal }
	local function wallPiece(x: number, z: number, len: number, alongX: boolean)
		local sz = if alongX then Vector3.new(len, w.height, 3) else Vector3.new(3, w.height, len)
		B.part(base, sz, o * CFrame.new(x, w.height / 2, z), wallOpts)
		local cap = if alongX then Vector3.new(len, 0.8, 4) else Vector3.new(4, 0.8, len)
		B.part(base, cap, o * CFrame.new(x, w.height + 0.4, z), capOpts)
	end
	wallPiece(0, half, half * 2, true)
	wallPiece(-half, 0, half * 2, false)
	wallPiece(half, 0, half * 2, false)
	local side = (half * 2 - w.gate) / 2
	wallPiece(-(w.gate / 2 + side / 2), -half, side, true)
	wallPiece(w.gate / 2 + side / 2, -half, side, true)
	-- gate: two open steel leaves and a boom barrier
	for s = -1, 1, 2 do
		B.part(
			base,
			Vector3.new(1, w.height - 2, w.gate / 2),
			o * CFrame.new(s * (w.gate / 2 + 1), (w.height - 2) / 2, -half - w.gate / 4),
			{
				name = "GateLeaf",
				color = C.Olive,
				mat = M.Metal,
			}
		)
	end
	B.part(
		base,
		Vector3.new(w.gate * 0.45, 0.6, 0.6),
		o * CFrame.new(-w.gate * 0.25, 3.5, -half + 4) * CFrame.Angles(0, 0, math.rad(60)),
		{
			name = "Boom",
			color = C.Red,
			mat = M.Plastic,
		}
	)
	-- corner watchtowers
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		Kits.tower(base, o * CFrame.new(c[1] * (half - 6), 0, c[2] * (half - 6)), 22)
	end

	-- the command bunker's earth mound: a slab with sloped sides, the blast doors facing the building
	local m = ex.bunkerMound
	local earth = { name = "Mound", color = C.DarkOlive, mat = M.Grass }
	local mcf = o * CFrame.new(m.x, 0, m.z)
	B.part(base, Vector3.new(m.w, m.h, m.d), mcf * CFrame.new(0, m.h / 2, 0), earth)
	B.wedge(
		base,
		Vector3.new(m.w, m.h, m.h * 1.6),
		mcf * CFrame.new(0, m.h / 2, -m.d / 2 - m.h * 0.8) * CFrame.Angles(0, math.rad(180), 0),
		earth
	)
	B.wedge(base, Vector3.new(m.w, m.h, m.h * 1.6), mcf * CFrame.new(0, m.h / 2, m.d / 2 + m.h * 0.8), earth)
	B.part(base, Vector3.new(16, 11, 1.5), mcf * CFrame.new(0, 5.5, -m.d / 2 - m.h * 1.6 + 0.5), {
		name = "BlastDoor",
		color = C.Steel,
		mat = M.Metal,
	})
	for vx = -1, 1, 2 do
		B.cylinder(
			base,
			1.4,
			5,
			mcf * CFrame.new(vx * 30, m.h + 2.5, 0),
			{ name = "AirVent", color = C.DarkSteel, mat = M.Metal }
		)
	end

	-- helipad + radar dish on its mast
	for _, h in ex.helipads do
		Kits.helipad(base, o * CFrame.new(h[1], 0, h[2]))
	end
	local r = ex.radarDish
	B.part(
		base,
		Vector3.new(2, r.height, 2),
		o * CFrame.new(r.x, r.height / 2, r.z),
		{ name = "RadarMast", color = C.DarkSteel, mat = M.Metal }
	)
	local dish =
		B.cylinder(base, 7, 1, o * CFrame.new(r.x, r.height + 3, r.z) * CFrame.Angles(math.rad(60), 0, 0), {
			name = "RadarDish",
			color = C.White,
			mat = M.Metal,
		})
	dish:AddTag("Spin")

	-- tank traps before the gate (the road lane through the middle stays open)
	local t = ex.tankTraps
	for row = 0, t.rows - 1 do
		for x = t.from, t.to, t.gap do
			if math.abs(x) > 26 then
				hedgehog(
					base,
					o * CFrame.new(x + row * t.gap / 2, 0, t.z - row * 14) * CFrame.Angles(0, x * 0.1, 0)
				)
			end
		end
	end

	-- firing range: lanes, sandbag firing line and pop-up target boards
	local g = ex.range
	B.part(
		base,
		Vector3.new(g.w, 0.2, 60),
		o * CFrame.new(g.x, 0.1, g.z),
		{ name = "RangeFloor", color = C.Dirt, mat = M.Grass }
	)
	Kits.sandbags(base, o * CFrame.new(g.x, 0, g.z - 28), g.w * 0.8)
	for i = 1, g.targets do
		local x = g.x - g.w / 2 + (i - 0.5) * g.w / g.targets
		B.part(
			base,
			Vector3.new(0.4, 4, 0.4),
			o * CFrame.new(x, 2, g.z + 26),
			{ name = "TargetPost", color = C.Wood, mat = M.Wood }
		)
		B.part(
			base,
			Vector3.new(3, 3.6, 0.3),
			o * CFrame.new(x, 5, g.z + 26),
			{ name = "Target", color = C.White, mat = M.Plastic }
		)
	end
	B.part(
		base,
		Vector3.new(g.w + 10, 8, 3),
		o * CFrame.new(g.x, 4, g.z + 34),
		{ name = "Berm", color = C.DarkOlive, mat = M.Grass }
	)

	-- floodlights at night
	for _, f in { { -half + 20, 0 }, { half - 20, 0 }, { 0, -half + 20 }, { 0, 100 } } do
		Kits.floodlightPost(base, o * CFrame.new(f[1], 0, f[2]))
	end
	return zone
end

return ZoneJ
