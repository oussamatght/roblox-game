--!strict
-- Phase E9: pure co-op rules (death penalties, respawn point, who may change the rules, teammate status).
local Coop = {}

-- Credits lost on death in a mode.
function Coop.creditLoss(mode: any, credits: number): number
	if credits <= 0 or mode.credits <= 0 then
		return 0
	end
	return math.min(math.floor(credits * mode.credits), mode.creditsMax)
end

-- Where to respawn: the nearest secured safe house to the death spot if the mode allows it, else nil (the Fort).
function Coop.respawnPoint(mode: any, deathPos: Vector3?, safehouses: { Vector3 }): Vector3?
	if not mode.safehouse or not deathPos or #safehouses == 0 then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, p in safehouses do
		local d = (p - deathPos).Magnitude
		if d < bestD then
			best, bestD = p, d
		end
	end
	return best
end

-- Who may change the server's death rules: anyone in Studio, else only the private server owner.
function Coop.canSetRules(isStudio: boolean, userId: number, privateOwnerId: number): boolean
	return isStudio or (privateOwnerId ~= 0 and userId == privateOwnerId)
end

-- Teammate status for the squad HUD: "dead" > "downed" > "vehicle" > "ok".
-- E40: who a player who gave up rejoins. Candidates that are not `ok` (dead, downed, in a trial, in a locked
-- world...) are skipped; a teammate in a boss fight comes first, then one in a mission, then the nearest.
export type RejoinCandidate = { key: any, ok: boolean, boss: boolean, mission: boolean, dist: number }
function Coop.pickRejoin(cands: { RejoinCandidate }): any?
	local best: RejoinCandidate? = nil
	local function rank(c: RejoinCandidate): number
		return if c.boss then 2 elseif c.mission then 1 else 0
	end
	for _, c in cands do
		if c.ok then
			if
				not best
				or rank(c) > rank(best :: RejoinCandidate)
				or (rank(c) == rank(best :: RejoinCandidate) and c.dist < (best :: RejoinCandidate).dist)
			then
				best = c
			end
		end
	end
	return best and best.key
end

function Coop.status(health: number, downed: boolean, seated: boolean): string
	if health <= 0 then
		return "dead"
	elseif downed then
		return "downed"
	elseif seated then
		return "vehicle"
	end
	return "ok"
end

return Coop
