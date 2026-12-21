--!strict
-- Frostbite: a snowed-in research valley. Research station, radar dome, ski lodge, weather station, frozen lake,
-- a buried supply convoy and the Ice Cave (Frozen Beast lair) ringed by burning barrels that shelter players from the
-- blizzard (tag "HeatSource", read by BossService). Layout data in Config.ZoneLayouts.H; all procedural, no assets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Palette = require(MF.Palette)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local C, M = Palette.Color, Palette.Mat
local ZoneH = {}

local PINE = Color3.fromRGB(38, 56, 44)

-- turn the generic scatter into a winter forest: dark pine canopy with snow-loaded tops, snow-capped rocks
local function winterize(props: Instance)
	for _, m in props:GetChildren() do
		if m.Name == "Tree" and m:IsA("Model") then
			-- replace the round broadleaf canopy with a three-tier conifer: each tier is two crossed wedges forming a
			-- pyramid silhouette, the upper faces dusted with snow. 7 parts per tree incl. trunk.
			local trunk = m.PrimaryPart
			if trunk then
				for _, p in m:GetChildren() do
					if p ~= trunk and p:IsA("BasePart") then
						p:Destroy()
					end
				end
				-- B.cylinder runs height along the part's X axis, so Size.X is the trunk height
				local s = trunk.Size.X / 9
				local base = CFrame.new(trunk.Position + Vector3.new(0, trunk.Size.X / 2 - 2.5 * s, 0))
					* CFrame.Angles(0, (trunk.Position.X * 0.37) % math.pi, 0)
				for tier = 0, 2 do
					local w = (9 - tier * 2.4) * s
					local h = (5.5 - tier * 0.8) * s
					local y = tier * 3.4 * s + h / 2
					local col = tier == 2 and C.Snow or PINE:Lerp(C.Snow, 0.12 * tier)
					local mat = tier == 2 and M.Snow or M.Grass
					for k = 0, 1 do
						local rot = CFrame.Angles(0, k * math.pi / 2, 0)
						B.wedge(
							m,
							Vector3.new(w * 0.7, h, w / 2),
							base * rot * CFrame.new(0, y, -w / 4),
							{ name = "Needles", color = col, mat = mat, canCollide = false }
						)
						B.wedge(
							m,
							Vector3.new(w * 0.7, h, w / 2),
							base * rot * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, y, -w / 4),
							{ name = "Needles", color = col, mat = mat, canCollide = false }
						)
					end
				end
			end
		elseif m.Name == "Rock" and m:IsA("Model") then
			local top = m.PrimaryPart
			if top then
				B.ball(
					m,
					Vector3.new(top.Size.X * 0.85, top.Size.Y * 0.35, top.Size.Z * 0.85),
					top.CFrame * CFrame.new(0, top.Size.Y * 0.32, 0),
					{ color = C.Snow, mat = M.Snow, canCollide = false }
				)
			end
		end
	end
end

local function heatBarrel(parent: Instance, cf: CFrame)
	local b = B.cylinder(
		parent,
		1.1,
		3,
		cf * CFrame.new(0, 1.5, 0),
		{ name = "BurnBarrel", color = C.Rust, mat = M.Metal }
	)
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = 4, 8
	fire.Color, fire.SecondaryColor = Color3.fromRGB(255, 140, 40), Color3.fromRGB(255, 60, 20)
	fire.Parent = b
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 150, 70), 18, 1.6, true
	light.Parent = b
	game:GetService("CollectionService"):AddTag(b, "HeatSource")
	return b
end

function ZoneH.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "H")
	local ex = Config.get("ZoneLayouts").H.extras
	local zcfg = Config.get("Zones").H
	local sx, sz = zcfg.size[1], zcfg.size[2]
	local o = CFrame.new(origin)
	local props = zone:FindFirstChild("Props")
	if props then
		winterize(props)
	end
	local deco = Instance.new("Folder")
	deco.Name = "Frostbite"
	deco.Parent = zone

	-- frozen lake: walkable ice sheet, pressure ridges, a dark hole where the ice broke
	local lake = ex.lake
	local lcf = o * CFrame.new(lake[1], 0.06, lake[2])
	B.part(deco, Vector3.new(lake[3], 0.3, lake[4]), lcf, { name = "FrozenLake", color = C.Ice, mat = M.Ice })
	local rng = Random.new(77)
	for i = 1, 7 do
		local len = rng:NextNumber(18, 50)
		B.part(
			deco,
			Vector3.new(len, 0.05, 0.35),
			lcf
				* CFrame.new(
					rng:NextNumber(-lake[3] / 3, lake[3] / 3),
					0.18,
					rng:NextNumber(-lake[4] / 3, lake[4] / 3)
				)
				* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
			{ name = "Crack" .. i, color = Color3.fromRGB(120, 150, 170), mat = M.Ice, canCollide = false }
		)
	end
	B.cylinder(
		deco,
		4,
		0.32,
		lcf * CFrame.new(lake[3] * 0.25, 0.01, -lake[4] * 0.2),
		{ name = "IceHole", color = Color3.fromRGB(20, 35, 45), mat = M.Plastic, canCollide = false }
	)

	-- valley walls: snow ridges along the edges so the zone reads as a basin
	for side = 0, 3 do
		local horizontal = side % 2 == 0
		local len = horizontal and sx or sz
		local n = math.floor(len / 70)
		for k = 0, n - 1 do
			local t = -len / 2 + (k + 0.5) * (len / n)
			local h = rng:NextNumber(18, 34)
			local pos = horizontal and Vector3.new(t, h / 2 - 2, (side == 0 and -1 or 1) * (sz / 2 - 6))
				or Vector3.new((side == 1 and -1 or 1) * (sx / 2 - 6), h / 2 - 2, t)
			local face = horizontal and (side == 0 and 0 or math.pi)
				or (side == 1 and math.pi / 2 or -math.pi / 2)
			B.wedge(
				deco,
				Vector3.new(len / n + 6, h, 26),
				o * CFrame.new(pos) * CFrame.Angles(0, face, 0),
				{ name = "Ridge", color = C.Snow, mat = M.Snow }
			)
		end
	end

	-- snow drifts against buildings and in the open
	for i = 1, 34 do
		local x, z = rng:NextNumber(-sx / 2 + 30, sx / 2 - 30), rng:NextNumber(-sz / 2 + 30, sz / 2 - 30)
		local w = rng:NextNumber(8, 22)
		B.ball(
			deco,
			Vector3.new(w, rng:NextNumber(2, 4.5), w * rng:NextNumber(0.5, 0.9)),
			o * CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
			{ name = "Drift" .. i, color = C.Snow, mat = M.Snow, canCollide = false }
		)
	end

	-- radar dome on the Radar Station roof + a lattice mast
	local layout = Config.get("ZoneLayouts").H
	for _, bl in layout.buildings do
		local bcf = o * CFrame.new(bl.pos[1], 0, bl.pos[2])
		if bl.name == "RadarStation" then
			local roof = bl.floors * 12
			B.ball(
				deco,
				Vector3.new(20, 20, 20),
				bcf * CFrame.new(0, roof + 6, 0),
				{ name = "RadarDome", color = C.White, mat = M.Plastic }
			)
			B.cylinder(
				deco,
				6,
				1,
				bcf * CFrame.new(0, roof + 0.5, 0),
				{ name = "DomeRing", color = C.Steel, mat = M.Metal }
			)
			Kits.radioTower(deco, bcf * CFrame.new(bl.w / 2 + 6, 0, 0), 30)
		elseif bl.name == "WeatherStation" then
			local roof = bl.floors * 12
			local mast = B.cylinder(
				deco,
				0.25,
				8,
				bcf * CFrame.new(0, roof + 4, 0),
				{ name = "AnemometerMast", color = C.Steel, mat = M.Metal }
			)
			for k = 0, 2 do
				local a = k / 3 * math.pi * 2
				B.ball(
					deco,
					Vector3.new(0.8, 0.8, 0.8),
					mast.CFrame * CFrame.new(math.cos(a) * 1.4, 4, math.sin(a) * 1.4),
					{ name = "Cup", color = C.Red, mat = M.Plastic, canCollide = false }
				)
			end
		elseif bl.name == "IceCave" then
			-- rock and ice shell over the lair entrance, hanging icicles, cold blue glow
			B.ball(
				deco,
				Vector3.new(bl.w + 24, 30, bl.d + 20),
				bcf * CFrame.new(0, 6, -4),
				{ name = "CaveShell", color = Color3.fromRGB(150, 165, 175), mat = M.Slate }
			)
			for k = 1, 9 do
				local x = -bl.w / 2 + k * (bl.w / 10)
				local len = rng:NextNumber(2.5, 6)
				B.wedge(
					deco,
					Vector3.new(0.8, len, 0.8),
					bcf * CFrame.new(x, 14 - len / 2, bl.d / 2 + 1) * CFrame.Angles(math.pi, 0, 0),
					{ name = "Icicle", color = C.Ice, mat = M.Ice, canCollide = false }
				)
			end
			local glow = B.part(
				deco,
				Vector3.new(1, 1, 1),
				bcf * CFrame.new(0, 6, bl.d / 2 + 2),
				{ name = "CaveGlow", transparency = 1, canCollide = false }
			)
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = Color3.fromRGB(120, 190, 255), 30, 2
			light.Parent = glow
			-- arena ice spikes (cover from shards) around the boss spawn
			for k = 0, 5 do
				local a = k / 6 * math.pi * 2
				local ccf = bcf * CFrame.new(math.cos(a) * 26, 0, bl.d / 2 + 50 + math.sin(a) * 26)
				B.wedge(
					deco,
					Vector3.new(4, 12, 6),
					ccf * CFrame.new(0, 6, 0) * CFrame.Angles(0, a, 0),
					{ name = "IceSpike", color = C.Ice, mat = M.Ice }
				)
			end
		end
	end

	-- burning barrels: blizzard shelter (HeatSource) + warm light pools at night
	for _, h in ex.heat do
		heatBarrel(deco, o * CFrame.new(h[1], 0, h[2]))
	end

	-- buried supply convoy along the valley road: half-sunk wrecks with snow roofs
	local a, b = ex.convoy[1], ex.convoy[2]
	local from, to = Vector3.new(a[1], 0, a[2]), Vector3.new(b[1], 0, b[2])
	local road = (to - from)
	local mid = (from + to) / 2
	Kits.roadSegment(deco, o * CFrame.lookAt(mid, to), road.Magnitude, 16)
	for i = 1, 5 do
		local p = from:Lerp(to, 0.15 + i * 0.13)
		local wcf = o
			* CFrame.new(p.X + rng:NextNumber(-3, 3), -0.6, p.Z + rng:NextNumber(-4, 4))
			* CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0)
		Kits.vehicleWreck(deco, wcf, C.Olive)
		B.part(
			deco,
			Vector3.new(5.4, 0.6, 6),
			wcf * CFrame.new(0, 4.3, -0.5),
			{ name = "SnowRoof", color = C.Snow, mat = M.Snow, canCollide = false }
		)
	end
	return zone
end

return ZoneH
