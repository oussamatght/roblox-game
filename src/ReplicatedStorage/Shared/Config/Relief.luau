--!strict
-- Phase E50 (owner: "not just a floor we walk on"): real terrain over the flat ground tiles. WorldChunks/Relief covers
-- every open piece of ground with low hills, dunes and snow drifts, and the engine draws 3D grass on it. Anything built
-- (roads, houses, doors, camps) keeps its flat ground; trees, rocks and spawn markers are lifted onto the new surface.
return {
	schema = {
		enabled = "boolean",
		paved = "table",
		cell = "number",
		inset = "number",
		skin = "number",
		buried = "number",
		margin = "number",
		poiFlat = "number",
		rise = "number",
		amp = "table",
		noise = "table",
		overgrow = "table",
		blades = "table",
		soft = "table",
		colors = "table",
		baseSize = "number",
	},
	data = {
		enabled = true,
		-- flat hard surfaces (top below `top`, at least `size` studs wide) have earth, not grass, under them
		paved = { top = 1.4, size = 6 },
		cell = 4, -- terrain voxel (engine constant)
		inset = 40, -- kept away from the quarantine wall
		skin = 0.35, -- thinnest layer over open ground
		buried = -0.3, -- height of the earth under built things: hidden just below the flat ground
		margin = 1.5, -- bare rim around built things
		poiFlat = 26, -- mission places stay flat this far around
		rise = 9, -- cells from something built to the full height of a hill
		amp = { grass = 6, snow = 5, ground = 4.5 }, -- highest hill per surface, studs
		noise = { seed = 50.7, long = 1 / 92, short = 1 / 31, shortShare = 0.3 },
		-- asphalt and concrete worlds: weeds and earth break through where the noise is high enough
		overgrow = { scale = 1 / 38, above = 0.16, height = 1.6, minCells = 2 },
		-- E70: 3D grass blades cost more than all other things in a meadow together. They grow in patches where the noise is
		-- above `above` (about a third of the ground); between them lies `open`, a flat grass of the same colour
		blades = { scale = 1 / 44, above = 0.14, open = "LeafyGrass" },
		-- ground material of a zone -> terrain surface (anything else = paved)
		soft = {
			Grass = "grass",
			Snow = "snow",
			Ground = "ground",
			Pebble = "ground",
			Sand = "ground",
			-- E67: the plates of the frontiers
			LeafyGrass = "grass",
			Glacier = "snow",
			Mud = "ground",
			Salt = "ground",
			Basalt = "ground",
			Sandstone = "ground",
			CrackedLava = "ground",
		},
		colors = {
			Grass = { 74, 90, 48 },
			Ground = { 98, 82, 62 },
			Snow = { 226, 232, 238 },
		},
		baseSize = 250, -- a flat part at least this wide and long is a zone's ground, not an obstacle
	},
}
