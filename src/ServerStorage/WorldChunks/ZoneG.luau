--!strict
-- Lakeside Dam (Dawn Protocol blockout): the dam wall with a walkway and spillway, the reservoir behind it,
-- control house (Dawn beacon), pump houses, lakeside inn, boat house. Layout data in Config.ZoneLayouts.G.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneG = {}

function ZoneG.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "G")
	local ex = Config.get("ZoneLayouts").G.extras
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local d = ex.dam
	B.part(
		zone,
		Vector3.new(d.length, d.height, d.thickness),
		o * CFrame.new(0, d.height / 2, d.z),
		{ name = "DamWall", color = C.Concrete, mat = M.Concrete }
	)
	B.part(
		zone,
		Vector3.new(d.length, 1, 8),
		o * CFrame.new(0, d.height + 0.5, d.z + d.thickness / 2 - 4),
		{ name = "Walkway", color = C.DarkSteel, mat = Enum.Material.DiamondPlate }
	)
	for x = -d.length / 2 + 10, d.length / 2 - 10, 20 do
		B.part(
			zone,
			Vector3.new(0.4, 3, 0.4),
			o * CFrame.new(x, d.height + 2, d.z + d.thickness / 2 - 0.5),
			{ name = "Railing", color = C.Steel, mat = M.Metal }
		)
	end
	-- spillway channel down the face
	B.part(
		zone,
		Vector3.new(30, d.height, 4),
		o * CFrame.new(0, d.height / 2, d.z + d.thickness / 2 + 2) * CFrame.Angles(math.rad(-10), 0, 0),
		{
			name = "Spillway",
			color = Color3.fromRGB(60, 90, 110),
			mat = Enum.Material.Glass,
			canCollide = false,
			transparency = 0.3,
		}
	)
	local r = ex.reservoir
	local water = B.part(
		zone,
		Vector3.new(r[3], 0.6, r[4]),
		o * CFrame.new(r[1], d.height - 8, r[2]),
		{
			name = "Reservoir",
			color = Color3.fromRGB(40, 60, 70),
			mat = Enum.Material.Glass,
			canCollide = false,
		}
	)
	water.Transparency = 0.2
	-- stairs up the dam's downstream side
	for i = 0, 19 do
		B.part(
			zone,
			Vector3.new(8, 1, 3),
			o * CFrame.new(d.length / 2 - 12, 1.5 + i * 3, d.z + d.thickness / 2 + 2 + (19 - i) * 3),
			{ name = "Stair", color = C.Steel, mat = M.Metal }
		)
	end
	return zone
end

return ZoneG
