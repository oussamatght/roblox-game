--!strict
local Z = {}

-- Returns zone id containing (x, z), preferring the smallest rectangle on overlap.
function Z.zoneAt(zones: { [string]: any }, x: number, z: number): string?
	local best, bestArea = nil, math.huge
	for id, zone in zones do
		local hx, hz = zone.size[1] / 2, zone.size[2] / 2
		if math.abs(x - zone.center[1]) <= hx and math.abs(z - zone.center[2]) <= hz then
			local area = zone.size[1] * zone.size[2]
			if area < bestArea then
				best, bestArea = id, area
			end
		end
	end
	return best
end

function Z.isSafe(zones: { [string]: any }, x: number, z: number): boolean
	local id = Z.zoneAt(zones, x, z)
	return id ~= nil and zones[id].safe == true
end

return Z
