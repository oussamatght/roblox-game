--!strict
-- Ironworks: steel mill (Juggernaut arena), foundry, fuel depot, rail yard with freight cars, warehouses, housing,
-- smokestacks, forward outpost. Layout data in Config.ZoneLayouts.C.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneC = {}

function ZoneC.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "C")
	local ex = Config.get("ZoneLayouts").C.extras
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	for _, t in ex.fuelTanks do
		local tank = B.cylinder(
			zone,
			7,
			14,
			o * CFrame.new(t[1], 7, t[2]),
			{ name = "FuelTank", color = C.White, mat = M.Metal }
		)
		tank:SetAttribute("Explosive", true)
	end
	-- rail line with freight cars
	local r = ex.rails
	for _, dz in { -2.5, 2.5 } do
		B.part(
			zone,
			Vector3.new(r.length, 0.4, 0.4),
			o * CFrame.new(0, 0.2, r.z + dz),
			{ name = "Rail", color = C.DarkSteel, mat = M.Metal }
		)
	end
	for x = -r.length / 2, r.length / 2, 6 do
		B.part(
			zone,
			Vector3.new(1, 0.3, 8),
			o * CFrame.new(x, 0.1, r.z),
			{ name = "Sleeper", color = C.Wood, mat = M.Wood, canCollide = false }
		)
	end
	for k = 0, 5 do
		Kits.container(
			zone,
			o * CFrame.new(-180 + k * 15, 1, r.z) * CFrame.Angles(0, math.rad(90), 0),
			k % 2 == 0 and C.Rust or C.DarkOlive
		)
	end
	-- smokestacks
	for _, s in ex.stacks do
		B.cylinder(
			zone,
			4,
			60,
			o * CFrame.new(s[1], 30, s[2]),
			{ name = "Smokestack", color = C.Rust, mat = M.Brick }
		)
	end
	return zone
end

return ZoneC
