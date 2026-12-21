--!strict
-- 30 minute cycle: day (ClockTime 6 -> 18) lasts dayMin, night (18 -> 30) lasts nightMin.
local D = {}

function D.clock(elapsedSeconds: number, dayMin: number, nightMin: number): (number, boolean)
	local daySec, nightSec = dayMin * 60, nightMin * 60
	local t = elapsedSeconds % (daySec + nightSec)
	if t < daySec then
		return 6 + 12 * (t / daySec), false
	end
	return (18 + 12 * ((t - daySec) / nightSec)) % 24, true
end

return D
