--!strict
-- Phase E68: things to do in the frontiers (Config/Frontiers): a balloon ride over the land, a buried treasure to find
-- with an old map, and fishing from the pier. Places are local spots of a frontier (x to the right, z away from its
-- road; Logic/Frontiers.toWorld). Services: BalloonService, TreasureService, FishingService. Texts: adv.*, fish.*
return {
	schema = {
		balloon = "table",
		treasure = "table",
		fishing = "table",
	},
	data = {
		balloon = {
			spot = { 95, 95 },
			size = 40, -- width of the envelope
			floor = 4.2, -- height of the basket's floor over the bottom of the mesh
			basket = 4.6, -- half width inside
			rim = 4, -- invisible railing above the floor
			board = 9, -- seconds between the first passenger and the start
			rise = 15, -- seconds up, and down
			height = 84,
			sway = 5,
			radius = 235, -- the circle it flies around the giant
			speed = 21, -- studs/s on the circle
			seats = 5,
			range = 14,
			rest = 12, -- seconds on the ground between two flights
			lanterns = { count = 9, out = { 18, 46 }, up = { -16, 14 }, pay = 45, all = 350, radius = 3.4 },
		},
		treasure = {
			board = { -44, -88 },
			candidates = 7, -- possible places in every land; one is drawn for each hunt
			away = 130, -- studs from the giant at least
			see = 45, -- the cross in the ground appears this close
			dig = 2.5,
			range = 9,
			share = 70, -- hunters this close to the hole are paid
			guards = { n = 5, ring = { 14, 24 } },
			limit = 600, -- seconds a hunt lasts
			rest = 240, -- seconds before the same land hides a new one
			heat = { hot = 60, warm = 150 },
			reward = { credits = 450, xp = 500, perWorld = 45, tokens = 1, again = 0.6 },
		},
		fishing = {
			spots = { { -2.2, -36.5, 200 }, { 2.6, -31, 90 }, { -3, -12, -90 } }, -- on the pier: x, z, yaw of the line
			cast = 13, -- studs from the pier to the float
			wait = { 4, 10 },
			bite = 1.9, -- seconds to pull
			range = 7,
			-- share of each kind; `world` = the one fish that lives only in this land
			chance = {
				boot = 10,
				minnow = 26,
				perch = 24,
				eel = 16,
				carp = 12,
				gold = 4,
				world = 6,
				dead = 2,
			},
			fish = {
				boot = { credits = 5, xp = 5, color = { 92, 66, 44 }, size = 1.4 },
				minnow = { credits = 20, xp = 15, color = { 170, 190, 200 }, size = 1.2 },
				perch = { credits = 45, xp = 30, color = { 120, 160, 90 }, size = 1.8 },
				eel = { credits = 80, xp = 50, color = { 70, 90, 110 }, size = 2.6 },
				carp = { credits = 120, xp = 70, color = { 214, 130, 70 }, size = 2.4 },
				gold = { credits = 600, xp = 200, color = { 255, 205, 70 }, size = 2.2 },
				world = { credits = 900, xp = 400, tokens = 1, color = { 160, 110, 255 }, size = 3.4 },
			},
			dead = "Walker", -- "something else" on the hook climbs out behind you
			every = { credits = 15000, tokens = 8 }, -- all eighteen world fish
		},
	},
}
