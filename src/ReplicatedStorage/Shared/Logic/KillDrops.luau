--!strict
-- Phase E27: pure rules for kill drops (Config/KillDrops). No Instances: used by KillDropService, LootService and tests.
local K = {}

-- How many pickups a kill of this tier leaves (0 = none). roll in [0, 1).
function K.count(cfg: any, tier: string, roll: number): number
	local chance = cfg.chance[tier] or cfg.chance.normal
	if roll >= chance then
		return 0
	end
	return cfg.count[tier] or cfg.count.normal or 1
end

-- Weighted choice from a map { id = weight } (keys sorted so a roll always gives the same answer).
function K.pickKind(kinds: { [string]: number }, roll: number): string
	local keys = {}
	local total = 0
	for k, w in kinds do
		table.insert(keys, k)
		total += w
	end
	table.sort(keys)
	local x = roll * total
	for _, k in keys do
		x -= kinds[k]
		if x < 0 then
			return k
		end
	end
	return keys[#keys]
end

-- Weighted choice from a list { { id, weight } }.
function K.pickItem(list: { any }, roll: number): string
	local total = 0
	for _, e in list do
		total += e.weight
	end
	local x = roll * total
	for _, e in list do
		x -= e.weight
		if x < 0 then
			return e.id
		end
	end
	return list[#list].id
end

-- Ammo types the player can use, the held gun's first, then the other carried guns' (no duplicates).
-- Returns { { ammoType, weaponId } }.
function K.ammoTypes(held: string?, slots: { [string]: string }, weapons: any): { { string } }
	local out: { { string } } = {}
	local seen: { [string]: boolean } = {}
	local function add(id: string?)
		local w = id and weapons[id]
		if w and w.kind ~= "melee" and w.ammoType and not seen[w.ammoType] then
			seen[w.ammoType] = true
			table.insert(out, { w.ammoType, id :: string })
		end
	end
	add(held)
	local names = {}
	for slot in slots do
		table.insert(names, slot)
	end
	table.sort(names)
	for _, slot in names do
		add(slots[slot])
	end
	return out
end

-- Rounds of ammo for a gun: a share of its magazine.
function K.ammoAmount(cfg: any, weapon: any, roll: number): number
	local m = cfg.ammo.mags
	local share = m[1] + (m[2] - m[1]) * roll
	return math.max(cfg.ammo.min, math.floor((weapon.mag or 0) * share + 0.5))
end

function K.cash(cfg: any, world: number, roll: number): number
	local c = cfg.cash
	local base = c.min + (c.max - c.min) * roll
	return math.max(1, math.floor(base * (1 + c.perWorld * math.max(0, world - 1)) + 0.5))
end

function K.scrap(cfg: any, roll: number): number
	local s = cfg.scrap
	return s.min + math.floor((s.max - s.min + 1) * roll * 0.9999)
end

-- Crate ammo of a type nobody in the loadout fires becomes the first usable type, same number of packs.
function K.fitAmmo(ammoCfg: any, from: string, amount: number, usable: { { string } }): (string, number)
	if #usable == 0 then
		return from, amount
	end
	for _, u in usable do
		if u[1] == from then
			return from, amount
		end
	end
	local to = usable[1][1]
	local packs = amount / ammoCfg[from].pack
	return to, math.max(1, math.floor(packs * ammoCfg[to].pack + 0.5))
end

return K
