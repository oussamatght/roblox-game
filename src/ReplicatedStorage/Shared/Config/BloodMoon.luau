--!strict
-- Phase E59: some nights the moon turns red (BloodMoonService, BloodMoonController). What dies gets up again unless
-- the head is hit or nothing is left of it. More infected, better pay.
return {
	schema = {
		first = "number",
		chance = "number",
		gap = "number",
		rise = "table",
		speed = "number",
		pay = "number",
		crowd = "number",
		bodies = "table",
		reward = "table",
		sky = "table",
	},
	data = {
		first = 2, -- never on the first night of a server
		chance = 0.35, -- per night after that
		gap = 4, -- and at the latest after this many nights
		rise = {
			chance = 0.55,
			after = { 3.5, 6 }, -- seconds on the ground; less than Mayhem.corpse.seconds
			hp = 0.5,
			pay = 0.4, -- a second kill pays less, so nobody farms one body
			tiers = { normal = true },
			range = 130, -- only near players
		},
		speed = 1.1,
		pay = 1.5, -- credits and XP of what spawns during the red night
		crowd = 1.4, -- how many may gather around a player
		bodies = { alive = 0.85, range = 1.6 }, -- bodies on the ground: nearly all of them pretend, and notice you sooner
		reward = { credits = 500, xp = 400, share = 0.6 }, -- for being outside this share of the night, alive at dawn
		sky = {
			moon = { 255, 38, 20 },
			size = 260,
			distance = 1500,
			height = 0.42, -- how high it stands (0 = horizon, 1 = overhead)
			air = { 120, 26, 20 },
			ambient = { 205, 118, 106 },
			tint = { 255, 186, 176 },
			light = 1.6, -- extra moonlight: you can see what comes for you
			density = 0.3,
			haze = 1.6,
			fade = 0.06, -- per quarter second
		},
	},
}
