--!strict
-- Phase E26: World 13, Genesis Biolabs (Biohazard Laboratory, far north-east). A white research campus behind a
-- security fence with a south gate: glass containment tanks glowing with growth medium in front of the Genesis Core,
-- overhead pipe runs, quarantine tents, toxic spill pools (tag HazardWater: slows and burns), biohazard signs and a
-- helipad. Buildings, outpost, scatter and markers come from Config.ZoneLayouts.N (LayoutBuilder). The Genesis
-- Core's "GenesisVault" starts Patient Genesis; the Isolation Ward's "SampleVault" holds the samples (lab_samples).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneN = {}

local MEDIUM = Color3.fromRGB(190, 90, 255) -- the growth medium (world 13's glow)
local SPILL = Color3.fromRGB(120, 210, 90)

function ZoneN.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "N")
	local ex = Config.get("ZoneLayouts").N.extras
	local size = Config.get("Zones").N.size
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local f = Instance.new("Folder")
	f.Name = "Biolab"
	f.Parent = zone
	local steel = { color = C.Steel, mat = M.Metal }

	-- security fence: posts and mesh panels round the campus, a gate gap on the south side
	local fc = ex.fence
	local hx, hz = size[1] / 2 - fc.inset, size[2] / 2 - fc.inset
	local sides = {
		{ Vector3.new(-hx, 0, -hz), Vector3.new(hx, 0, -hz) },
		{ Vector3.new(hx, 0, -hz), Vector3.new(hx, 0, hz) },
		{ Vector3.new(hx, 0, hz), Vector3.new(-hx, 0, hz) },
		{ Vector3.new(-hx, 0, hz), Vector3.new(-hx, 0, -hz) },
	}
	for i, sd in sides do
		local a, b = sd[1], sd[2]
		local len = (b - a).Magnitude
		local dir = (b - a).Unit
		local n = math.floor(len / fc.post)
		for k = 0, n - 1 do
			local p0 = a + dir * (k * fc.post)
			local p1 = p0 + dir * fc.post
			local mid = (p0 + p1) / 2
			-- the south side keeps a gate gap around x = 0
			if not (i == 1 and math.abs(mid.X) < fc.gate / 2) then
				local cf = o * CFrame.lookAt(mid, p1)
				B.part(
					f,
					Vector3.new(0.5, fc.height, 0.5),
					cf * CFrame.new(0, fc.height / 2, -fc.post / 2),
					steel
				)
				local mesh = B.part(
					f,
					Vector3.new(0.2, fc.height - 1.5, fc.post),
					cf * CFrame.new(0, fc.height / 2 + 0.3, 0),
					{ name = "FenceMesh", color = C.Steel, mat = Enum.Material.DiamondPlate }
				)
				mesh.Transparency = 0.55
				game:GetService("CollectionService"):AddTag(mesh, "Wire") -- bullets pass (E58)
			end
		end
	end
	-- gate booths either side of the opening
	for sx = -1, 1, 2 do
		B.part(
			f,
			Vector3.new(6, 7, 6),
			o * CFrame.new(sx * (fc.gate / 2 + 4), 3.5, -hz),
			{ name = "GateBooth", color = C.White, mat = M.Concrete }
		)
	end

	-- containment tanks: steel base and cap, glass tube, glowing medium inside
	for _, t in ex.tanks do
		local cf = o * CFrame.new(t[1], 0, t[2])
		local r, h = t[3], t[4]
		B.cylinder(f, r + 0.6, 1.4, cf * CFrame.new(0, 0.7, 0), steel)
		B.cylinder(f, r + 0.6, 1.2, cf * CFrame.new(0, h + 1.8, 0), steel)
		local glass = B.cylinder(
			f,
			r,
			h,
			cf * CFrame.new(0, h / 2 + 1.4, 0),
			-- smooth plastic, not Glass: Roblox does not draw transparent parts seen through Glass (the medium vanished)
			{ name = "TankGlass", color = Color3.fromRGB(200, 230, 255), mat = Enum.Material.SmoothPlastic }
		)
		glass.Transparency = 0.75
		local liquid = B.cylinder(
			f,
			r - 0.4,
			h * 0.8,
			cf * CFrame.new(0, h * 0.4 + 1.4, 0),
			{ name = "Medium", color = MEDIUM, mat = M.Neon, canCollide = false }
		)
		liquid.Transparency = 0.2
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = MEDIUM, r * 4, 1
		light.Parent = liquid
	end

	-- toxic spills: green pools you can wade into (slows and burns)
	for _, p in ex.pools do
		local w = B.part(
			f,
			Vector3.new(0.8, p[3] * 2, p[3] * 2),
			o * CFrame.new(p[1], 0.25, p[2]) * CFrame.Angles(0, 0, math.rad(90)),
			{
				name = "ToxicSpill",
				color = SPILL:Lerp(C.Black, 0.3),
				mat = Enum.Material.Glass,
				shape = Enum.PartType.Cylinder,
				canCollide = false,
				tag = "HazardWater",
			}
		)
		w.Transparency = 0.2
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = SPILL, p[3] * 1.2, 0.7
		light.Parent = w
	end

	-- quarantine tents, helipad, biohazard signs
	for _, t in ex.tents do
		Kits.tent(f, o * CFrame.new(t[1], 0, t[2]))
	end
	Kits.helipad(f, o * CFrame.new(ex.helipad[1], 0, ex.helipad[2]))
	for _, s in ex.signs do
		Kits.sign(
			f,
			o * CFrame.new(s[1], 0, s[2]) * CFrame.Angles(0, math.atan2(-s[1], -s[2]), 0),
			"poi.biosign"
		)
	end

	-- overhead pipe runs on supports
	for _, p in ex.pipes do
		local a, b = Vector3.new(p[1], 9, p[2]), Vector3.new(p[3], 9, p[4])
		local len = (b - a).Magnitude
		local cf = o * CFrame.lookAt((a + b) / 2, b)
		B.part(
			f,
			Vector3.new(1.6, 1.6, len),
			cf,
			{ name = "Pipe", color = C.White:Lerp(C.Steel, 0.3), mat = M.Metal, canCollide = false }
		)
		for k = 0, math.floor(len / 30) do
			B.part(f, Vector3.new(0.6, 9, 0.6), cf * CFrame.new(0, -4.5, -len / 2 + k * 30), steel)
		end
	end
	return zone
end

return ZoneN
