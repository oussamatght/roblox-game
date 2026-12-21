--!strict
-- Phase E20: how infected damage vehicles. Per-creature values ({tank, heli} per hit) live in Config/Ecosystems and
-- Config/Zombies; they are written for a 1000 HP hull and scaled to the real hull. Fictional balance numbers.
return {
	schema = {
		baseline = "number",
		class = "table",
		armorShare = "number",
		perExtraPlayer = "number",
		capPerSecond = "number",
		attackerCooldown = "number",
		boss = "table",
		airborne = "number",
		hinder = "table",
	},
	data = {
		baseline = 1000,
		-- light hulls tear faster than tanks; bikes do not protect the rider at all (hits go to the rider)
		class = { tracked = 1, wheeled = 1.25, bike = 1.5, heli = 1, plane = 1 },
		armorShare = 0.35, -- share of the hull's bullet armour (and the pilot's AirArmor perk) that also stops claws
		perExtraPlayer = 0.05, -- co-op difficulty
		capPerSecond = 0.09, -- a crowd can never take more than this share of the hull per second
		attackerCooldown = 0.3, -- seconds before the same attacker can hurt the same hull again (server check)
		-- boss attacks that hit an occupied vehicle: the boss's {tank, heli} value x (hit / reference); cooldown = seconds
		boss = { reference = 50, min = 0.4, max = 1.6, cooldown = 0.5 },
		airborne = 14, -- studs above the ground: from here only fliers, ranged attacks and bosses can reach a helicopter
		hinder = { min = 0.15, airMin = 0.5 }, -- engine power left when stalled (aircraft keep enough to land)
	},
}
