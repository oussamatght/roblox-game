--!strict
-- Data-driven recoil: pattern entries {pitch, yaw} in degrees cycle with the shot index; recovery decays heat.
local R = {}

function R.kick(pattern: { { number } }, shotIndex: number, scale: number): (number, number)
	local e = pattern[((shotIndex - 1) % #pattern) + 1]
	return e[1] * scale, e[2] * scale
end

function R.heat(heat: number, dt: number, recoverPerSec: number, shot: boolean, perShot: number): number
	if shot then
		heat += perShot
	end
	return math.clamp(heat - recoverPerSec * dt, 0, 3)
end

return R
