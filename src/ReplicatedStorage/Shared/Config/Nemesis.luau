--!strict
-- Phase E59: the infected that killed you gets a name, comes back for you, and learns how you fight (Logic/Nemesis,
-- NemesisService, NemesisController). All numbers are fictional.
return {
	schema = {
		tiers = "table",
		names = "number",
		memory = "number",
		returns = "table",
		ring = "table",
		tick = "number",
		lost = "table",
		rank = "table",
		traits = "table",
		reward = "table",
		look = "table",
	},
	data = {
		tiers = { normal = true, special = true }, -- bosses and mini bosses have names already
		names = 12, -- nem.name.1 .. nem.name.12
		memory = 180, -- seconds between its last blow and your death (you may lie there bleeding for a while)
		returns = {
			first = { 80, 130 }, -- seconds after your death
			again = { 150, 260 }, -- after it lost you
			join = { 200, 320 }, -- after you join with an old enemy in your profile
		},
		ring = { 55, 80 }, -- studs from you, out of your sight when possible
		tick = 1.5,
		-- it gives up when you are this far away, or safe or dead, for this long
		lost = { distance = 260, seconds = 25 },
		-- factors at rank 1, and what every further rank adds
		rank = {
			max = 5,
			hp = { 3.5, 1.4 },
			damage = { 1.1, 0.08 },
			speed = { 1.06, 0.03 },
			size = { 1.12, 0.05 },
		},
		-- what it learned: the kind of damage that hurt it most (or that you deal most) counts this much from now on.
		-- legs = 0: they no longer give way. There is always another way to hurt it.
		traits = { head = 0.4, body = 0.65, legs = 0, blast = 0.35, melee = 0.4, crush = 0.3 },
		reward = { credits = { 400, 250 }, xp = { 300, 200 }, loot = 3, share = 0.4, range = 160 },
		look = { color = { 255, 45, 30 }, range = 130, light = 11 },
	},
}
