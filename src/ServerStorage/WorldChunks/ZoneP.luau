--!strict
-- Phase E28: World 15, Ironvale Power Plant (far north, middle of the fifth row). Two hyperbolic cooling towers with
-- steam, twin red-and-white chimneys, a transformer yard where sparks arc between the insulators (world 15's "arcs"),
-- lattice pylons carrying lines off to the west, and a raised coal conveyor into the turbine hall. Buildings,
-- outpost, scatter and markers come from Config.ZoneLayouts.P (LayoutBuilder). The turbine hall's "DynamoCore" starts
-- The Dynamo; the control building's "GridBreakers" is the plant_grid objective.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneP = {}

local ARC = Color3.fromRGB(150, 200, 255) -- world 15's electric glow

local function beam(parent: Instance, a: Vector3, b: Vector3, thick: number, o: any)
	local len = (b - a).Magnitude
	return B.part(parent, Vector3.new(thick, thick, len), CFrame.lookAt((a + b) / 2, b), o)
end

function ZoneP.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "P")
	local ex = Config.get("ZoneLayouts").P.extras
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local f = Instance.new("Folder")
	f.Name = "PowerPlant"
	f.Parent = zone
	local steel = { color = C.Steel, mat = M.Metal }
	local concrete = { color = C.Concrete:Lerp(C.White, 0.25), mat = M.Concrete }

	-- cooling towers: stacked rings narrowing to a waist at 70% height then flaring out (hyperboloid look), a dark
	-- rim and a slow plume of steam from the top
	for _, t in ex.coolingTowers do
		local x, z, r, h = t[1], t[2], t[3], t[4]
		local rings = 9
		for i = 0, rings - 1 do
			local y0 = i * h / rings
			local k = (i + 0.5) / rings
			local waist = 1
				- 0.32 * math.sin(math.min(k / 0.7, 1) * math.pi / 2)
				+ (k > 0.7 and (k - 0.7) * 0.5 or 0)
			B.cylinder(f, r * waist, h / rings + 0.2, o * CFrame.new(x, y0 + h / rings / 2, z), concrete)
		end
		B.cylinder(
			f,
			r * 0.85,
			1.2,
			o * CFrame.new(x, h + 0.6, z),
			{ name = "TowerRim", color = C.DarkSteel, mat = M.Concrete }
		)
		local top = B.part(
			f,
			Vector3.new(2, 2, 2),
			o * CFrame.new(x, h + 2, z),
			{ name = "SteamVent", transparency = 1, canCollide = false }
		)
		local steam = Instance.new("ParticleEmitter")
		steam.Color = ColorSequence.new(Color3.fromRGB(235, 238, 242))
		steam.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, r * 0.4), NumberSequenceKeypoint.new(1, r) })
		steam.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
		steam.Lifetime = NumberRange.new(6, 9)
		steam.Rate = 3
		steam.Speed = NumberRange.new(5, 8)
		steam.SpreadAngle = Vector2.new(12, 12)
		steam.EmissionDirection = Enum.NormalId.Top
		steam.Parent = top
	end

	-- chimneys: red and white bands, an aircraft warning light on top
	for _, c in ex.chimneys do
		local x, z, r, h = c[1], c[2], c[3], c[4]
		local bands = 7
		for i = 0, bands - 1 do
			B.cylinder(
				f,
				r,
				h / bands,
				o * CFrame.new(x, (i + 0.5) * h / bands, z),
				{ color = (i % 2 == 0) and C.White or C.Red, mat = M.Concrete }
			)
		end
		local lamp = B.ball(
			f,
			Vector3.new(1.2, 1.2, 1.2),
			o * CFrame.new(x, h + 0.6, z),
			{ name = "WarningLight", color = C.Red, mat = M.Neon, canCollide = false }
		)
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness = C.Red, 18, 1.5
		l.Parent = lamp
	end

	-- transformer yard: a fenced gravel pad, rows of transformers with ceramic insulators, live arcs between them
	local y = ex.yard
	local yc = o * CFrame.new(y.x, 0, y.z)
	B.part(f, Vector3.new(y.w, 0.3, y.d), yc * CFrame.new(0, 0.1, 0), { color = C.Gravel, mat = M.Gravel })
	for side = -1, 1, 2 do
		Kits.fence(f, yc * CFrame.new(0, 0, side * y.d / 2), y.w)
		Kits.fence(f, yc * CFrame.new(side * y.w / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), y.d)
	end
	local sx, sz = y.w / (y.cols + 1), y.d / (y.rows + 1)
	local tops: { Vector3 } = {}
	for r = 1, y.rows do
		for c = 1, y.cols do
			local lx, lz = -y.w / 2 + c * sx, -y.d / 2 + r * sz
			local cf = yc * CFrame.new(lx, 0, lz)
			B.part(
				f,
				Vector3.new(7, 6, 5),
				cf * CFrame.new(0, 3, 0),
				{ name = "Transformer", color = C.Olive, mat = M.Metal }
			)
			for k = -1, 1 do
				B.cylinder(
					f,
					0.5,
					3,
					cf * CFrame.new(k * 2, 7.5, 0),
					{ name = "Insulator", color = C.Bone, mat = M.Plastic }
				)
			end
			table.insert(tops, (cf * CFrame.new(0, 9.2, 0)).Position)
		end
	end
	-- arcs: thin neon bolts between neighbouring transformers, each with a light (static; the client may animate)
	for i = 1, #tops - 1, 2 do
		local a, b2 = tops[i], tops[i + 1]
		local mid = (a + b2) / 2 + Vector3.new(0, 2.5, 0)
		for _, pair in { { a, mid }, { mid, b2 } } do
			local bolt = beam(
				f,
				pair[1],
				pair[2],
				0.25,
				{ name = "Arc", color = ARC, mat = M.Neon, canCollide = false }
			)
			bolt.Transparency = 0.15
		end
		local spark = B.part(
			f,
			Vector3.new(1, 1, 1),
			CFrame.new(mid),
			{ name = "ArcLight", transparency = 1, canCollide = false }
		)
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness = ARC, 16, 2
		l.Parent = spark
		local sparks = Instance.new("ParticleEmitter")
		sparks.Color = ColorSequence.new(ARC)
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new(0.15)
		sparks.Lifetime = NumberRange.new(0.2, 0.5)
		sparks.Rate = 14
		sparks.Speed = NumberRange.new(6, 12)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Parent = spark
	end

	-- lattice pylons (four legs, cross-bracing, a cross-arm) with sagging lines between them
	local ph = ex.pylonHeight
	local arms: { { Vector3 } } = {}
	for _, p in ex.pylons do
		local cf = o * CFrame.new(p[1], 0, p[2])
		for _, l in { { -3, -3 }, { 3, -3 }, { 3, 3 }, { -3, 3 } } do
			beam(
				f,
				(cf * CFrame.new(l[1], 0, l[2])).Position,
				(cf * CFrame.new(l[1] * 0.25, ph, l[2] * 0.25)).Position,
				0.5,
				steel
			)
		end
		for k = 1, 3 do
			local yy = k * ph / 4
			local w = 3 - 2.25 * yy / ph
			beam(f, (cf * CFrame.new(-w, yy, -w)).Position, (cf * CFrame.new(w, yy, w)).Position, 0.3, steel)
			beam(f, (cf * CFrame.new(w, yy, -w)).Position, (cf * CFrame.new(-w, yy, w)).Position, 0.3, steel)
		end
		B.part(f, Vector3.new(16, 0.8, 0.8), cf * CFrame.new(0, ph, 0), steel)
		table.insert(
			arms,
			{ (cf * CFrame.new(-7, ph - 1, 0)).Position, (cf * CFrame.new(7, ph - 1, 0)).Position }
		)
	end
	for i = 1, #arms - 1 do
		for side = 1, 2 do
			local a, b2 = arms[i][side], arms[i + 1][side]
			local sag = (a + b2) / 2 - Vector3.new(0, 4, 0)
			beam(f, a, sag, 0.2, { name = "Line", color = C.Black, mat = M.Metal, canCollide = false })
			beam(f, sag, b2, 0.2, { name = "Line", color = C.Black, mat = M.Metal, canCollide = false })
		end
	end

	-- raised coal conveyor on trestles
	local cv = ex.conveyor
	local a, b2 = Vector3.new(cv[1], 10, cv[2]), Vector3.new(cv[3], 16, cv[4])
	local belt = beam(
		f,
		(o * CFrame.new(a)).Position,
		(o * CFrame.new(b2)).Position,
		3,
		{ color = C.DarkSteel, mat = M.Metal }
	)
	belt.Size = Vector3.new(4, 1.2, belt.Size.Z)
	local len = (b2 - a).Magnitude
	for k = 0, math.floor(len / 24) do
		local p = a:Lerp(b2, k * 24 / len)
		B.part(f, Vector3.new(0.8, p.Y, 0.8), o * CFrame.new(p.X, p.Y / 2, p.Z), steel)
	end

	for _, s in ex.signs do
		Kits.sign(
			f,
			o * CFrame.new(s[1], 0, s[2]) * CFrame.Angles(0, math.atan2(-s[1], -s[2]), 0),
			"poi.plantsign"
		)
	end
	return zone
end

return ZoneP
