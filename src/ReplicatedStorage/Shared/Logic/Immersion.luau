--!strict
-- Phase E10: pure helpers for client immersion (footstep surfaces and cadence, wind, interior light states).
local I = {}

function I.surface(cfg: any, materialName: string, wading: boolean?): string
	if wading then
		return "water"
	end
	return cfg.surfaces[materialName] or "hard"
end

-- Studs between steps for a stance ("walk" | "crouch" | "sprint").
function I.stride(cfg: any, stance: string): number
	local f = cfg.footsteps
	if stance == "crouch" then
		return f.stride * f.crouchStride
	elseif stance == "sprint" then
		return f.stride * f.sprintStride
	end
	return f.stride
end

-- Wind vector for a weather state, zone and time (seconds). Direction slowly turns; strength gusts.
function I.wind(cfg: any, weather: string, zone: string?, t: number): Vector3
	local w = cfg.wind
	local base = (w.weather[weather] or w.weather.Clear) * (zone and w.zone[zone] or 1)
	if base <= 0 then
		return Vector3.zero
	end
	local gust = 1 + w.gust * math.sin(t * math.pi * 2 / w.gustPeriod)
	local a = t * 0.01
	return Vector3.new(math.cos(a), 0, math.sin(a)) * base * gust
end

-- Stable 0..1 value from a position (the same bulb always gets the same state on every client).
function I.hash(p: Vector3): number
	local h = math.floor(p.X * 73.13) * 31 + math.floor(p.Y * 19.7) * 17 + math.floor(p.Z * 41.3) * 7
	return (h % 1000) / 1000
end

-- Interior bulb state: "on" when its zone has power, else "dead" | "flicker" | "emergency" by its hash.
function I.lightState(cfg: any, zone: string?, gridPower: boolean, h: number): string
	local i = cfg.interior
	if zone and (table.find(i.poweredZones, zone) or (gridPower and table.find(i.gridZones, zone))) then
		return "on"
	end
	if h < i.dead then
		return "dead"
	elseif h < i.dead + i.flicker then
		return "flicker"
	end
	return "emergency"
end

return I
