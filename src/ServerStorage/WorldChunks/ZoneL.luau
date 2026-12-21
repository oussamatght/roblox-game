--!strict
-- Phase E21: World 10, Underground Metro (north-east, beyond the Quarry). The city's metro surfaces here: two long
-- cut-and-cover tunnels at street level (concrete tubes with rails, dim lamps, a derailed car and a flooded stretch,
-- tag HazardWater), an elevated viaduct along the north edge, stair wells down to the platforms, and the Central
-- Station. Buildings, outpost, scatter and markers come from Config.ZoneLayouts.L (LayoutBuilder). The station's
-- "DepotTunnel" interact starts the Tunnel Maw.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneL = {}

local LAMP = Color3.fromRGB(255, 200, 120)

function ZoneL.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "L")
	local ex = Config.get("ZoneLayouts").L.extras
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local f = Instance.new("Folder")
	f.Name = "Metro"
	f.Parent = zone
	local ts = ex.tunnelSize

	for i, t in ex.tunnels do
		local len = t.z1 - t.z0
		local mid = (t.z0 + t.z1) / 2
		local cf = o * CFrame.new(t.x, 0, mid)
		local concrete = { name = "TunnelWall", color = C.Concrete:Lerp(C.Black, 0.25), mat = M.Concrete }
		-- side walls, roof slab, floor
		for s = -1, 1, 2 do
			B.part(f, Vector3.new(2, ts.h, len), cf * CFrame.new(s * (ts.w / 2 + 1), ts.h / 2, 0), concrete)
		end
		B.part(f, Vector3.new(ts.w + 4, 2, len), cf * CFrame.new(0, ts.h + 1, 0), {
			name = "TunnelRoof",
			color = C.Concrete,
			mat = M.Concrete,
		})
		B.part(
			f,
			Vector3.new(ts.w, 0.3, len),
			cf * CFrame.new(0, 0.15, 0),
			{ name = "TrackBed", color = C.Asphalt, mat = M.Rock }
		)
		-- rails and sleepers
		for _, dx in { -2.5, 2.5 } do
			B.part(
				f,
				Vector3.new(0.4, 0.4, len),
				cf * CFrame.new(dx, 0.5, 0),
				{ name = "Rail", color = C.DarkSteel, mat = M.Metal }
			)
		end
		for z = -len / 2 + 3, len / 2 - 3, 8 do
			B.part(f, Vector3.new(8, 0.3, 1), cf * CFrame.new(0, 0.35, z), {
				name = "Sleeper",
				color = C.Wood,
				mat = M.Wood,
				canCollide = false,
			})
		end
		-- dim lamps every 30 studs on the ceiling; every third one is dead
		local k = 0
		for z = -len / 2 + 15, len / 2 - 5, 30 do
			k += 1
			local lit = k % 3 ~= 0
			local lamp = B.part(f, Vector3.new(1.5, 0.4, 3), cf * CFrame.new(0, ts.h - 0.3, z), {
				name = "TunnelLamp",
				color = if lit then LAMP else C.DarkSteel,
				mat = if lit then M.Neon else M.Metal,
				canCollide = false,
			})
			if lit then
				local l = Instance.new("PointLight")
				l.Color, l.Range, l.Brightness = LAMP, 22, 0.9
				l.Parent = lamp
			end
		end
		-- a derailed car lying across the track
		local car = cf
			* CFrame.new(0, 4.5, t.wreck - mid)
			* CFrame.Angles(0, math.rad(if i == 1 then 12 else -9), math.rad(if i == 1 then 8 else -6))
		B.part(f, Vector3.new(9, 9, 34), car, { name = "MetroCar", color = C.Steel, mat = M.Metal })
		B.part(
			f,
			Vector3.new(9.2, 2, 34.2),
			car * CFrame.new(0, 1, 0),
			{ name = "CarStripe", color = C.Amber, mat = M.Plastic }
		)
		for wz = -12, 12, 6 do
			B.part(f, Vector3.new(9.4, 2.6, 3.6), car * CFrame.new(0, 2.2, wz), {
				name = "CarWindow",
				color = C.Black,
				mat = Enum.Material.Glass,
			})
		end
		-- flooded stretch: dirty water you wade through (slows and burns)
		local fl = t.flood
		local flLen = fl[2] - fl[1]
		local water =
			B.part(f, Vector3.new(ts.w, 1.2, flLen), o * CFrame.new(t.x, 0.6, (fl[1] + fl[2]) / 2), {
				name = "FloodWater",
				color = Color3.fromRGB(52, 66, 58),
				mat = Enum.Material.Glass,
				canCollide = false,
				tag = "HazardWater",
			})
		water.Transparency = 0.3
		-- portal frame with the line number at the open north end
		B.part(f, Vector3.new(ts.w + 6, 4, 3), o * CFrame.new(t.x, ts.h + 2, t.z1), {
			name = "Portal",
			color = C.Concrete,
			mat = M.Concrete,
		})
		Kits.sign(
			f,
			o * CFrame.new(t.x + ts.w / 2 + 5, 0, t.z1 + 4),
			if i == 1 then "poi.metroline1" else "poi.metroline2"
		)
	end

	-- elevated viaduct on pillars along the north edge (walk underneath)
	local v = ex.viaduct
	local deck = { name = "Viaduct", color = C.Concrete, mat = M.Concrete }
	B.part(f, Vector3.new(v.to - v.from, 2, 12), o * CFrame.new((v.from + v.to) / 2, v.height, v.z), deck)
	for _, dz in { -2.5, 2.5 } do
		B.part(
			f,
			Vector3.new(v.to - v.from, 0.4, 0.4),
			o * CFrame.new((v.from + v.to) / 2, v.height + 1.2, v.z + dz),
			{
				name = "Rail",
				color = C.DarkSteel,
				mat = M.Metal,
			}
		)
	end
	for x = v.from + v.every / 2, v.to, v.every do
		B.part(f, Vector3.new(3, v.height - 1, 3), o * CFrame.new(x, (v.height - 1) / 2, v.z), {
			name = "Pillar",
			color = C.Concrete:Lerp(C.Black, 0.15),
			mat = M.Concrete,
		})
	end

	-- stair wells: railings around a dark opening with steps going down out of sight
	for _, s in ex.stairs do
		local cf = o * CFrame.new(s[1], 0, s[2])
		B.part(f, Vector3.new(8, 0.3, 14), cf * CFrame.new(0, 0.2, 0), {
			name = "StairWell",
			color = C.Black,
			mat = M.Plastic,
			canCollide = false,
		})
		for k = 1, 4 do
			B.part(f, Vector3.new(7.6, 0.2, 2.5), cf * CFrame.new(0, 0.31, -7 + k * 2.6), {
				name = "Step",
				color = C.Concrete:Lerp(C.Black, k * 0.18),
				mat = M.Concrete,
				canCollide = false,
			})
		end
		for sx = -1, 1, 2 do
			B.part(
				f,
				Vector3.new(0.3, 3, 14),
				cf * CFrame.new(sx * 4.2, 1.5, 0),
				{ name = "Railing", color = C.Steel, mat = M.Metal }
			)
		end
		B.part(
			f,
			Vector3.new(8.6, 3, 0.3),
			cf * CFrame.new(0, 1.5, 7),
			{ name = "Railing", color = C.Steel, mat = M.Metal }
		)
		Kits.lamp(f, cf * CFrame.new(5, 0, -8), LAMP)
	end
	return zone
end

return ZoneL
