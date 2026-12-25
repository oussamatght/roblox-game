--!strict
-- Phase E26: the sky world (Zone O, World 14 Stormcrest Isle). The sky lift carries players between a ground station
-- inside the east wall and the island's landing pad; anyone who falls off the island is caught and put back on it, and
-- infected that fall off are removed. Positions are world {x, z}; heights come from Config.Zones.O.altitude.
return {
	schema = {
		zone = "string",
		ground = "table",
		landing = "table",
		liftRange = "number",
		cooldown = "number",
		fallBelow = "number",
		checkEvery = "number",
		airspace = "number",
		underside = "table",
		rim = "table",
		islets = "table",
		falls = "table",
	},
	data = {
		zone = "O",
		ground = { 2205, 1600 }, -- ground station: at the end of the road through world 11's frontier, inside the wall
		landing = { 2670, 1600 }, -- on the island's west edge (Config.Roads.entrances.O)
		liftRange = 10, -- studs from the lift console
		cooldown = 4, -- seconds between rides per player
		fallBelow = 70, -- studs under the island's ground: caught (players) / removed (infected)
		checkEvery = 0.5,
		airspace = 450, -- studs around the island where aircraft may climb by its altitude (MapData.airBase)
		-- the rock under the island: layers that shrink and drop, each a little off-centre
		underside = { layers = 7, depth = 150, shrink = 0.13, wobble = 26, seed = 1414 },
		-- low rocks along the edge (a player can still climb over; the fall catch is the real safety)
		rim = { every = 18, height = { 2.5, 5 }, gap = 0.18, seed = 1415 },
		-- small floating rocks around the island (decoration): x, z offsets from the centre, y above/below, size
		islets = {
			{ -360, -150, -30, 34 },
			{ -340, 210, 40, 26 },
			{ 330, -260, 10, 40 },
			{ 360, 120, -60, 30 },
			{ 40, 360, 25, 28 },
			{ -120, -370, -45, 22 },
		},
		-- waterfalls pouring off the edge: x, z offsets (on the rim), width
		falls = { { 280, -40, 14 }, { -60, 280, 10 } },
	},
}
