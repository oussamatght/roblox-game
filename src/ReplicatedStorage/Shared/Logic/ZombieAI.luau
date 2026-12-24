--!strict
-- Pure AI decision helpers: state transitions, perception math, tick LOD. No Instances needed.
local AI = {}

export type Inputs = {
	hp: number,
	stunned: boolean,
	seesTarget: boolean,
	heardNoise: boolean,
	inAttackRange: boolean,
	lostFor: number,
	loseAfter: number,
	special: boolean,
	fleeing: boolean,
	arrivedInvestigate: boolean,
	idleFor: number,
}

-- States: Idle, Wander, Investigate, Alert, Chase, Attack, Stunned, Flee, Special, Dead
function AI.nextState(state: string, i: Inputs): string
	if i.hp <= 0 then
		return "Dead"
	end
	if i.stunned then
		return "Stunned"
	end
	if i.fleeing then
		return "Flee"
	end
	if i.special then
		return "Special"
	end
	if i.seesTarget then
		if i.inAttackRange then
			return "Attack"
		end
		return (state == "Idle" or state == "Wander" or state == "Investigate") and "Alert" or "Chase"
	end
	if state == "Attack" or state == "Chase" or state == "Alert" then
		return i.lostFor > i.loseAfter and "Investigate" or "Chase"
	end
	if i.heardNoise then
		return "Investigate"
	end
	if state == "Investigate" then
		return i.arrivedInvestigate and "Idle" or "Investigate"
	end
	if state == "Stunned" or state == "Flee" or state == "Special" then
		return "Idle"
	end
	if state == "Idle" and i.idleFor > 4 then
		return "Wander"
	end
	if state == "Wander" and i.idleFor > 10 then
		return "Idle"
	end
	return state
end

function AI.inSightCone(forward: Vector3, toTarget: Vector3, fovDeg: number, range: number): boolean
	local d = toTarget.Magnitude
	if d > range then
		return false
	end
	if d < 6 then
		return true -- very close: always noticed
	end
	return forward:Dot(toTarget.Unit) >= math.cos(math.rad(fovDeg / 2))
end

function AI.canHear(distance: number, noiseRadius: number, hearingMult: number): boolean
	return distance <= noiseRadius * hearingMult
end

-- E55: who keeps thinking although no player is near: Gate Assault attackers, a boss in its fight, and anyone who heard
-- something a moment ago (they walk toward it)
function AI.staysAwake(besieging: boolean, tier: string?, sinceNoise: number?): boolean
	return besieging or tier == "boss" or (sinceNoise ~= nil and sinceNoise < 6)
end

-- Seconds between AI ticks for a zombie at `distance` from the nearest player. nil = sleep.
function AI.tickInterval(distance: number, sleepDistance: number): number?
	if distance > sleepDistance then
		return nil
	elseif distance < 45 then
		return 0.1
	elseif distance < 110 then
		return 0.25
	end
	return 0.5
end

-- Perpendicular flank offset for Runners so a pack approaches from different angles.
function AI.flankOffset(zombieId: number, toTarget: Vector3, distance: number): Vector3
	if distance < 22 or toTarget.Magnitude < 1 then
		return Vector3.zero
	end
	local side = (zombieId % 2 == 0) and 1 or -1
	local perp = Vector3.new(-toTarget.Z, 0, toTarget.X).Unit
	return perp * side * math.min(14, distance * 0.3)
end

-- E47: a body's own walking pace (mean 1, so the balance does not move)
function AI.pace(zombieId: number, spread: number): number
	return 1 + ((zombieId * 0.618034) % 1 * 2 - 1) * spread
end

-- E47: the dead do not walk ruler-straight lines: a slow side-to-side drift off the path that fades out near the prey
function AI.weave(zombieId: number, toTarget: Vector3, distance: number, now: number, cfg: any): Vector3
	local flat = Vector3.new(toTarget.X, 0, toTarget.Z)
	if distance <= cfg.weaveMin or flat.Magnitude < 1 then
		return Vector3.zero
	end
	local perp = Vector3.new(-flat.Z, 0, flat.X).Unit
	local fade = math.min(1, (distance - cfg.weaveMin) / cfg.weaveMin)
	return perp * math.sin(now * cfg.weaveSpeed + zombieId * 2.4) * cfg.weave * fade
end

-- E47: speed after `dt` seconds of walking: a body starts at part of its pace and builds up
function AI.buildUp(current: number, want: number, dt: number, cfg: any): number
	if want <= current then
		return want
	end
	return math.min(want, math.max(current, want * cfg.startFrac) + want * cfg.accel * dt)
end

return AI
