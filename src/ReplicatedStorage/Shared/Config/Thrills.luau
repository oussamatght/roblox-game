--!strict
-- Phase E69: three ways to move for fun, in every frontier (Config/Frontiers): a parachute that opens by itself when you
-- fall from high up, a zip line from a watchtower, and a race through gates. Places are local spots of a frontier (x to
-- the right, z away from its road). Services: ChuteService, ZipService, RallyService. Texts: thrill.*
return {
	schema = {
		chute = "table",
		target = "table",
		zip = "table",
		rally = "table",
	},
	data = {
		chute = {
			minHeight = 32, -- free air under the feet
			minFall = 26, -- studs/s downwards
			sink = 14, -- studs/s under the canopy
			glide = 30, -- studs/s with the move keys
			drift = 7, -- without them
			turn = 2.6, -- how fast the flight follows the keys
			land = 6, -- the canopy folds this close to the ground
			longest = 90,
			again = 1.2, -- seconds after letting go before it opens again
		},
		-- the painted circle behind the giant: land in it with the parachute
		target = {
			spot = { 0, 165 },
			drop = 45, -- height lost under the canopy at least
			rings = { { r = 4, credits = 500 }, { r = 9, credits = 250 }, { r = 15, credits = 100 } },
			rest = 45, -- seconds between two paid landings
		},
		zip = {
			tower = { -150, 14 },
			finish = { -26, 158 },
			height = 44, -- floor of the watchtower
			line = 9, -- the cable over that floor, and over the ground at the end
			hang = 5.4, -- the hands reach the cable; this is the body under it
			speed = 58, -- studs/s, after a soft start
			start = 1.4, -- seconds until full speed
			range = 9,
		},
		rally = {
			board = { 46, -86 },
			gates = 10,
			ring = { 150, 168, 132, 186, 118, 205 }, -- distances from the giant tried for each gate, best first
			radius = 12, -- half width of a gate
			height = 26, -- a gate counts up to this high over the ground (no flying)
			wait = 240, -- seconds to get to the first gate
			longest = 300, -- seconds a race may last
			-- average studs/s for each medal
			foot = { gold = 18, silver = 14.5, bronze = 10 },
			wheels = { gold = 50, silver = 38, bronze = 25 },
			tooFast = 160, -- nobody drives like that: no pay
			pay = { gold = 600, silver = 350, bronze = 200, done = 80 },
			perWorld = 20,
			again = 0.35, -- share when it is not better than your best medal here
			every = { credits = 20000, tokens = 8 }, -- gold in all eighteen lands
		},
	},
}
