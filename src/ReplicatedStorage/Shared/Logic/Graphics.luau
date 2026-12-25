--!strict
-- H6: which graphics preset is on. Pure.
local G = {}

local STEPS = { "low", "medium", "high", "ultra" }

export type Auto = {
	mediumFrom: number,
	highFrom: number,
	desktop: string,
	phone: string,
	slowFps: number,
	seconds: number,
	settle: number,
}

-- level = Roblox's quality slider, 0 = Automatic; down = steps taken because the picture was slow
function G.pick(choice: string, level: number, phone: boolean, down: number, auto: Auto): string
	if table.find(STEPS, choice) then
		return choice
	end
	local name = if level <= 0
		then (if phone then auto.phone else auto.desktop)
		elseif level >= auto.highFrom then "high"
		elseif level >= auto.mediumFrom then "medium"
		else "low"
	return STEPS[math.max(1, (table.find(STEPS, name) or 1) - down)]
end

-- seconds the picture has been slow; true = go one preset down now
function G.slow(held: number, fps: number, dt: number, auto: Auto): (number, boolean)
	local h = if fps < auto.slowFps then held + dt else math.max(0, held - dt * 2)
	if h >= auto.seconds then
		return 0, true
	end
	return h, false
end

return G
