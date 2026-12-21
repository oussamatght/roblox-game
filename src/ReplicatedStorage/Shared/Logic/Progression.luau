--!strict
-- Pure XP curve logic.
local P = {}

export type Cfg = { maxLevel: number, baseXp: number, growth: number }

-- XP required to go from `level` to `level + 1`. Returns math.huge at max level.
function P.xpForLevel(cfg: Cfg, level: number): number
	if level >= cfg.maxLevel then
		return math.huge
	end
	return math.floor(cfg.baseXp * cfg.growth ^ (level - 1))
end

function P.totalXpToReach(cfg: Cfg, level: number): number
	local sum = 0
	for l = 1, level - 1 do
		sum += P.xpForLevel(cfg, l)
	end
	return sum
end

-- Returns newLevel, newXp, levelsGained.
function P.addXp(cfg: Cfg, level: number, xp: number, gain: number): (number, number, number)
	if gain <= 0 then
		return level, xp, 0
	end
	xp += gain
	local gained = 0
	while level < cfg.maxLevel do
		local need = P.xpForLevel(cfg, level)
		if xp < need then
			break
		end
		xp -= need
		level += 1
		gained += 1
	end
	if level >= cfg.maxLevel then
		xp = 0
	end
	return level, xp, gained
end

return P
