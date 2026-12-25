--!strict
-- Phase E72: somebody still lives in the second land of every world. They lost something dear, need the road made safer,
-- and have a letter for a friend in another world: a reason to travel. Friends give you supplies whenever you come by.
--   people : index = world; body = ArtLibrary/Folk/<id>, keepsake = ArtLibrary/Keepsakes/<id>
-- Rules: Logic/Folk. Service: FolkService. Screen: FolkController. Texts: folk.<id>, .item, .ask, .reads and folk.*
return {
	schema = {
		spot = "table",
		talk = "number",
		height = "number",
		keepsake = "table",
		hunt = "table",
		letter = "table",
		gift = "table",
		wave = "table",
		card = "number",
		reward = "table",
		people = "table",
	},
	data = {
		spot = { 66, -60 }, -- in every frontier (local studs), kept open by Frontiers.spots.free
		talk = 11,
		height = 5.8, -- studs
		keepsake = { size = 2.2, range = 8, hold = 0.8, guards = 3, ring = { 16, 26 }, share = 60, again = 4 },
		hunt = { base = 8, perWorld = 0.35 }, -- infected in that land
		letter = { shift = 7 }, -- the friend lives this many worlds further
		gift = { rest = 600, items = { MEDKIT = 1, BANDAGE = 2 } }, -- from a friend, every so many seconds
		wave = { near = 45, seconds = 3.2 }, -- they wave when you come
		card = 8, -- seconds a line stays on the screen
		reward = {
			found = { credits = 300, xp = 300 },
			hunted = { credits = 400, xp = 400 },
			letter = { credits = 700, xp = 700, tokens = 1 },
			perWorld = 30,
			every = { credits = 40000, tokens = 15 }, -- a friend in all eighteen worlds
		},
		people = {
			{ id = "Ticket" },
			{ id = "Mechanic" },
			{ id = "Ranger" },
			{ id = "Captain" },
			{ id = "IceFisher" },
			{ id = "Engineer" },
			{ id = "Astronaut" },
			{ id = "Knight" },
			{ id = "Digger" },
			{ id = "Driver" },
			{ id = "Miner" },
			{ id = "Herbalist" },
			{ id = "Botanist" },
			{ id = "Monk" },
			{ id = "Stargazer" },
			{ id = "BirdKeeper" },
			{ id = "Diver" },
			{ id = "RadioMan" },
		},
	},
}
