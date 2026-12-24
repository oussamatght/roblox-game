--!strict
-- Phase E59: how strong a returning enemy is, what it learns and what that does to a hit. Pure maths, the numbers
-- are in Config/Nemesis.
local N = {}

-- type = its creature, name = 1..names, rank = 1..max, trait = what it learned ("" = nothing yet)
export type Record = { type: string, name: number, rank: number, trait: string }

N.KINDS = { "head", "body", "legs", "blast", "melee", "crush" }

-- what kind of hit was this? info = the damage info of CombatService (zone is filled in by ZombieService)
function N.kind(info: any): string
	if not info then
		return "body"
	elseif info.blast or info.explosive then
		return "blast"
	elseif info.weapon == "crush" then
		return "crush"
	elseif info.melee then
		return "melee"
	elseif info.headshot then
		return "head"
	elseif info.zone == "legs" then
		return "legs"
	end
	return "body"
end

function N.factor(range: { number }, rank: number): number
	return range[1] + range[2] * (rank - 1)
end

-- damage that arrives, for a creature that learned `trait`
function N.resist(cfg: any, trait: string, info: any, amount: number): number
	if trait == "" or trait == "legs" or N.kind(info) ~= trait then
		return amount
	end
	return amount * cfg.traits[trait]
end

-- the kind of damage it suffered most; keeps what it knows when nothing hurt it
function N.learn(tally: { [string]: number }, known: string): string
	local best, most = known, 0
	for _, k in N.KINDS do
		if (tally[k] or 0) > most then
			best, most = k, tally[k]
		end
	end
	return best
end

-- a saved record may be old or broken: returns a clean one, or nil when its creature is gone
function N.clean(cfg: any, roster: any, r: any): Record?
	if type(r) ~= "table" or type(r.type) ~= "string" or not roster[r.type] then
		return nil
	end
	if not cfg.tiers[roster[r.type].tier] then
		return nil
	end
	local function whole(v: any, max: number): number
		return if type(v) == "number" and v == v then math.clamp(math.floor(v), 1, max) else 1
	end
	local trait = if type(r.trait) == "string" and cfg.traits[r.trait] then r.trait else ""
	return {
		type = r.type,
		name = whole(r.name, cfg.names),
		rank = whole(r.rank, cfg.rank.max),
		trait = trait,
	}
end

return N
