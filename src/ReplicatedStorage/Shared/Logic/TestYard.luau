--!strict
-- E38 (production): is the free Vehicle Testing Yard open in this server? Studio always; live servers only when
-- Config/Vehicles.testYard.studioOnly is false. One rule for the world builder, the map POI and VehicleService.
local RunService = game:GetService("RunService")

local T = {}

function T.open(yard: any, isStudio: boolean?): boolean
	if type(yard) ~= "table" or not yard.enabled then
		return false
	end
	local studio = if isStudio == nil then RunService:IsStudio() else isStudio
	return studio or not yard.studioOnly
end

return T
