--!strict
-- Phase E59: when the moon turns red and what gets up again. Pure maths, the numbers are in Config/BloodMoon.
local B = {}

-- night = how many nights this server has seen (this one included); since = nights since the last red one
function B.due(cfg: any, night: number, since: number, roll: number): boolean
	if night < cfg.first then
		return false
	end
	return since >= cfg.gap or roll < cfg.chance
end

-- does it get up again? Never after a hit in the head, an explosion or a vehicle, and only once
function B.rises(cfg: any, tier: string, risen: boolean, info: any, roll: number): boolean
	if risen or not cfg.rise.tiers[tier] then
		return false
	end
	if info and (info.headshot or info.blast or info.explosive or info.weapon == "crush") then
		return false
	end
	return roll < cfg.rise.chance
end

return B
