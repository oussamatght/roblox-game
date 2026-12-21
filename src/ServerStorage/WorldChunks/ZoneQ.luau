--!strict
-- Phase E28: World 16, Blackgate Penitentiary (sixth row, west). A high concrete outer wall with razor wire and a
-- south gate, guard towers along it, searchlights, a caged exercise yard with isolation cages (world 16's "cages"),
-- painted yard lines and a burnt-out prison bus at the gate. Buildings, outpost, scatter and markers come from
-- Config.ZoneLayouts.Q (LayoutBuilder). Cell block A's "CellLockdown" is the prison_riot objective; the solitary
-- block's "SolitaryGate" starts Warden Zero.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneQ = {}

function ZoneQ.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "Q")
	local ex = Config.get("ZoneLayouts").Q.extras
	local size = Config.get("Zones").Q.size
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local f = Instance.new("Folder")
	f.Name = "Prison"
	f.Parent = zone
	local wallMat = { name = "PrisonWall", color = C.Concrete:Lerp(C.Bone, 0.2), mat = M.Concrete }
	local wire = { name = "RazorWire", color = C.Steel, mat = M.Metal, canCollide = false }

	-- outer wall: four sides of segments, a gate gap on the south side (towards the road), razor wire on top and a
	-- guard tower at the corners and every few segments
	local w = ex.wall
	local hx, hz = size[1] / 2 - w.inset, size[2] / 2 - w.inset
	local seg = 40
	-- runs of wall: the south side is split round the gate (centred on x = 0, towards the road)
	local runs = {
		{ Vector3.new(-hx, 0, -hz), Vector3.new(-w.gate / 2, 0, -hz) },
		{ Vector3.new(w.gate / 2, 0, -hz), Vector3.new(hx, 0, -hz) },
		{ Vector3.new(hx, 0, -hz), Vector3.new(hx, 0, hz) },
		{ Vector3.new(hx, 0, hz), Vector3.new(-hx, 0, hz) },
		{ Vector3.new(-hx, 0, hz), Vector3.new(-hx, 0, -hz) },
	}
	for _, run in runs do
		local a, b = run[1], run[2]
		local len = (b - a).Magnitude
		local dir = (b - a).Unit
		local n = math.ceil(len / seg)
		for k = 0, n - 1 do
			local p0 = a + dir * (k * len / n)
			local p1 = a + dir * ((k + 1) * len / n)
			local mid = (p0 + p1) / 2
			local cf = o * CFrame.lookAt(mid, p1)
			local l = len / n
			B.part(f, Vector3.new(w.thick, w.height, l), cf * CFrame.new(0, w.height / 2, 0), wallMat)
			B.cylinder(
				f,
				0.6,
				l,
				cf * CFrame.new(0, w.height + 0.8, 0) * CFrame.Angles(math.rad(90), 0, 0),
				wire
			)
		end
	end
	-- guard towers at the four corners and the middle of the side walls
	for _, t in { { -hx, -hz }, { hx, -hz }, { hx, hz }, { -hx, hz }, { -hx, 0 }, { hx, 0 }, { 0, hz } } do
		Kits.tower(f, o * CFrame.new(t[1], 0, t[2]), w.height + 8)
	end
	-- gate: two pillars, a sliding gate left half-open, a booth
	for sx = -1, 1, 2 do
		B.part(
			f,
			Vector3.new(5, w.height + 3, 5),
			o * CFrame.new(sx * (w.gate / 2 + 2.5), (w.height + 3) / 2, -hz),
			{ name = "GatePillar", color = C.DarkSteel, mat = M.Concrete }
		)
	end
	B.part(
		f,
		Vector3.new(w.gate / 2, w.height - 2, 0.6),
		o * CFrame.new(-w.gate / 4 - 6, (w.height - 2) / 2, -hz - 2),
		{ name = "SlidingGate", color = C.Steel, mat = Enum.Material.DiamondPlate }
	)
	B.part(
		f,
		Vector3.new(6, 7, 6),
		o * CFrame.new(w.gate / 2 + 9, 3.5, -hz + 8),
		{ name = "GateBooth", color = C.White, mat = M.Concrete }
	)

	-- exercise yard: painted court, chain-link cage round it, isolation cages inside
	local y = ex.yard
	local yc = o * CFrame.new(y.x, 0, y.z)
	B.part(
		f,
		Vector3.new(y.w, 0.2, y.d),
		yc * CFrame.new(0, 0.1, 0),
		{ name = "YardCourt", color = C.Asphalt, mat = M.Asphalt }
	)
	for _, line in { { 0, 0, 0.5, y.d - 6 }, { 0, -y.d / 4, y.w - 6, 0.5 }, { 0, y.d / 4, y.w - 6, 0.5 } } do
		B.part(
			f,
			Vector3.new(line[3], 0.05, line[4]),
			yc * CFrame.new(line[1], 0.22, line[2]),
			{ name = "YardLine", color = C.Amber, mat = M.Plastic, canCollide = false }
		)
	end
	for side = -1, 1, 2 do
		-- the side fences stop short of the corners: four ways in
		Kits.fence(f, yc * CFrame.new(0, 0, side * y.d / 2), y.w)
		Kits.fence(f, yc * CFrame.new(side * y.w / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), y.d - 14)
	end
	for _, c in ex.cages do
		local cf = o * CFrame.new(c[1], 0, c[2])
		B.part(f, Vector3.new(7, 0.3, 7), cf * CFrame.new(0, 0.3, 0), { color = C.DarkSteel, mat = M.Metal })
		B.part(f, Vector3.new(7, 0.3, 7), cf * CFrame.new(0, 8.2, 0), { color = C.DarkSteel, mat = M.Metal })
		for bx = -3, 3, 1.5 do
			for _, bz in { -3.3, 3.3 } do
				B.part(
					f,
					Vector3.new(0.25, 8, 0.25),
					cf * CFrame.new(bx, 4.2, bz),
					{ name = "CageBar", color = C.Steel, mat = M.Metal }
				)
				B.part(
					f,
					Vector3.new(0.25, 8, 0.25),
					cf * CFrame.new(bz, 4.2, bx),
					{ name = "CageBar", color = C.Steel, mat = M.Metal }
				)
			end
		end
	end

	-- searchlights on posts, swinging is done by nobody: they light the yard at night (NightLight tag)
	for _, s in ex.searchlights do
		Kits.floodlightPost(f, o * CFrame.new(s[1], 0, s[2]) * CFrame.Angles(0, math.atan2(-s[1], -s[2]), 0))
	end

	-- the prison bus that never left: a long burnt wreck by the gate
	local bus = o * CFrame.new(60, 0, -hz + 30) * CFrame.Angles(0, math.rad(8), 0)
	B.part(
		f,
		Vector3.new(9, 8, 30),
		bus * CFrame.new(0, 5, 0),
		{ name = "PrisonBus", color = C.Black:Lerp(C.Amber, 0.15), mat = Enum.Material.CorrodedMetal }
	)
	for _, wz in { -10, 10 } do
		for sx = -1, 1, 2 do
			B.cylinder(
				f,
				1.6,
				1.2,
				bus * CFrame.new(sx * 4.6, 1.6, wz) * CFrame.Angles(0, 0, math.rad(90)),
				{ color = C.Black, mat = M.Plastic }
			)
		end
	end

	for _, s in ex.signs do
		Kits.sign(
			f,
			o * CFrame.new(s[1], 0, s[2]) * CFrame.Angles(0, math.atan2(-s[1], -s[2]), 0),
			"poi.prisonsign"
		)
	end
	return zone
end

return ZoneQ
