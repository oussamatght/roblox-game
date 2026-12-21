--!strict
-- Achievement progress (pure). value(profile, def, ctx) -> current, target. ctx carries config tables the rules need
-- (Story collectibles, Reputation thresholds) so this stays testable without services.
local Shops = require(script.Parent.Shops)

local A = {}

local function count(t: { [any]: any }?): number
	local n = 0
	for _, v in t or {} do
		if v then
			n += 1
		end
	end
	return n
end

function A.value(p: any, def: any, ctx: any): (number, number)
	local k = def.kind
	if k == "stat" then
		return p.stats[def.stat] or 0, def.n
	elseif k == "level" then
		return p.level, def.n
	elseif k == "mission" then
		return p.story.missions[def.mission] and 1 or 0, 1
	elseif k == "boss" then
		return (p.stats.bosses and p.stats.bosses[def.boss]) and 1 or 0, 1
	elseif k == "collect" then
		local n = 0
		for _, c in ctx.collectibles do
			if c.kind == def.collect and p.story.collected[c.id] then
				n += 1
			end
		end
		return n, def.n
	elseif k == "ending" then
		return (p.story.endings and p.story.endings[def.ending]) and 1 or 0, 1
	elseif k == "endingsAll" then
		return count(p.story.endings), def.n
	elseif k == "zone" then
		return (p.stats.zones and p.stats.zones[def.zone]) and 1 or 0, 1
	elseif k == "rep" then
		return Shops.repRank(p, ctx.reputation, def.faction), def.n
	elseif k == "vehicles" then
		return count(p.owned.vehicles), def.n
	elseif k == "skills" then
		return count(p.skills.unlocked), def.n
	elseif k == "tutorial" then
		return p.story.tutorialDone and 1 or 0, 1
	elseif k == "owned" then
		return p.owned.vehicles[def.vehicle] and 1 or 0, 1
	end
	return 0, 1
end

function A.done(p: any, def: any, ctx: any): boolean
	local v, n = A.value(p, def, ctx)
	return v >= n
end

return A
