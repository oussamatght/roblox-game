--!strict
-- Phase E5 road network between regions. World coordinates {x, z}; the world is flat (y = 0). Roads run through the
-- gaps between zone rectangles (Config.Zones) so they never cut through a region's buildings: a southern highway
-- (z 245) between Fort Sentinel and the first row of regions, a northern highway (z 1125), two link roads (x ±450)
-- and short spurs ending at each region's edge. Every segment is axis-aligned. Lots are roadside parking with
-- numbered bays where `parking` vehicles can be called (VehicleService) and parked vehicles are never recycled.
return {
	schema = {
		width = "number",
		dashEvery = "number",
		dashLength = "number",
		lampEvery = "number",
		segments = "table",
		entrances = "table",
		lots = "table",
	},
	data = {
		width = 24,
		dashEvery = 20, -- centre-line dash spacing (studs)
		dashLength = 8,
		lampEvery = 160, -- street lamps along long segments, alternating sides
		segments = {
			-- southern highway + spurs
			{ id = "south", a = { -900, 245 }, b = { 900, 245 } },
			{ id = "fortGate", a = { 0, 186 }, b = { 0, 245 } },
			{ id = "greywoodS", a = { 0, 245 }, b = { 0, 300 } },
			{ id = "ironworksS", a = { 900, 245 }, b = { 900, 300 } },
			{ id = "blackpineS", a = { -900, 245 }, b = { -900, 300 } },
			{ id = "raven", a = { 900, 150 }, b = { 900, 245 } },
			{ id = "frostbite", a = { -900, 150 }, b = { -900, 245 } },
			-- link roads between the highways
			{ id = "linkE", a = { 450, 245 }, b = { 450, 1125 } },
			{ id = "linkW", a = { -450, 245 }, b = { -450, 1125 } },
			-- northern highway + spurs
			{ id = "north", a = { -900, 1125 }, b = { 900, 1125 } },
			{ id = "greywoodN", a = { 0, 1000 }, b = { 0, 1125 } },
			{ id = "ironworksN", a = { 900, 1000 }, b = { 900, 1125 } },
			{ id = "blackpineN", a = { -900, 1000 }, b = { -900, 1125 } },
			{ id = "aegis", a = { 0, 1125 }, b = { 0, 1250 } },
			{ id = "dam", a = { -900, 1125 }, b = { -900, 1250 } },
			{ id = "quarry", a = { 900, 1125 }, b = { 900, 1250 } }, -- Phase E15: Ashfall Quarry
			-- Phase E21: west link north (x -400 keeps clear of the power line) + far-north highway + spurs
			{ id = "linkWN", a = { -400, 1125 }, b = { -400, 2075 } },
			{ id = "farNorth", a = { -900, 2075 }, b = { 900, 2075 } },
			{ id = "bunker", a = { -900, 2075 }, b = { -900, 2200 } },
			{ id = "wasteland", a = { 0, 2075 }, b = { 0, 2200 } },
			{ id = "metro", a = { 900, 2075 }, b = { 900, 2200 } },
			-- Phase E26: the west link goes on north through the gap between J and K to a fifth highway
			{ id = "linkWN2", a = { -400, 2075 }, b = { -400, 3025 } },
			{ id = "farNorth2", a = { -900, 3025 }, b = { 900, 3025 } },
			{ id = "village", a = { -900, 3025 }, b = { -900, 3150 } },
			{ id = "biolab", a = { 900, 3025 }, b = { 900, 3150 } },
			-- Phase E28: a spur to the power plant, the west link on north (between M and P) to a sixth highway
			{ id = "plant", a = { 0, 3025 }, b = { 0, 3150 } },
			{ id = "linkWN3", a = { -400, 3025 }, b = { -400, 3975 } },
			{ id = "farNorth3", a = { -900, 3975 }, b = { 900, 3975 } },
			{ id = "prison", a = { -900, 3975 }, b = { -900, 4100 } },
			{ id = "sunken", a = { 900, 3975 }, b = { 900, 4100 } },
			{ id = "umbra", a = { 0, 3975 }, b = { 0, 4100 } }, -- Phase E29: the final world
		},
		-- where the network meets each region (a segment end at the zone's edge); used by the connectivity spec
		entrances = {
			A = { 0, 186 },
			B = { 0, 300 },
			C = { 900, 300 },
			D = { -900, 300 },
			E = { 900, 150 },
			F = { 0, 1250 },
			G = { -900, 1250 },
			I = { 900, 1250 },
			J = { -900, 2200 },
			K = { 0, 2200 },
			L = { 900, 2200 },
			M = { -900, 3150 },
			N = { 900, 3150 },
			P = { 0, 3150 }, -- Phase E28
			Q = { -900, 4100 },
			R = { 900, 4100 },
			S = { 0, 4100 }, -- Phase E29
			O = { 1810, 1600 }, -- Phase E26: the island's landing pad (sky lift / travel arrival), not a road
			H = { -900, 150 },
		},
		-- roadside lots: pos = centre, size = {w, d}; road = "north"|"south" = which side of the lot the road is on
		-- (bays face the road). bays = number of parking bays across the lot. Lots sit beside a spur on the highway
		-- side (the highways end at x ±900), so every bay opens onto asphalt (checked by Roads.spec).
		lots = {
			{ id = "lotFort", zone = "A", pos = { -70, 221 }, size = { 46, 24 }, road = "north", bays = 5 },
			{
				id = "lotGreywood",
				zone = "B",
				pos = { 60, 269 },
				size = { 46, 24 },
				road = "south",
				bays = 5,
			},
			{
				id = "lotIronworks",
				zone = "C",
				pos = { 860, 269 },
				size = { 46, 24 },
				road = "south",
				bays = 5,
			},
			{
				id = "lotBlackpine",
				zone = "D",
				pos = { -860, 269 },
				size = { 46, 24 },
				road = "south",
				bays = 5,
			},
			{ id = "lotRaven", zone = "E", pos = { 860, 221 }, size = { 46, 24 }, road = "north", bays = 5 },
			{
				id = "lotFrostbite",
				zone = "H",
				pos = { -860, 221 },
				size = { 46, 24 },
				road = "north",
				bays = 5,
			},
			{ id = "lotAegis", zone = "F", pos = { 60, 1149 }, size = { 46, 24 }, road = "south", bays = 5 },
			{ id = "lotDam", zone = "G", pos = { -860, 1149 }, size = { 46, 24 }, road = "south", bays = 5 },
			{
				id = "lotQuarry",
				zone = "I",
				pos = { 860, 1149 },
				size = { 46, 24 },
				road = "south",
				bays = 5,
			},
			{
				id = "lotBunker",
				zone = "J",
				pos = { -860, 2099 },
				size = { 46, 24 },
				road = "south",
				bays = 5,
			},
			{
				id = "lotWasteland",
				zone = "K",
				pos = { 60, 2099 },
				size = { 46, 24 },
				road = "south",
				bays = 5,
			},
			{ id = "lotMetro", zone = "L", pos = { 860, 2099 }, size = { 46, 24 }, road = "south", bays = 5 },
			{
				id = "lotVillage",
				zone = "M",
				pos = { -860, 3049 },
				size = { 46, 24 },
				road = "south",
				bays = 5,
			},
			{
				id = "lotBiolab",
				zone = "N",
				pos = { 860, 3049 },
				size = { 46, 24 },
				road = "south",
				bays = 5,
			},
			{ id = "lotPlant", zone = "P", pos = { 60, 3049 }, size = { 46, 24 }, road = "south", bays = 5 },
			{
				id = "lotPrison",
				zone = "Q",
				pos = { -860, 3999 },
				size = { 46, 24 },
				road = "south",
				bays = 5,
			},
			{
				id = "lotSunken",
				zone = "R",
				pos = { 860, 3999 },
				size = { 46, 24 },
				road = "south",
				bays = 5,
			},
			{ id = "lotUmbra", zone = "S", pos = { 60, 3999 }, size = { 46, 24 }, road = "south", bays = 5 },
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		for _, s in d.segments do
			if s.a[1] ~= s.b[1] and s.a[2] ~= s.b[2] then
				table.insert(errs, s.id .. ": segments must be axis-aligned")
			end
		end
		for _, l in d.lots do
			if l.road ~= "north" and l.road ~= "south" then
				table.insert(errs, l.id .. ": road must be north or south")
			end
			if l.bays < 1 or l.bays * 8 > l.size[1] then
				table.insert(errs, l.id .. ": bays must fit (8 studs each)")
			end
		end
		return errs
	end,
}
