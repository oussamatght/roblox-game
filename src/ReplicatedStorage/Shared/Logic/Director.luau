--!strict
-- Echo Director: tension cycle BuildUp -> Peak -> Relief. Returns a spawn pressure in [0, 1.5].
local D = {}

export type State = { phase: string, t: number, peakT: number }
export type Inputs = {
	sinceCombat: number,
	ammoFraction: number,
	missionStage: number,
	playerCount: number,
	inSafe: boolean,
}

function D.new(): State
	return { phase = "Relief", t = 0, peakT = 0 }
end

local DURATION = { BuildUp = 60, Peak = 35, Relief = 45 }

-- Team strength (0..1): more ammo = stronger = more pressure. Mission stage nudges difficulty up.
function D.pressure(s: State, i: Inputs): number
	if i.inSafe then
		return 0
	end
	local base = ({ BuildUp = 0.55, Peak = 1.2, Relief = 0.15 })[s.phase]
	local strength = 0.6 + 0.4 * math.clamp(i.ammoFraction, 0, 1)
	local stage = 1 + math.min(i.missionStage, 10) * 0.03
	return math.clamp(base * strength * stage, 0, 1.5)
end

function D.step(s: State, dt: number, i: Inputs): State
	s.t += dt
	local limit = DURATION[s.phase]
	-- recent heavy combat shortens peak and moves us to relief earlier
	if s.phase == "Peak" and i.sinceCombat > 20 then
		limit = 0
	end
	if s.phase == "Relief" and i.sinceCombat > 90 then
		limit = 0 -- long quiet spell: ramp back up sooner
	end
	if s.t >= limit then
		s.t = 0
		s.phase = s.phase == "BuildUp" and "Peak" or (s.phase == "Peak" and "Relief" or "BuildUp")
	end
	return s
end

-- Cap on simultaneous zombies given player count and measured server frame time (EMA seconds).
function D.activeCap(base: number, players: number, frameTime: number): number
	local cap = base * math.clamp(0.5 + players * 0.15, 0.5, 1.4)
	if frameTime > 1 / 40 then
		cap *= 0.6
	elseif frameTime > 1 / 50 then
		cap *= 0.8
	end
	return math.max(4, math.floor(cap))
end

return D
