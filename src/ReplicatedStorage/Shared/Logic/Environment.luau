--!strict
-- Phase E7 pure rules for regional hazards (Config.Environment). No Instances.
local E = {}

export type ColdInput = { warm: boolean, night: boolean, weather: string }

-- Warmth after `dt` seconds. Warm = near heat, indoors, sheltered or in a vehicle.
function E.warmth(cfg: any, current: number, input: ColdInput, dt: number): number
	if input.warm then
		return math.min(cfg.max, current + cfg.regen * dt)
	end
	local mult = (input.night and cfg.nightMult or 1) * (cfg.weatherMult[input.weather] or 1)
	return math.max(0, current - cfg.drain * mult * dt)
end

function E.freezing(current: number): boolean
	return current <= 0
end

-- Seconds until freezing from `current` warmth in the given conditions (for HUD/tests); math.huge when warm.
function E.timeToFreeze(cfg: any, current: number, input: ColdInput): number
	if input.warm then
		return math.huge
	end
	local rate = cfg.drain * (input.night and cfg.nightMult or 1) * (cfg.weatherMult[input.weather] or 1)
	return current / rate
end

-- Point inside an oriented box given its CFrame and size (water volumes may be rotated).
function E.inBox(cf: CFrame, size: Vector3, pos: Vector3, pad: number?): boolean
	local l = cf:PointToObjectSpace(pos)
	local p = pad or 0
	return math.abs(l.X) <= size.X / 2 + p
		and math.abs(l.Z) <= size.Z / 2 + p
		and math.abs(l.Y) <= size.Y / 2 + p
end

-- Combined walk-speed multiplier from hazards.
function E.speedMult(env: any, freezing: boolean, wading: boolean): number
	local m = 1
	if freezing then
		m *= env.cold.freezeSpeed
	end
	if wading then
		m *= env.water.slow
	end
	return m
end

return E
