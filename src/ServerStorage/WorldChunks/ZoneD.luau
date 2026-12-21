--!strict
-- Blackpine Forest: dense pines, ranger station, logging camp, cabins, cave mouth, the forgotten bunker where SIGNAL is
-- revealed, a lake, forward outpost. Layout data in Config.ZoneLayouts.D.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local B = require(MF.Build)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneD = {}

function ZoneD.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "D")
	local lake = Config.get("ZoneLayouts").D.extras.lake
	local o = CFrame.new(origin)
	local water = B.part(
		zone,
		Vector3.new(lake[3], 0.4, lake[4]),
		o * CFrame.new(lake[1], 0.05, lake[2]),
		{ name = "Lake", color = Color3.fromRGB(40, 60, 70), mat = Enum.Material.Glass, canCollide = false }
	)
	water.Transparency = 0.25
	return zone
end

return ZoneD
