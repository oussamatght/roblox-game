--!strict
-- Phase E16 (owner brief "make the game more fun"): arcade-style extras run by MayhemService / MayhemController.
-- Genre mechanics with this game's own names and look (no other game's names, art or sounds).
--   barrels : red fuel barrels (Kits.barrel explosive) can be shot; they blow up, hurt zombies AND nearby players,
--             fling bodies, set off other barrels (chain reactions) and come back after `respawn` seconds.
--   streaks : kills in a row without a pause of `window` seconds; callouts + bonus credits at each threshold.
--   multi   : several kills within `window` seconds (double, triple, ...); bonus per extra kill.
--   drops   : power-ups that infected sometimes leave behind (walk over to take): ammo, bounty (x2 kill money),
--             airstrike flare, field medic. Bosses always drop one.
--   golden  : a rare gold-plated runner that FLEES from players and escapes after `lifetime` s; a jackpot if caught.
--   hats    : some infected wear something silly (traffic cone, bucket, party hat, chef hat); headshots knock it off.
--   fling   : bodies thrown by explosions (studs/s away + up).
--   corpse  : seconds a body stays on the ground before it is cleared (was 4).
return {
	schema = {
		barrels = "table",
		streaks = "table",
		multi = "table",
		drops = "table",
		golden = "table",
		hats = "table",
		fling = "table",
		corpse = "table",
	},
	data = {
		barrels = {
			health = 40,
			radius = 16,
			damage = 420, -- to infected at the centre (falls to 40% at the edge)
			playerDamage = 38, -- to players at the centre (falls off the same way); friendly fire is real
			respawn = 90,
			chainDelay = 0.15, -- seconds between links of a chain reaction
			shake = 60, -- players within this distance feel the blast
			convert = 0.35, -- share of the world's plain barrels (outside safe zones) turned into red fuel barrels
			convertSeed = 4410,
			color = { 168, 36, 30 },
		},
		streaks = {
			window = 6,
			tiers = {
				{ n = 5, key = "mh.streak.5", bonus = 20 },
				{ n = 10, key = "mh.streak.10", bonus = 50 },
				{ n = 20, key = "mh.streak.20", bonus = 120 },
				{ n = 35, key = "mh.streak.35", bonus = 250 },
				{ n = 50, key = "mh.streak.50", bonus = 500 },
				{ n = 75, key = "mh.streak.75", bonus = 900 },
			},
		},
		multi = {
			window = 1.5,
			keys = { "", "mh.multi.2", "mh.multi.3", "mh.multi.4", "mh.multi.5" }, -- index = kills; 5+ uses the last
			bonusPerKill = 8,
		},
		drops = {
			chance = 0.035, -- per infected kill
			lifetime = 25,
			blink = 6, -- blinks for the last seconds
			pickupRadius = 6,
			maxActive = 6,
			kinds = {
				ammo = { weight = 40, key = "mh.drop.ammo", color = { 235, 190, 60 }, glyph = "▮" },
				bounty = {
					weight = 22,
					key = "mh.drop.bounty",
					color = { 90, 220, 110 },
					glyph = "$",
					seconds = 30,
					mult = 2,
				},
				airstrike = {
					weight = 14,
					key = "mh.drop.airstrike",
					color = { 235, 80, 60 },
					glyph = "✈",
					delay = 2.5, -- flare burns, then the bombs land
					bombs = 7,
					radius = 34,
					damage = 650,
					spacing = 0.22,
				},
				medic = {
					weight = 24,
					key = "mh.drop.medic",
					color = { 110, 200, 255 },
					glyph = "+",
					heal = 100,
				},
			},
		},
		golden = {
			enabled = true,
			interval = { 150, 300 }, -- seconds between chances, per server
			chance = 0.6,
			type = "Runner",
			lifetime = 45,
			spawnDistance = { 55, 85 },
			fleeSpeed = 1.25, -- x the runner's speed while it runs away
			healthMult = 3,
			credits = 350,
			xp = 200,
			color = { 240, 196, 60 },
		},
		hats = {
			chance = 0.12,
			kinds = { "cone", "bucket", "party", "chef" },
			knockOffSpeed = 40,
		},
		fling = { away = 60, up = 55, spin = 8 },
		corpse = { seconds = 8 },
	},
}
