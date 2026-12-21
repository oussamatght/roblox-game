--!strict
-- Pure combat math: damage falloff, fire interval, spread, shot admission. No Roblox instances involved.
local Combat = {}

export type WeaponCfg = {
	damage: number,
	headMult: number,
	rpm: number,
	mag: number,
	falloffStart: number,
	falloffEnd: number,
	falloffMin: number,
	pellets: number?,
	pen: number?,
	spread: number,
	adsSpread: number,
	range: number,
}

function Combat.interval(rpm: number): number
	return 60 / rpm
end

-- Damage after range falloff, headshot multiplier and target armor. armor in [0,1): fraction reduced unless penetrated.
function Combat.damage(cfg: WeaponCfg, distance: number, headshot: boolean, armor: number?): number
	local d = cfg.damage
	if distance > cfg.falloffStart then
		local span = math.max(cfg.falloffEnd - cfg.falloffStart, 1)
		local f = math.clamp((distance - cfg.falloffStart) / span, 0, 1)
		d *= 1 - f * (1 - cfg.falloffMin)
	end
	if headshot then
		d *= cfg.headMult
	end
	local a = armor or 0
	if a > 0 then
		local pen = cfg.pen or 0 -- penetration 0..1 cancels armor
		d *= 1 - a * math.clamp(1 - pen, 0, 1)
	end
	return math.max(d, 0)
end

-- Cone half-angle (radians) for a shot. moving/airborne add penalties; ads uses the tight spread.
function Combat.spread(
	cfg: WeaponCfg,
	ads: boolean,
	moving: boolean,
	airborne: boolean,
	recoilHeat: number
): number
	local s = ads and cfg.adsSpread or cfg.spread
	if moving then
		s *= 1.5
	end
	if airborne then
		s *= 2.5
	end
	return math.rad(s * (1 + recoilHeat * 0.5))
end

export type ShotState = { lastShot: number, ammo: number, reloadingUntil: number }

-- Server-side gate. `tolerance` forgives network jitter (0.9 = allow 10% early).
function Combat.admit(state: ShotState, cfg: WeaponCfg, now: number, tolerance: number): (boolean, string?)
	if now < state.reloadingUntil then
		return false, "reloading"
	end
	if state.ammo <= 0 then
		return false, "empty"
	end
	if now - state.lastShot < Combat.interval(cfg.rpm) * tolerance then
		return false, "rate"
	end
	return true, nil
end

return Combat
