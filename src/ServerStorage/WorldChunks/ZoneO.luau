--!strict
-- Phase E26: World 14, Stormcrest Isle (Sky Island). WorldService builds it at Config.Zones.O.altitude, so the
-- LayoutBuilder ground pad is the island's grass top. Under it hangs a body of rock in shrinking, off-centre layers;
-- low rocks line the edge; small rocks float around it; two waterfalls pour off the edge. On top: wind turbines,
-- lightning rods, broken stone arches and the sky lift landing pad. The sky lift's ground station (inside the east
-- wall) is built here too, at its world position (Config.SkyIsland). Buildings, outpost, scatter and markers come from
-- Config.ZoneLayouts.O. The Storm Spire's "TyrantPerch" starts the Storm Tyrant.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneO = {}

local ROCK = Color3.fromRGB(96, 92, 100)
local ROCK_DARK = Color3.fromRGB(62, 58, 66)
local WATER = Color3.fromRGB(150, 200, 240)
local SPARK = Color3.fromRGB(150, 210, 255)

-- the lift: a ringed pad, a console (interact) and a beam of light reaching up / down
local function liftPad(parent: Instance, cf: CFrame, id: string, up: boolean)
	local C, M = Palette.Color, Palette.Mat
	B.cylinder(
		parent,
		9,
		0.8,
		cf * CFrame.new(0, 0.4, 0),
		{ name = "LiftPad", color = C.DarkSteel, mat = M.Metal }
	)
	local ring = B.cylinder(
		parent,
		7.5,
		0.2,
		cf * CFrame.new(0, 0.9, 0),
		{ name = "LiftRing", color = SPARK, mat = M.Neon, canCollide = false }
	)
	ring.Transparency = 0.2
	B.part(
		parent,
		Vector3.new(2.4, 4, 1.6),
		cf * CFrame.new(0, 2, -10),
		{ name = "LiftConsole", color = C.Steel, mat = M.Metal }
	)
	local beam = B.cylinder(
		parent,
		2,
		if up then 120 else 40,
		cf * CFrame.new(0, if up then 61 else 21, 0),
		{ name = "LiftBeam", color = SPARK, mat = M.Neon, canCollide = false, canQuery = false }
	)
	beam.Transparency = 0.75
	Layout.interact(parent, cf * CFrame.new(0, 2.6, -8), id, if up then "lift.up" else "lift.down", 0.8)
end

function ZoneO.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "O")
	local layout = Config.get("ZoneLayouts").O
	local ex = layout.extras
	local sky = Config.get("SkyIsland")
	local zc = Config.get("Zones").O
	local size = zc.size
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local f = Instance.new("Folder")
	f.Name = "SkyIsland"
	f.Parent = zone

	-- the rock body: each layer smaller, lower and pushed a little off-centre, so the underside reads as a jagged
	-- cone and not a box
	local us = sky.underside
	local rng = Random.new(us.seed)
	local layerH = us.depth / us.layers
	for i = 1, us.layers do
		local k = 1 - us.shrink * i
		local w, d = size[1] * k, size[2] * k
		local ox, oz = rng:NextNumber(-us.wobble, us.wobble), rng:NextNumber(-us.wobble, us.wobble)
		B.part(
			f,
			Vector3.new(w, layerH + 1, d),
			o * CFrame.new(ox * (i / us.layers), -layerH * (i - 0.5) - 0.9, oz * (i / us.layers)),
			{ name = "IslandRock", color = ROCK:Lerp(ROCK_DARK, i / us.layers), mat = M.Rock }
		)
		-- a few hanging spurs off each layer's corners
		for _ = 1, 2 do
			local sx, sz = rng:NextNumber(-0.4, 0.4) * w, rng:NextNumber(-0.4, 0.4) * d
			local h = rng:NextNumber(14, 34)
			B.wedge(
				f,
				Vector3.new(rng:NextNumber(14, 30), h, rng:NextNumber(14, 30)),
				o
					* CFrame.new(sx, -layerH * i - h / 2, sz)
					* CFrame.Angles(math.pi, rng:NextNumber(0, math.pi * 2), 0),
				{ name = "HangingRock", color = ROCK_DARK, mat = M.Rock }
			)
		end
	end
	-- a dirt band just under the grass edge
	B.part(
		f,
		Vector3.new(size[1] + 0.4, 3, size[2] + 0.4),
		o * CFrame.new(0, -2.4, 0),
		{ name = "IslandDirt", color = C.Dirt, mat = M.Gravel }
	)

	-- rim rocks with gaps
	local rim = sky.rim
	local rr = Random.new(rim.seed)
	local hx, hz = size[1] / 2 - 2, size[2] / 2 - 2
	local edges = {
		{ Vector3.new(-hx, 0, -hz), Vector3.new(hx, 0, -hz) },
		{ Vector3.new(hx, 0, -hz), Vector3.new(hx, 0, hz) },
		{ Vector3.new(hx, 0, hz), Vector3.new(-hx, 0, hz) },
		{ Vector3.new(-hx, 0, hz), Vector3.new(-hx, 0, -hz) },
	}
	local landing = Vector3.new(sky.landing[1] - zc.center[1], 0, sky.landing[2] - zc.center[2])
	for _, e in edges do
		local len = (e[2] - e[1]).Magnitude
		local dir = (e[2] - e[1]).Unit
		for s = rim.every / 2, len, rim.every do
			local p = e[1] + dir * s
			if rr:NextNumber() > rim.gap and (p - landing).Magnitude > 30 then
				local h = rr:NextNumber(rim.height[1], rim.height[2])
				B.part(
					f,
					Vector3.new(rr:NextNumber(5, 9), h, rr:NextNumber(4, 7)),
					o
						* CFrame.lookAt(p, p + dir)
						* CFrame.new(0, h / 2 - 0.3, 0)
						* CFrame.Angles(0, rr:NextNumber(-0.4, 0.4), 0),
					{ name = "RimRock", color = ROCK, mat = M.Rock }
				)
			end
		end
	end

	-- small floating rocks around the island, some with a tree
	for i, it in sky.islets do
		local cf = o * CFrame.new(it[1], it[3], it[2])
		local r = it[4]
		B.part(
			f,
			Vector3.new(r, 3, r),
			cf * CFrame.new(0, -1.5, 0),
			{ name = "Islet", color = C.Grass, mat = M.Grass }
		)
		B.wedge(
			f,
			Vector3.new(r * 0.9, r * 0.9, r * 0.9),
			cf * CFrame.new(0, -3 - r * 0.45, 0) * CFrame.Angles(math.pi, i, 0),
			{ name = "IsletRock", color = ROCK_DARK, mat = M.Rock }
		)
		if i % 2 == 0 then
			Kits.tree(f, cf, 1.1)
		end
	end

	-- waterfalls: a pool at the edge and a pale sheet pouring down past the rock
	for _, wf in sky.falls do
		local p = Vector3.new(wf[1], 0, wf[2])
		local out =
			Vector3.new(math.sign(wf[1]) * (if math.abs(wf[1]) >= size[1] / 2 - 1 then 1 else 0), 0, 0)
		if out.Magnitude == 0 then
			out = Vector3.new(0, 0, math.sign(wf[2]))
		end
		local inner = p - out * 14
		local pool = B.cylinder(
			f,
			wf[3] * 0.7,
			0.6,
			o * CFrame.new(inner.X, 0.1, inner.Z),
			{ name = "SpringPool", color = WATER, mat = Enum.Material.Glass, canCollide = false }
		)
		pool.Transparency = 0.3
		local sheet = B.part(
			f,
			Vector3.new(wf[3], us.depth * 0.8, 1),
			o * CFrame.lookAt(p + out * 1.5, p + out * 3) * CFrame.new(0, -us.depth * 0.4, 0),
			{
				name = "Waterfall",
				color = WATER,
				mat = Enum.Material.Glass,
				canCollide = false,
				canQuery = false,
			}
		)
		sheet.Transparency = 0.45
	end

	-- wind turbines: mast, nacelle, three blades
	for _, t in ex.turbines do
		local cf = o * CFrame.new(t[1], 0, t[2])
		local h = ex.turbineHeight
		B.cylinder(
			f,
			1,
			h,
			cf * CFrame.new(0, h / 2, 0),
			{ name = "TurbineMast", color = C.White, mat = M.Metal }
		)
		B.part(f, Vector3.new(2.4, 2.4, 5), cf * CFrame.new(0, h + 1, 0), { color = C.White, mat = M.Metal })
		local hub = cf * CFrame.new(0, h + 1, -2.8)
		for k = 0, 2 do
			B.part(
				f,
				Vector3.new(0.9, 11, 0.3),
				hub * CFrame.Angles(0, 0, math.rad(k * 120 + 15)) * CFrame.new(0, 5.5, 0),
				{ name = "Blade", color = C.White, mat = M.Plastic, canCollide = false }
			)
		end
	end

	-- lightning rods: steel poles with a glowing tip
	for _, r in ex.rods do
		local cf = o * CFrame.new(r[1], 0, r[2])
		local h = ex.rodHeight
		B.part(
			f,
			Vector3.new(2.4, 1, 2.4),
			cf * CFrame.new(0, 0.5, 0),
			{ color = C.DarkSteel, mat = M.Metal }
		)
		B.cylinder(
			f,
			0.35,
			h,
			cf * CFrame.new(0, h / 2, 0),
			{ name = "LightningRod", color = C.Steel, mat = M.Metal }
		)
		local tip = B.ball(
			f,
			Vector3.one * 1.4,
			cf * CFrame.new(0, h + 0.4, 0),
			{ name = "RodTip", color = SPARK, mat = M.Neon, canCollide = false }
		)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = SPARK, 12, 1
		light.Parent = tip
	end

	-- broken stone arches (one leg cracked short)
	for _, a in ex.arches do
		local cf = o * CFrame.new(a[1], 0, a[2]) * CFrame.Angles(0, a[3], 0)
		local stone = { name = "Arch", color = Color3.fromRGB(176, 170, 160), mat = M.Rock }
		B.part(f, Vector3.new(3, 16, 3), cf * CFrame.new(-7, 8, 0), stone)
		B.part(f, Vector3.new(3, 9, 3), cf * CFrame.new(7, 4.5, 0), stone)
		B.part(f, Vector3.new(11, 2.4, 3), cf * CFrame.new(-2.5, 16.6, 0) * CFrame.Angles(0, 0, -0.08), stone)
		B.part(f, Vector3.new(3, 2.4, 3), cf * CFrame.new(5, 0.9, 3) * CFrame.Angles(0.3, 0.4, 0.2), stone)
	end

	-- the sky lift: landing pad on the island, ground station inside the wall
	liftPad(
		f,
		o * CFrame.new(landing.X, 0, landing.Z) * CFrame.Angles(0, math.rad(-90), 0),
		"SkyLiftDown",
		false
	)
	local g = sky.ground
	local station = Instance.new("Folder")
	station.Name = "SkyLiftStation"
	station.Parent = parent
	liftPad(station, CFrame.new(g[1], 0, g[2]) * CFrame.Angles(0, math.rad(90), 0), "SkyLiftUp", true)
	Kits.sign(station, CFrame.new(g[1], 0, g[2] - 16) * CFrame.Angles(0, math.pi, 0), "poi.skylift")
	return zone
end

return ZoneO
