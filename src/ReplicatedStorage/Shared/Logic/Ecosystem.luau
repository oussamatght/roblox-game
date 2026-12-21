--!strict
-- Phase E20: pure rules of the 20 infected ecosystems (Config/Ecosystems). Builds the full creature entries that
-- Config/Zombies publishes, and answers "which creature of world N stands in for this archetype".
local E = {}

local function round(n: number, step: number): number
	return math.floor(n / step + 0.5) * step
end

local function has(list: { string }, what: string): boolean
	return table.find(list, what) ~= nil
end
E.has = has

local RANGED = { "shard", "acid", "kite", "lob", "emp" }

-- Adds every creature and every new boss to `data` (base archetypes and region bosses are already in it).
function E.derive(eco: any, data: { [string]: any })
	for _, w in eco.worlds do
		local g = w.id - 1
		for _, c in w.creatures do
			local kin = data[c.kin]
			local t = eco.tiers[c.tier]
			local e = table.clone(kin)
			e.nameKey = "zombie." .. c.id
			e.descKey = "eco.ab." .. (c.abilities[1] or "none")
			e.world, e.kin, e.tier, e.art = w.id, c.kin, c.tier, c.art
			e.abilities = c.abilities
			e.signature = c.signature
			-- explicit numbers are final; inherited ones grow a little with the world
			e.hp = c.hp or round(math.max(kin.hp, t.minHp or 0) * (1 + eco.growth.hp * g), 5)
			e.damage = round(math.max(kin.damage, t.minDamage or 0) * (1 + eco.growth.damage * g), 1)
			e.attackCd =
				round(kin.attackCd * math.max(1 - eco.growth.cooldown * g, eco.growth.cooldownMin), 0.05)
			e.speed = c.speed or kin.speed
			e.armor = c.armor or kin.armor
			e.scale = c.scale or math.max(kin.scale, t.minScale or 0)
			if c.kin == "Crawler" and not c.scale then
				e.scale = eco.crawlerScale
			end
			e.weight = t.weight
			e.minThreat = if c.tier == "normal" then 1 else 2
			e.nightOnly = if c.nightOnly ~= nil then c.nightOnly else kin.nightOnly
			local pay = t.reward * (1 + eco.growth.reward * g)
			e.xp = round(math.max(kin.xp, t.minXp or 0) * pay, 1)
			e.credits = round(math.max(kin.credits, t.minXp or 0) * 0.8 * pay, 1)
			e.lootChance = t.loot
			if c.plates == 0 then
				e.plates, e.plateHp, e.special = nil, nil, "none"
			end
			-- ranged abilities replace the archetype's puddle spit: they fight at arm's length otherwise
			if kin.special == "spit" then
				for _, a in RANGED do
					if has(c.abilities, a) then
						e.special, e.attackRange, e.attackCd, e.poolDps = "none", 5, 1.4, nil
						break
					end
				end
			end
			e.weak = c.weak or w.weak
			e.resist = if w.resist ~= e.weak then w.resist else nil
			e.onHit = w.onHit
			local veh = c.vehicle
			if not veh then
				veh = { t.vehicle[1], t.vehicle[2] }
				if has(c.abilities, "fly") then
					veh[2] = eco.flyHeli
				else
					for _, a in RANGED do
						if has(c.abilities, a) then
							veh[2] = math.max(veh[2], eco.rangedHeli)
						end
					end
				end
			end
			e.vehicle = veh
			data[c.id] = e
		end
		local old = data[w.boss]
		if old then
			old.world, old.vehicle = w.id, { eco.tiers.boss.vehicle[1], eco.tiers.boss.vehicle[2] }
		end
	end
	for id, b in eco.bosses do
		local w = eco.worlds[b.world]
		local c = table.clone(data.Abomination)
		c.nameKey, c.descKey = "zombie." .. id, "zombie." .. id .. ".d"
		c.world, c.art, c.vehicle, c.deathStyle = b.world, b.art, b.vehicle, b.death
		c.hp, c.speed, c.damage, c.scale, c.phases = b.hp, b.speed, b.damage, b.scale, b.phases
		c.armor = b.armor
		c.attackRange, c.sight = 3.2 * b.scale, 170
		c.plates, c.plateHp = b.plates, b.plateHp
		c.weak, c.resist, c.onHit = w.weak, nil, w.onHit
		c.xp = 1500 + 100 * b.world
		c.credits = round(c.xp * 0.8, 10)
		c.abilities = {}
		data[id] = c
	end
	-- every other entry (base archetypes) gets its vehicle damage from its tier
	for _, e in data do
		if not e.vehicle then
			local t = eco.tiers[if e.tier == "elite" then "special" else e.tier]
			e.vehicle = { t.vehicle[1], t.vehicle[2] }
		end
		e.abilities = e.abilities or {}
	end
end

-- Creatures of a world that can spawn in the open (normal + special), by id.
function E.roster(eco: any, worldId: number): { any }
	local w = eco.worlds[worldId]
	local out = {}
	for _, c in if w then w.creatures else {} do
		if c.tier == "normal" or c.tier == "special" then
			table.insert(out, c)
		end
	end
	return out
end

function E.ofTier(eco: any, worldId: number, tier: string): { string }
	local out = {}
	for _, c in eco.worlds[worldId].creatures do
		if c.tier == tier then
			table.insert(out, c.id)
		end
	end
	return out
end

-- The local stand-in for a base archetype ("Runner" in Frostbite -> Ski Patrol). `roll` is 0..1. nil = keep as asked
-- (bosses, creatures that already belong to a world, story types such as the Mimic).
function E.localType(eco: any, zombies: any, typeId: string, worldId: number, roll: number): string?
	local z = zombies[typeId]
	local w = eco.worlds[worldId]
	if not z or not w or z.world or z.tier == "boss" or typeId == "Mimic" then
		return nil
	end
	local same, tier = {}, {}
	for _, c in w.creatures do
		local big = c.tier == "miniboss"
		if big == (z.tier == "miniboss") then
			if c.kin == typeId then
				table.insert(same, c.id)
			end
			if big or (c.tier == "special") == (z.tier ~= "normal") then
				table.insert(tier, c.id)
			end
		end
	end
	local list = if #same > 0 then same else tier
	return list[math.clamp(math.floor(roll * #list) + 1, 1, #list)]
end

-- world hosted by an open-world zone
function E.worldOfZone(eco: any, zone: string?): number?
	for _, w in eco.worlds do
		if zone and w.zone == zone then
			return w.id
		end
	end
	return nil
end

-- Damage type of a hit: "explosive" | "fire" | "shock" | "poison" | "melee" | "bullet"
function E.damageType(info: any, types: { [string]: string }): string
	if not info then
		return "bullet"
	end
	if info.explosive then
		return "explosive"
	end
	if info.burn then
		return "fire"
	end
	if info.melee then
		return "melee"
	end
	return types[info.weapon or ""] or "bullet"
end

function E.affinity(cfg: any, kind: string, mult: { weak: number, resist: number }): number
	return if cfg.weak == kind then mult.weak elseif cfg.resist == kind then mult.resist else 1
end

return E
