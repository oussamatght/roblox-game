--!strict
-- Phase E17: pure audio math for the mixer (Shared/Audio/Mix). No instances, so it is unit-tested.
--   curve(range, exponent, points) -> { [distance] = volume } for AudioEmitter:SetDistanceAttenuation
--   air(distance, range, cut)      -> dB of treble removed by distance (AudioEqualizer.HighGain)
--   gain(...)                      -> a bus's linear gain from its base gain, the sliders and ducking
local A = {}

-- Full volume up to range[1]; then inverse distance (^exponent) tapered so it reaches exactly 0 at range[2].
-- Points are spaced geometrically, so the near field (where the curve changes fastest) gets the most points.
function A.curve(range: { number }, exponent: number, points: number): { [number]: number }
	local near, far = range[1], range[2]
	local out: { [number]: number } = { [0] = 1, [near] = 1 }
	local n = math.max(points, 2)
	for i = 1, n - 1 do
		local d = near * (far / near) ^ (i / n)
		local taper = 1 - ((d - near) / (far - near)) ^ 2
		out[d] = math.clamp((near / d) ^ exponent * taper, 0, 1)
	end
	out[far] = 0
	return out
end

-- Treble cut in dB (negative) for a sound heard at `distance`: none inside the near range, `cut` at the far end.
function A.air(distance: number, range: { number }, cut: number): number
	local t = math.clamp((distance - range[1]) / (range[2] - range[1]), 0, 1)
	return cut * t
end

-- Linear gain of one bus: its base gain x every slider that scales it x master x duck.
function A.gain(
	bus: string,
	base: { [string]: number },
	sliders: { [string]: { string } },
	values: { [string]: number },
	master: number,
	duck: number
): number
	local g = (base[bus] or 1) * master
	for slider, buses in sliders do
		if table.find(buses, bus) then
			g *= values[slider] or 1
		end
	end
	if bus == "music" or bus == "ambience" then
		g *= duck
	end
	return g
end

-- Low-health / downed / shell-shock filter targets (dB) for the world bus: the strongest effect wins.
function A.muffle(
	cfg: any,
	healthFrac: number,
	downed: boolean,
	shockLeft: number -- 0..1, 1 = the blast just happened
): (number, number)
	local high, mid = 0, 0
	if downed then
		high, mid = cfg.hurt.downedHigh, cfg.hurt.downedMid
	elseif healthFrac < cfg.hurt.below then
		local t = 1 - healthFrac / cfg.hurt.below
		high, mid = cfg.hurt.high * t, cfg.hurt.mid * t
	end
	if shockLeft > 0 then
		high = math.min(high, cfg.shock.high * shockLeft)
		mid = math.min(mid, cfg.shock.mid * shockLeft)
	end
	return high, mid
end

return A
