--!strict
-- Pure Fort Sentinel rules (Phase E4). `cfg` is Config.FortDefense.
local F = {}

-- the fort is shared: the best tier among the players present counts (0 when nobody has it)
function F.sharedTier(tiers: { number }): number
	local best = 0
	for _, t in tiers do
		if t > best then
			best = t
		end
	end
	return best
end

function F.defenseTier(cfg: any, tier: number): any
	return cfg.tiers[math.clamp(math.floor(tier), 0, 3)]
end

function F.gateHp(cfg: any, defenseTier: number): number
	return cfg.siege.gateHp + cfg.siege.gateHpPerDefenseTier * math.max(0, defenseTier)
end

function F.warnSeconds(cfg: any, radioTier: number): number
	return cfg.siege.warnSeconds + cfg.siege.warnPerRadioTier * math.max(0, radioTier)
end

function F.waveSize(wave: { [string]: number }): number
	local n = 0
	for _, c in wave do
		n += c
	end
	return n
end

-- can an assault start now?
function F.canSiege(
	cfg: any,
	now: number,
	lastEnd: number,
	startedAt: number,
	night: boolean,
	playersInFort: number
): boolean
	local s = cfg.siege
	if playersInFort < 1 then
		return false
	end
	if s.nightOnly and not night then
		return false
	end
	if now - startedAt < s.firstDelay then
		return false
	end
	return now - lastEnd >= s.interval
end

-- obstacle course: next checkpoint index after standing at pos (x, z); returns the new index (unchanged if not reached)
function F.courseStep(cfg: any, index: number, x: number, z: number): number
	local cp = cfg.course.checkpoints[index]
	if not cp then
		return index
	end
	local dx, dz = x - cp.x, z - cp.z
	if dx * dx + dz * dz <= cfg.course.radius * cfg.course.radius then
		return index + 1
	end
	return index
end

function F.courseDone(cfg: any, index: number): boolean
	return index > #cfg.course.checkpoints
end

-- rewards are rate limited per player; returns true when a reward should be paid
function F.rewardDue(lastPaid: number?, now: number, cooldown: number): boolean
	return lastPaid == nil or now - lastPaid >= cooldown
end

-- drill scoring: elite drills count headshots double
function F.drillPoints(headshot: boolean, elite: boolean): number
	if headshot then
		return elite and 4 or 2
	end
	return 1
end

-- stars for a tier plaque, e.g. tier 2 of 3 -> "★★☆"
function F.stars(tier: number, max: number): string
	return string.rep("★", tier) .. string.rep("☆", math.max(0, max - tier))
end

return F
