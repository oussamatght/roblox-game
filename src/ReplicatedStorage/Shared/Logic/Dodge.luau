--!strict
-- H9: rules of the dodge, shared by server, client and tests.
local D = {}

export type Rules = { wait: number, hurt: { [string]: number } }

-- where to: the way the player walks, or straight back when standing still. Always flat, always length 1.
function D.way(move: Vector3, look: Vector3): Vector3
	local flat = move * Vector3.new(1, 0, 1)
	if flat.Magnitude > 0.05 then
		return flat.Unit
	end
	local back = -look * Vector3.new(1, 0, 1)
	return if back.Magnitude > 0.05 then back.Unit else Vector3.zAxis
end

function D.ready(rules: Rules, last: number?, now: number): boolean
	return last == nil or now - last >= rules.wait
end

-- what share of a blow lands
function D.share(rules: Rules, cause: string, untilTime: any, now: number): number
	if typeof(untilTime) ~= "number" or untilTime <= now then
		return 1
	end
	return rules.hurt[cause] or 1
end

return D
