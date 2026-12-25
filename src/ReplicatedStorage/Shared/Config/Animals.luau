--!strict
-- Phase E71 (owner: "add more creative things"): a wild animal lives in the second land of every world. Come near it
-- calmly (walk or crouch, do not run), feed it a few times and it is yours for good: ride it in every world, call it
-- with one key, gallop, jump, and run the infected down.
--   kinds : world = its home; length = studs from nose to tail; saddle = height of the seat when it is 10 studs long;
--           speed = studs/s at a trot (galloping multiplies it like running does); jump = studs high; ram = damage to
--           the infected it runs into
-- Mesh: ArtLibrary/Animals/<Kind>. Rules: Logic/Animals. Services: AnimalService (wild ones), MountService (riding).
-- Texts: animal.<Kind> and animal.*
return {
	schema = {
		meadow = "table",
		tame = "table",
		wild = "table",
		ride = "table",
		ram = "table",
		gait = "table",
		reward = "table",
		order = "table",
		kinds = "table",
	},
	data = {
		meadow = { spot = { 130, 0 }, radius = 24 }, -- in every frontier (local studs), kept open by Frontiers.spots.free
		tame = {
			feeds = 3, -- times it wants to be fed
			hold = 1.2,
			range = 9,
			back = 13, -- it steps this far away between two feedings
			calm = 18, -- studs/s: faster than this near it scares it
			scare = 28, -- studs
			forget = 90, -- seconds without a feeding until it trusts you a little less
		},
		wild = {
			step = 0.2, -- seconds between two moves on the server (clients smooth them)
			active = 190, -- it only moves while a player is this close
			walk = 5,
			run = 26,
			flee = 2.6, -- seconds
			rest = { 3, 8 }, -- grazing between two walks
		},
		ride = {
			again = 1.5, -- seconds between two calls
			room = 4, -- studs of free air wanted over the rider's head
			back = 0.1, -- the rider sits this share of its length behind the middle
			gallop = 1.5, -- the same factor as running
			thrown = 34, -- a single hit this hard throws the rider off
			key = "Animal",
		},
		ram = { speed = 24, reach = 4, every = 0.15, again = 0.9, stun = 0.8, noise = 45 },
		-- leg swing in degrees, steps per stud, body bounce in studs, head nod in degrees
		gait = {
			walk = { swing = 22, stride = 0.42, bounce = 0.12, nod = 3 },
			gallop = { swing = 42, stride = 0.24, bounce = 0.45, nod = 8, from = 30 }, -- from = studs/s
			tail = 14,
			graze = 34, -- how far the head goes down while it eats
			turn = 7, -- how fast a wild one turns
		},
		reward = {
			tamed = { credits = 500, xp = 600, perWorld = 50, tokens = 1 },
			every = { credits = 30000, tokens = 12 }, -- all eighteen
		},
		order = {
			"Horse",
			"WarBear",
			"Stag",
			"Moose",
			"Mammoth",
			"Buffalo",
			"Camel",
			"WarHorse",
			"Lion",
			"IronHorse",
			"Ram",
			"ShadowCat",
			"Gecko",
			"Triceratops",
			"ClockElephant",
			"BoneHorse",
			"SeaTurtle",
			"CrystalStag",
		},
		kinds = {
			Horse = { world = 1, length = 11, saddle = 6.4, speed = 34, jump = 9, ram = 30 },
			WarBear = { world = 2, length = 12, saddle = 6.6, speed = 30, jump = 7, ram = 90 },
			Stag = { world = 3, length = 10, saddle = 6.3, speed = 37, jump = 13, ram = 45 },
			Moose = { world = 4, length = 12, saddle = 5.9, speed = 33, jump = 8, ram = 60 },
			Mammoth = { world = 5, length = 16, saddle = 7.4, speed = 27, jump = 5, ram = 160 },
			Buffalo = { world = 6, length = 12, saddle = 7.3, speed = 30, jump = 6, ram = 95 },
			Camel = { world = 7, length = 12, saddle = 8.0, speed = 33, jump = 8, ram = 35 },
			WarHorse = { world = 8, length = 11.5, saddle = 6.9, speed = 36, jump = 9, ram = 70 },
			Lion = { world = 9, length = 11, saddle = 6.2, speed = 38, jump = 12, ram = 70 },
			IronHorse = { world = 10, length = 12, saddle = 6.5, speed = 40, jump = 8, ram = 100 },
			Ram = { world = 11, length = 10, saddle = 5.3, speed = 33, jump = 18, ram = 65 },
			ShadowCat = { world = 12, length = 11, saddle = 6.6, speed = 39, jump = 16, ram = 50 },
			Gecko = { world = 13, length = 13, saddle = 5.9, speed = 34, jump = 15, ram = 40 },
			Triceratops = { world = 14, length = 15, saddle = 6.4, speed = 29, jump = 6, ram = 150 },
			ClockElephant = { world = 15, length = 13, saddle = 7.9, speed = 28, jump = 5, ram = 130 },
			BoneHorse = { world = 16, length = 11, saddle = 6.7, speed = 38, jump = 11, ram = 50 },
			SeaTurtle = { world = 17, length = 13, saddle = 6.1, speed = 25, jump = 5, ram = 110 },
			CrystalStag = { world = 18, length = 8.5, saddle = 9.0, speed = 42, jump = 20, ram = 60 },
		},
	},
}
