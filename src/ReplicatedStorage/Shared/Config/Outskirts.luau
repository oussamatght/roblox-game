--!strict
-- Phase E16 (owner brief "make the map complete"): the countryside between and around the nine regions, built by
-- ServerStorage/WorldChunks/Outskirts. Everything is in WORLD coordinates {x, z} (the world is flat, y = 0), placed in
-- the gaps between the Config.Zones rectangles and away from the Config.Roads segments (checked by Outskirts.spec).
--   sites     : named places (farm, campground, gas station, checkpoint, cemetery) with buildings, props, loot and
--               zombie spawn markers. `kind` picks the builder. Buildings appear on the full map as footprints.
--   forests   : rectangles filled with trees (seeded, so every server builds the same forest).
--   powerLine : pylons + sagging wires from the Lakeside Dam towards the Fort.
--   border    : the QZ-7 quarantine wall around the whole map (towers, warning signs, the sealed south gate), a tree
--               belt inside it and a ring of mountains outside it, so the world no longer ends in empty grass.
--   threat    : zombie threat used by SpawnDirector on open ground (outside every region but inside the wall).
return {
	schema = {
		threat = "number",
		seed = "number",
		sites = "table",
		forests = "table",
		powerLine = "table",
		border = "table",
		ground = "table",
	},
	data = {
		threat = 1,
		seed = 7316,
		-- the ground under the whole country, mountains included. Built as tiles because a Roblox part is at most 2048
		-- studs per side (the old single 6000-stud plate was silently clamped to 2048, leaving holes past the centre).
		ground = { minX = -3250, maxX = 3250, minZ = -2300, maxZ = 6600, tile = 2000 },
		sites = {
			{
				id = "MillerFarm",
				kind = "farm",
				locKey = "osk.farm",
				pos = { 375, -95 },
				rot = 0,
				loot = 4,
				zombies = 6,
				lootTable = "cacheCivil",
				-- local offsets from pos: barn, farmhouse, silo, fields (w, d) with crop rows
				barn = { pos = { -55, -60 }, w = 26, d = 34, h = 16 },
				house = { pos = { 60, -70 }, w = 18, d = 14, floors = 2 },
				silo = { pos = { -85, -60 }, r = 6, h = 30 },
				fields = {
					{ pos = { -50, 60 }, w = 80, d = 70, rows = 12 },
					{ pos = { 60, 60 }, w = 60, d = 70, rows = 9 },
				},
				hay = 8,
			},
			{
				id = "PinecrestCamp",
				kind = "camp",
				locKey = "osk.camp",
				pos = { -370, -90 },
				rot = 0,
				loot = 4,
				zombies = 6,
				lootTable = "cacheCivil",
				cabin = { pos = { 0, -55 }, w = 16, d = 12 },
				tents = 6,
				campfires = 3,
				pond = { pos = { 70, 50 }, w = 46, d = 34 },
			},
			{
				id = "Route9Gas",
				kind = "gas",
				locKey = "osk.gas",
				pos = { 507, 650 },
				rot = 0,
				loot = 3,
				zombies = 4,
				lootTable = "cacheCivil",
				store = { pos = { 8, 40 }, w = 22, d = 14 },
				canopy = { pos = { 0, -8 }, w = 30, d = 20, h = 12 },
			},
			{
				id = "CheckpointBravo",
				kind = "checkpoint",
				locKey = "osk.checkpoint",
				pos = { -506, 700 },
				rot = 0,
				loot = 3,
				zombies = 5,
				lootTable = "cacheMilitary",
			},
			{
				id = "HollowPines",
				kind = "cemetery",
				locKey = "osk.cemetery",
				pos = { 450, 1560 },
				rot = 0,
				loot = 2,
				zombies = 10,
				lootTable = "cacheCivil",
				size = { 150, 220 },
				crypt = { pos = { 0, 70 }, w = 16, d = 14 },
				graves = { cols = 8, rows = 9, gap = { 12, 14 } },
			},
		},
		-- x0, x1, z0, z1, trees; `clear` = { {x, z, radius} } spots kept free (roads, sites)
		forests = {
			{ x = { -545, -200 }, z = { -440, 180 }, trees = 80 },
			{ x = { 205, 540 }, z = { -340, -230 }, trees = 20 },
			{ x = { -545, -365 }, z = { 1260, 1940 }, trees = 55 },
			{ x = { 365, 545 }, z = { 1260, 1430 }, trees = 18 },
			{ x = { 365, 545 }, z = { 1700, 1940 }, trees = 20 },
			{ x = { 360, 438 }, z = { 310, 560 }, trees = 14 },
			{ x = { 360, 438 }, z = { 780, 990 }, trees = 12 },
			{ x = { -438, -360 }, z = { 310, 560 }, trees = 14 },
			{ x = { -438, -360 }, z = { 780, 990 }, trees = 12 },
			{ x = { 205, 540 }, z = { 120, 225 }, trees = 10 },
			-- E67: woods along the ring road where the old wall stood
			{ x = { -1470, -1262 }, z = { -560, 1080 }, trees = 60 },
			{ x = { -1470, -1262 }, z = { 1170, 2980 }, trees = 60 },
			{ x = { -1470, -1262 }, z = { 3070, 4880 }, trees = 60 },
			{ x = { 1262, 1470 }, z = { -560, 1080 }, trees = 60 },
			{ x = { 1262, 1470 }, z = { 1170, 2980 }, trees = 60 },
			{ x = { 1262, 1470 }, z = { 3070, 4880 }, trees = 60 },
			{ x = { -1200, 1200 }, z = { -690, -480 }, trees = 60 },
			{ x = { -1200, 1200 }, z = { 4815, 4990 }, trees = 60 },
		},
		powerLine = {
			from = { -460, 1940 },
			to = { -460, 1150 },
			every = 130,
			height = 34,
		},
		border = {
			-- wall rectangle (inner face), a little outside the region rectangles
			-- E67: pushed out by the frontiers of Config/Frontiers (was -1430, 1430, -640, 4940)
			minX = -2250,
			maxX = 2250,
			minZ = -1470,
			maxZ = 5770, -- Phase E28: moved north again for the sixth row (Q, R; the middle kept for world 18)
			height = 20,
			thickness = 3,
			segment = 520, -- max wall piece length
			towerEvery = 380,
			signEvery = 380,
			gate = { x = 0, width = 40, locKey = "osk.gate" },
			beltTrees = 520, -- tree belt between the regions and the wall
			beltDepth = 150,
			-- from / to: gap between the wall and the nearest point of a ridge (each ridge is pushed out by its own size)
			mountains = { count = 150, from = 40, to = 360, height = { 120, 330 }, width = { 190, 440 } },
		},
	},
}
