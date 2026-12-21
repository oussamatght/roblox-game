--!strict
-- Phase E21: World 9, Nuclear Wasteland (north, beyond AEGIS). Two tapering cooling towers behind the Reactor Hall,
-- a blast crater, glowing irradiated pools (tag HazardWater: EnvironmentService slows and burns anyone wading in),
-- radiation warning signs and dead trees on grey ash. Buildings, outpost, scatter and markers come from
-- Config.ZoneLayouts.K (LayoutBuilder). The Reactor Hall's "ReactorCore" interact starts Meltdown.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneK = {}

function ZoneK.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "K")
	local ex = Config.get("ZoneLayouts").K.extras
	local size = Config.get("Zones").K.size
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local f = Instance.new("Folder")
	f.Name = "Wasteland"
	f.Parent = zone

	-- cooling towers: stacked cylinders, narrowing to a waist two thirds up, then flaring a little at the top
	local rings = 8
	for _, t in ex.coolingTowers do
		for i = 0, rings - 1 do
			local u = i / (rings - 1)
			local r = ex.towerRadius
				* (
					1
					- 0.35 * math.sin(math.min(u / 0.7, 1) * math.pi / 2)
					+ (if u > 0.7 then 0.12 * (u - 0.7) / 0.3 else 0)
				)
			local h = ex.towerHeight / rings
			local col = if i == rings - 1 then C.DarkSteel else C.Concrete:Lerp(C.Ash, u * 0.4)
			B.cylinder(
				f,
				r,
				h + 0.2,
				o * CFrame.new(t[1], h * (i + 0.5), t[2]),
				{ name = "CoolingTower", color = col, mat = M.Concrete }
			)
		end
		-- a dark disc on top reads as the open throat from a distance
		B.cylinder(f, ex.towerRadius * 0.7, 0.4, o * CFrame.new(t[1], ex.towerHeight + 0.3, t[2]), {
			name = "TowerThroat",
			color = C.Black,
			mat = M.Plastic,
			canCollide = false,
		})
	end

	-- blast crater: low rings of ash rising towards the rim
	local cr = ex.crater
	for k = 1, cr.rings do
		local r = cr.r * (0.45 + 0.55 * k / cr.rings)
		local h = 0.6 + (cr.rings - math.abs(k - cr.rings + 0.5)) * 0.5
		B.cylinder(f, r, h, o * CFrame.new(cr.x, h / 2 - 0.2, cr.z), {
			name = "CraterRing",
			color = C.Ash:Lerp(C.Black, 0.15 * k),
			mat = M.Ash,
		})
	end
	B.cylinder(
		f,
		cr.r * 0.4,
		0.4,
		o * CFrame.new(cr.x, 0.25, cr.z),
		{ name = "CraterFloor", color = C.Black, mat = M.Rock }
	)

	-- irradiated pools: dull green water you can wade into (slows and burns), with a faint glow
	for _, p in ex.pools do
		local w = B.part(
			f,
			Vector3.new(0.8, p[3] * 2, p[3] * 2),
			o * CFrame.new(p[1], 0.25, p[2]) * CFrame.Angles(0, 0, math.rad(90)),
			{
				name = "RadPool",
				color = C.Toxic:Lerp(C.Black, 0.35),
				mat = Enum.Material.Glass,
				shape = Enum.PartType.Cylinder,
				canCollide = false,
				tag = "HazardWater",
			}
		)
		w.Transparency = 0.2
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = C.Toxic, p[3] * 1.2, 0.8
		light.Parent = w
	end

	-- radiation signs at the approaches
	for _, s in ex.signs do
		Kits.sign(
			f,
			o * CFrame.new(s[1], 0, s[2]) * CFrame.Angles(0, math.atan2(-s[1], -s[2]), 0),
			"poi.radsign"
		)
	end

	-- dead trees: bare trunks with two crooked branches
	local rng = Random.new(919)
	local bark = { name = "DeadTree", color = Color3.fromRGB(58, 52, 44), mat = M.Wood }
	local placed, tries = 0, 0
	while placed < ex.deadTrees and tries < ex.deadTrees * 10 do
		tries += 1
		local x, z =
			rng:NextNumber(-size[1] / 2 + 20, size[1] / 2 - 20),
			rng:NextNumber(-size[2] / 2 + 20, size[2] / 2 - 20)
		-- keep the reactor, the towers and the road lane clear
		if math.abs(x) > 60 and (z < 40 or math.abs(x) > 210) then
			placed += 1
			local h = rng:NextNumber(9, 16)
			local cf = o
				* CFrame.new(x, 0, z)
				* CFrame.Angles(0, rng:NextNumber(0, 6.3), rng:NextNumber(-0.12, 0.12))
			B.part(f, Vector3.new(1.1, h, 1.1), cf * CFrame.new(0, h / 2, 0), bark)
			B.part(
				f,
				Vector3.new(0.5, h * 0.45, 0.5),
				cf * CFrame.new(0.9, h * 0.75, 0) * CFrame.Angles(0, 0, -0.8),
				bark
			)
			B.part(
				f,
				Vector3.new(0.4, h * 0.35, 0.4),
				cf * CFrame.new(-0.7, h * 0.6, 0) * CFrame.Angles(0.3, 0, 0.9),
				bark
			)
		end
	end
	return zone
end

return ZoneK
