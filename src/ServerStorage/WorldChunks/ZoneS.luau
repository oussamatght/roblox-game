--!strict
-- Phase E29: World 18, the Umbra Site (Shadow Research Zone), the final world of the campaign. Black obelisks with
-- violet veins, shards of dark glass hanging in the air (world 18's "shards"), glowing cracks across the ash, and at
-- the north end the Origin Spire with a violet beam into the sky and a crater behind it, ringed by black glass, where
-- The Origin waits. Buildings, outpost, scatter and markers come from Config.ZoneLayouts.S (LayoutBuilder). The
-- spire's "OriginGate" starts The Origin; the shadow lab's "EclipseChamber" starts Eclipse.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneS = {}

local VIOLET = Color3.fromRGB(170, 90, 255) -- world 18's glow
local GLASS = Color3.fromRGB(26, 22, 34)

local function light(p: BasePart, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = VIOLET, range, brightness
	l.Parent = p
end

function ZoneS.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "S")
	local ex = Config.get("ZoneLayouts").S.extras
	local size = Config.get("Zones").S.size
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local f = Instance.new("Folder")
	f.Name = "UmbraSite"
	f.Parent = zone
	local stone = { name = "Obelisk", color = GLASS, mat = M.Slate }

	-- the crater: a sunken dark floor ringed by tilted black glass shards, violet light from the centre
	local cr = ex.crater
	local ccf = o * CFrame.new(cr.x, 0, cr.z)
	local floor = B.cylinder(
		f,
		cr.r,
		0.4,
		ccf * CFrame.new(0, 0.1, 0),
		{ name = "CraterFloor", color = GLASS:Lerp(VIOLET, 0.12), mat = Enum.Material.Basalt }
	)
	light(floor, cr.r, 1.2)
	local ring = 22
	for i = 1, ring do
		local a = i / ring * math.pi * 2
		local h = cr.rim * (0.55 + 0.45 * math.abs(math.sin(i * 1.7)))
		B.wedge(
			f,
			Vector3.new(5, h, 7),
			ccf
				* CFrame.Angles(0, a, 0)
				* CFrame.new(0, h / 2 - 0.5, -(cr.r + 3))
				* CFrame.Angles(math.rad(-14), 0, 0),
			{ name = "CraterShard", color = GLASS, mat = Enum.Material.Basalt }
		)
	end

	-- the spire's beam: a thin violet column into the sky, seen from anywhere in the world
	local spire = Config.get("ZoneLayouts").S.buildings[1]
	local beam = B.cylinder(
		f,
		2.5,
		ex.spireBeam,
		o * CFrame.new(spire.pos[1], spire.floors * 12 + ex.spireBeam / 2, spire.pos[2]),
		{ name = "SpireBeam", color = VIOLET, mat = M.Neon, canCollide = false }
	)
	beam.Transparency = 0.35
	beam.CanQuery = false
	light(beam, 40, 2)

	-- obelisks: tall black stones with a glowing vein on two faces
	for _, ob in ex.obelisks do
		local cf = o * CFrame.new(ob[1], 0, ob[2]) * CFrame.Angles(0, ob[1] * 0.01, 0)
		local h = ob[3]
		B.part(f, Vector3.new(5, h, 5), cf * CFrame.new(0, h / 2, 0), stone)
		B.wedge(f, Vector3.new(5, 4, 5), cf * CFrame.new(0, h + 2, 0), stone)
		for _, side in { -1, 1 } do
			local vein = B.part(
				f,
				Vector3.new(0.3, h * 0.8, 0.6),
				cf * CFrame.new(side * 2.55, h * 0.45, 0),
				{ name = "Vein", color = VIOLET, mat = M.Neon, canCollide = false }
			)
			if side == 1 then
				light(vein, 14, 0.8)
			end
		end
	end

	-- floating shards of dark glass (anchored in the air, no collision)
	local sh = ex.shards
	local rng = Random.new(sh.seed)
	for _ = 1, sh.count do
		local x = rng:NextNumber(-size[1] / 2 + 30, size[1] / 2 - 30)
		local z = rng:NextNumber(-size[2] / 2 + 30, size[2] / 2 - 30)
		local y = rng:NextNumber(sh.minY, sh.maxY)
		local s = rng:NextNumber(1.5, 4)
		B.wedge(
			f,
			Vector3.new(s * 0.6, s * 2, s),
			o
				* CFrame.new(x, y, z)
				* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)),
			{
				name = "Shard",
				color = GLASS:Lerp(VIOLET, 0.25),
				mat = Enum.Material.SmoothPlastic,
				canCollide = false,
			}
		)
	end

	-- glowing cracks in the ground
	for _, v in ex.veins do
		local a, b = Vector3.new(v[1], 0.12, v[2]), Vector3.new(v[3], 0.12, v[4])
		local len = (b - a).Magnitude
		local steps = math.max(1, math.floor(len / 30))
		local prev = a
		local jr = Random.new(math.floor(v[1] + v[2] * 7))
		for k = 1, steps do
			local t = k / steps
			local nxt = a:Lerp(b, t)
			if k < steps then
				nxt += Vector3.new(jr:NextNumber(-8, 8), 0, jr:NextNumber(-8, 8))
			end
			local seg = (nxt - prev).Magnitude
			B.part(
				f,
				Vector3.new(0.8, 0.06, seg),
				o * CFrame.lookAt((prev + nxt) / 2, nxt),
				{ name = "Crack", color = VIOLET, mat = M.Neon, canCollide = false }
			).CanQuery =
				false
			prev = nxt
		end
	end

	-- dead trees
	local tr = Random.new(1819)
	for _ = 1, 14 do
		local x = tr:NextNumber(-size[1] / 2 + 20, size[1] / 2 - 20)
		local z = tr:NextNumber(-size[2] / 2 + 20, -40)
		local h = tr:NextNumber(8, 14)
		local cf = o * CFrame.new(x, 0, z) * CFrame.Angles(0, tr:NextNumber(0, 6), tr:NextNumber(-0.15, 0.15))
		B.part(
			f,
			Vector3.new(0.9, h, 0.9),
			cf * CFrame.new(0, h / 2, 0),
			{ name = "DeadTree", color = C.Black, mat = M.Wood }
		)
		for k = 1, 2 do
			B.part(
				f,
				Vector3.new(0.4, h * 0.4, 0.4),
				cf
					* CFrame.new(0, h * (0.5 + 0.2 * k), 0)
					* CFrame.Angles(0, k * 2, math.rad(50))
					* CFrame.new(0, h * 0.18, 0),
				{ name = "DeadBranch", color = C.Black, mat = M.Wood }
			)
		end
	end

	for _, s in ex.signs do
		Kits.sign(
			f,
			o * CFrame.new(s[1], 0, s[2]) * CFrame.Angles(0, math.atan2(-s[1], -s[2]), 0),
			"poi.umbrasign"
		)
	end
	return zone
end

return ZoneS
