--!strict
-- Phase E50 (owner: "make the worlds bigger, not just a floor we walk on, with destruction, buildings, villages"):
-- wrecked places that fill the empty ground of every world. ModelFactory/Ruins builds them from these tables.
--   sites : id, world, zone, kind (a recipe below), pos = centre, zone-relative studs
--           (world 1 is a full city: most of its places lie in the country just outside). Specs check that no site touches a
--           giant's field, a horror gate or another place.
--   kinds : houses = enterable, damaged buildings (yaw in degrees, hurt = 0 whole .. 1 mostly gone), art = meshes of
--           ArtLibrary/Props (len = longest side), kits = ModelFactory/Kits pieces, crowd = infected that nest here
--   themes: the look of the houses, per zone
-- nameKey = ruin.<kind>. Clearing the nest, gangs and survivors: Logic/Ruins, RuinService, HumanService.
local themes = {
	B = {
		walls = { { 132, 92, 78 }, { 150, 138, 120 }, { 104, 98, 96 } },
		mat = "Brick",
		roof = { 58, 54, 52 },
		floor = { 96, 84, 72 },
		path = { 88, 84, 78 },
		trees = 1,
	},
	C = {
		walls = { { 112, 96, 84 }, { 92, 98, 104 }, { 128, 82, 60 } },
		mat = "CorrodedMetal",
		roof = { 74, 62, 54 },
		floor = { 90, 88, 84 },
		path = { 70, 66, 62 },
		trees = 1,
	},
	D = {
		walls = { { 92, 70, 50 }, { 78, 62, 48 }, { 106, 84, 60 } },
		mat = "WoodPlanks",
		roof = { 52, 48, 42 },
		floor = { 84, 66, 48 },
		path = { 78, 66, 48 },
		trees = 2,
	},
	E = {
		walls = { { 128, 132, 120 }, { 104, 110, 96 }, { 146, 140, 124 } },
		mat = "Concrete",
		roof = { 80, 84, 78 },
		floor = { 100, 98, 92 },
		path = { 96, 92, 82 },
		trees = 1,
	},
	F = {
		walls = { { 150, 152, 154 }, { 118, 122, 128 }, { 96, 100, 108 } },
		mat = "Concrete",
		roof = { 62, 66, 72 },
		floor = { 108, 110, 112 },
		path = { 84, 86, 88 },
		trees = 1,
	},
	G = {
		walls = { { 104, 88, 70 }, { 128, 120, 104 }, { 84, 92, 88 } },
		mat = "WoodPlanks",
		roof = { 64, 58, 52 },
		floor = { 88, 72, 54 },
		path = { 84, 76, 60 },
		trees = 2,
	},
	H = {
		walls = { { 116, 96, 78 }, { 136, 126, 116 }, { 98, 84, 74 } },
		mat = "WoodPlanks",
		roof = { 226, 232, 238 },
		floor = { 92, 74, 58 },
		path = { 196, 204, 212 },
		trees = 2,
	},
	I = {
		walls = { { 166, 142, 108 }, { 142, 120, 92 }, { 120, 104, 84 } },
		mat = "Sandstone",
		roof = { 96, 78, 60 },
		floor = { 110, 92, 70 },
		path = { 132, 112, 84 },
		trees = 1,
	},
	J = {
		walls = { { 108, 112, 96 }, { 92, 96, 84 }, { 126, 124, 112 } },
		mat = "Concrete",
		roof = { 70, 72, 62 },
		floor = { 96, 96, 90 },
		path = { 82, 80, 68 },
		trees = 1,
	},
	K = {
		walls = { { 104, 98, 82 }, { 84, 80, 68 }, { 126, 114, 92 } },
		mat = "Brick",
		roof = { 56, 54, 46 },
		floor = { 82, 76, 64 },
		path = { 74, 70, 58 },
		trees = 2,
	},
	L = {
		walls = { { 122, 92, 74 }, { 108, 104, 100 }, { 138, 120, 98 } },
		mat = "Brick",
		roof = { 60, 56, 54 },
		floor = { 92, 82, 72 },
		path = { 82, 78, 74 },
		trees = 1,
	},
	M = {
		walls = { { 112, 84, 58 }, { 92, 70, 52 }, { 140, 120, 92 } },
		mat = "WoodPlanks",
		roof = { 70, 56, 42 },
		floor = { 92, 70, 48 },
		path = { 104, 88, 60 },
		trees = 2,
	},
	N = {
		walls = { { 176, 178, 180 }, { 142, 150, 148 }, { 120, 124, 130 } },
		mat = "Concrete",
		roof = { 76, 84, 84 },
		floor = { 120, 122, 122 },
		path = { 92, 92, 94 },
		trees = 1,
	},
	O = {
		walls = { { 128, 130, 142 }, { 106, 108, 124 }, { 150, 146, 150 } },
		mat = "Slate",
		roof = { 72, 74, 92 },
		floor = { 102, 98, 104 },
		path = { 112, 110, 118 },
		trees = 1,
	},
	P = {
		walls = { { 118, 116, 114 }, { 96, 104, 112 }, { 134, 96, 72 } },
		mat = "Concrete",
		roof = { 66, 68, 72 },
		floor = { 92, 92, 92 },
		path = { 78, 78, 80 },
		trees = 1,
	},
	Q = {
		walls = { { 98, 98, 102 }, { 80, 82, 88 }, { 116, 108, 100 } },
		mat = "Brick",
		roof = { 52, 54, 58 },
		floor = { 88, 88, 90 },
		path = { 70, 70, 74 },
		trees = 2,
	},
	R = {
		walls = { { 126, 140, 142 }, { 150, 140, 120 }, { 98, 112, 118 } },
		mat = "WoodPlanks",
		roof = { 74, 84, 88 },
		floor = { 110, 96, 76 },
		path = { 158, 144, 112 },
		trees = 1,
	},
	S = {
		walls = { { 74, 68, 88 }, { 94, 88, 104 }, { 58, 56, 70 } },
		mat = "Slate",
		roof = { 42, 38, 54 },
		floor = { 66, 62, 76 },
		path = { 56, 50, 66 },
		trees = 2,
	},
}

local sites = {
	{ id = "RN1_1", world = 1, zone = "B", kind = "plaza", pos = { 90, 530 } },
	{ id = "RN1_2", world = 1, zone = "B", kind = "hamlet", pos = { 210, 395 } },
	{ id = "RN1_3", world = 1, zone = "B", kind = "chapel", pos = { 390, 420 } },
	{ id = "RN1_4", world = 1, zone = "B", kind = "raiders", pos = { -310, 420 } },
	{ id = "RN1_5", world = 1, zone = "B", kind = "haven", pos = { -150, 410 } },
	{ id = "RN2_1", world = 2, zone = "C", kind = "works", pos = { -150, 190 } },
	{ id = "RN2_2", world = 2, zone = "C", kind = "war", pos = { -150, 10 } },
	{ id = "RN2_3", world = 2, zone = "C", kind = "heli", pos = { 300, 190 } },
	{ id = "RN2_4", world = 2, zone = "C", kind = "raiders", pos = { -300, -300 } },
	{ id = "RN2_5", world = 2, zone = "C", kind = "haven", pos = { 10, 270 } },
	{ id = "RN10_1", world = 10, zone = "L", kind = "town", pos = { -230, 30 } },
	{ id = "RN10_2", world = 10, zone = "L", kind = "plaza", pos = { 130, 30 } },
	{ id = "RN10_3", world = 10, zone = "L", kind = "war", pos = { 290, 70 } },
	{ id = "RN10_4", world = 10, zone = "L", kind = "raiders", pos = { -300, -300 } },
	{ id = "RN10_5", world = 10, zone = "L", kind = "haven", pos = { -230, 210 } },
	{ id = "RN3_1", world = 3, zone = "D", kind = "hamlet", pos = { 150, 106 } },
	{ id = "RN3_2", world = 3, zone = "D", kind = "ritual", pos = { -70, -48 } },
	{ id = "RN3_3", world = 3, zone = "D", kind = "chapel", pos = { 106, 260 } },
	{ id = "RN3_4", world = 3, zone = "D", kind = "raiders", pos = { -290, -4 } },
	{ id = "RN3_5", world = 3, zone = "D", kind = "haven", pos = { -224, -158 } },
	{ id = "RN4_1", world = 4, zone = "E", kind = "jet", pos = { -290, -58 } },
	{ id = "RN4_2", world = 4, zone = "E", kind = "station", pos = { -290, 140 } },
	{ id = "RN4_3", world = 4, zone = "E", kind = "heli", pos = { -136, 30 } },
	{ id = "RN4_4", world = 4, zone = "E", kind = "raiders", pos = { 260, 52 } },
	{ id = "RN4_5", world = 4, zone = "E", kind = "haven", pos = { 106, -168 } },
	{ id = "RN5_1", world = 5, zone = "H", kind = "hamlet", pos = { 172, -86 } },
	{ id = "RN5_2", world = 5, zone = "H", kind = "chapel", pos = { 62, 222 } },
	{ id = "RN5_3", world = 5, zone = "H", kind = "ritual", pos = { -224, 222 } },
	{ id = "RN5_4", world = 5, zone = "H", kind = "raiders", pos = { 216, 200 } },
	{ id = "RN5_5", world = 5, zone = "H", kind = "haven", pos = { -26, 46 } },
	{ id = "RN6_1", world = 6, zone = "G", kind = "boats", pos = { -268, 260 } },
	{ id = "RN6_2", world = 6, zone = "G", kind = "hamlet", pos = { -92, 282 } },
	{ id = "RN6_3", world = 6, zone = "G", kind = "works", pos = { 106, 194 } },
	{ id = "RN6_4", world = 6, zone = "G", kind = "raiders", pos = { -246, 84 } },
	{ id = "RN6_5", world = 6, zone = "G", kind = "haven", pos = { 238, 282 } },
	{ id = "RN7_1", world = 7, zone = "F", kind = "war", pos = { 216, -246 } },
	{ id = "RN7_2", world = 7, zone = "F", kind = "heli", pos = { 62, 172 } },
	{ id = "RN7_3", world = 7, zone = "F", kind = "crater", pos = { 62, -92 } },
	{ id = "RN7_4", world = 7, zone = "F", kind = "raiders", pos = { 238, 172 } },
	{ id = "RN7_5", world = 7, zone = "F", kind = "haven", pos = { 238, -4 } },
	{ id = "RN8_1", world = 8, zone = "J", kind = "war", pos = { 260, -246 } },
	{ id = "RN8_2", world = 8, zone = "J", kind = "station", pos = { 172, -70 } },
	{ id = "RN8_3", world = 8, zone = "J", kind = "heli", pos = { -114, 18 } },
	{ id = "RN8_4", world = 8, zone = "J", kind = "raiders", pos = { 84, 128 } },
	{ id = "RN8_5", world = 8, zone = "J", kind = "haven", pos = { -158, -246 } },
	{ id = "RN9_1", world = 9, zone = "K", kind = "plaza", pos = { -136, -246 } },
	{ id = "RN9_2", world = 9, zone = "K", kind = "jet", pos = { -268, -202 } },
	{ id = "RN9_3", world = 9, zone = "K", kind = "ritual", pos = { -26, 194 } },
	{ id = "RN9_4", world = 9, zone = "K", kind = "raiders", pos = { -180, 128 } },
	{ id = "RN9_5", world = 9, zone = "K", kind = "haven", pos = { 172, -290 } },
	{ id = "RN11_1", world = 11, zone = "I", kind = "pit", pos = { 282, -26 } },
	{ id = "RN11_2", world = 11, zone = "I", kind = "works", pos = { -268, 128 } },
	{ id = "RN11_3", world = 11, zone = "I", kind = "hamlet", pos = { -268, -26 } },
	{ id = "RN11_4", world = 11, zone = "I", kind = "raiders", pos = { -4, -180 } },
	{ id = "RN11_5", world = 11, zone = "I", kind = "haven", pos = { 282, -202 } },
	{ id = "RN12_1", world = 12, zone = "M", kind = "windmill", pos = { -246, -246 } },
	{ id = "RN12_2", world = 12, zone = "M", kind = "chapel", pos = { -290, 238 } },
	{ id = "RN12_3", world = 12, zone = "M", kind = "hamlet", pos = { 260, -290 } },
	{ id = "RN12_4", world = 12, zone = "M", kind = "raiders", pos = { 282, -26 } },
	{ id = "RN12_5", world = 12, zone = "M", kind = "haven", pos = { -4, -48 } },
	{ id = "RN13_1", world = 13, zone = "N", kind = "works", pos = { 18, -26 } },
	{ id = "RN13_2", world = 13, zone = "N", kind = "crater", pos = { 172, -202 } },
	{ id = "RN13_3", world = 13, zone = "N", kind = "town", pos = { -92, -114 } },
	{ id = "RN13_4", world = 13, zone = "N", kind = "raiders", pos = { 260, 194 } },
	{ id = "RN13_5", world = 13, zone = "N", kind = "haven", pos = { -92, 260 } },
	{ id = "RN14_1", world = 14, zone = "O", kind = "crater", pos = { 220, 220 } },
	{ id = "RN14_2", world = 14, zone = "O", kind = "station", pos = { -132, 198 } },
	{ id = "RN14_3", world = 14, zone = "O", kind = "heli", pos = { 132, 0 } },
	{ id = "RN14_4", world = 14, zone = "O", kind = "raiders", pos = { -44, -220 } },
	{ id = "RN14_5", world = 14, zone = "O", kind = "haven", pos = { 110, -220 } },
	{ id = "RN15_1", world = 15, zone = "P", kind = "works", pos = { 62, -268 } },
	{ id = "RN15_2", world = 15, zone = "P", kind = "war", pos = { 216, -224 } },
	{ id = "RN15_3", world = 15, zone = "P", kind = "town", pos = { -246, -114 } },
	{ id = "RN15_4", world = 15, zone = "P", kind = "raiders", pos = { -246, -268 } },
	{ id = "RN15_5", world = 15, zone = "P", kind = "haven", pos = { 194, -4 } },
	{ id = "RN16_1", world = 16, zone = "Q", kind = "chapel", pos = { 40, 106 } },
	{ id = "RN16_2", world = 16, zone = "Q", kind = "war", pos = { 40, -180 } },
	{ id = "RN16_3", world = 16, zone = "Q", kind = "town", pos = { 260, 128 } },
	{ id = "RN16_4", world = 16, zone = "Q", kind = "raiders", pos = { 260, -224 } },
	{ id = "RN16_5", world = 16, zone = "Q", kind = "haven", pos = { -92, 260 } },
	{ id = "RN17_1", world = 17, zone = "R", kind = "boats", pos = { 62, -136 } },
	{ id = "RN17_2", world = 17, zone = "R", kind = "hamlet", pos = { -136, 216 } },
	{ id = "RN17_3", world = 17, zone = "R", kind = "jet", pos = { -246, -136 } },
	{ id = "RN17_4", world = 17, zone = "R", kind = "raiders", pos = { -114, -290 } },
	{ id = "RN17_5", world = 17, zone = "R", kind = "haven", pos = { 128, 84 } },
	{ id = "RN18_1", world = 18, zone = "S", kind = "crater", pos = { -180, 172 } },
	{ id = "RN18_2", world = 18, zone = "S", kind = "ritual", pos = { 216, 128 } },
	{ id = "RN18_3", world = 18, zone = "S", kind = "plaza", pos = { 216, -26 } },
	{ id = "RN18_4", world = 18, zone = "S", kind = "raiders", pos = { -48, -180 } },
	{ id = "RN18_5", world = 18, zone = "S", kind = "haven", pos = { -48, -4 } },
}

-- shorthand: house {x, z, w, d, floors, yaw, hurt, set}, art {key, x, z, len, yaw}, kit {name, x, z, yaw, arg}
local function H(
	x: number,
	z: number,
	w: number,
	d: number,
	floors: number,
	yaw: number,
	hurt: number,
	set: string?
): any
	return { x = x, z = z, w = w, d = d, floors = floors, yaw = yaw, hurt = hurt, set = set or "home" }
end
local function A(key: string, x: number, z: number, len: number, yaw: number): any
	return { key = key, x = x, z = z, len = len, yaw = yaw }
end
local function K(kit: string, x: number, z: number, yaw: number, arg: number?): any
	return { kit = kit, x = x, z = z, yaw = yaw, arg = arg }
end

local kinds = {
	-- a farming village around a well
	hamlet = {
		houses = {
			H(-26, -22, 22, 18, 2, 20, 0.35),
			H(24, -26, 20, 16, 1, -15, 0.6),
			H(30, 16, 22, 18, 2, -90, 0.2, "store"),
			H(-30, 20, 18, 16, 1, 90, 0.75),
		},
		art = { A("Well", 0, 0, 9, 0), A("Shack", 2, 36, 16, 180), A("BurntCar", 10, -8, 14, 60) },
		kits = {
			K("lamp", -8, -10, 0),
			K("crate", 8, 28, 20),
			K("barrel", -12, 30, 0),
			K("bench", -7, 5, 40),
		},
		fires = { { 12, 6 } },
		path = { { 0, 0, 8, 74, 0 }, { 0, 0, 8, 60, 90 } },
		crowd = 12,
	},
	-- a broken chapel and its graves
	chapel = {
		houses = { H(-30, 24, 18, 16, 1, 90, 0.5) },
		art = {
			A("RuinChurch", 0, -24, 40, 180),
			A("StoneAngel", 0, 14, 7, 180),
			A("Scarecrow", 32, 24, 5, -60),
			A("DeadBirch", -34, -14, 9, 0),
			A("DeadOak", 34, -10, 15, 120),
		},
		kits = { K("lamp", -10, 4, 0) },
		graves = { rows = 4, cols = 6, x = 14, z = 14, dx = 5, dz = 7 },
		fires = {},
		path = { { 0, 12, 7, 46, 0 } },
		crowd = 14,
	},
	-- a transport helicopter that never made it back
	heli = {
		houses = { H(-30, -24, 20, 16, 1, 45, 0.55, "store") },
		art = {
			A("HeliWreck", 4, 0, 34, 35),
			A("ArmyTent", 32, 24, 16, -120),
			A("ArmyTent", 32, -14, 16, -70),
			A("Barricade", -14, 26, 12, 20),
		},
		kits = {
			K("militaryCrate", 20, 12, 30),
			K("militaryCrate", -12, 16, 70),
			K("sandbags", -20, 8, 90, 10),
			K("sandbags", 14, 32, 0, 10),
			K("generator", 36, 4, 0),
			K("floodlightPost", 22, -26, 45),
		},
		craters = { { 4, 0, 24 } },
		fires = { { 12, -8 }, { -6, 6 } },
		crowd = 12,
	},
	-- a passenger jet torn in two
	jet = {
		houses = { H(-32, 26, 20, 16, 1, 120, 0.7) },
		art = {
			A("JetWreck", 0, -6, 58, 15),
			A("BurntCar", 28, 24, 14, 70),
			A("DeadBirch", -34, -26, 9, 40),
			A("Debris", 24, -24, 16, 0),
		},
		kits = {
			K("crate", 14, 16, 10),
			K("crate", 18, 20, 50),
			K("crate", -8, 18, 70),
			K("bench", 8, 24, 20),
			K("bench", -2, 28, 100),
			K("barrel", -24, 6, 0),
		},
		craters = { { 0, -6, 30 } },
		fires = { { 16, -10 }, { -14, -14 }, { 6, 8 } },
		crowd = 12,
	},
	-- a street that was shelled for days
	war = {
		houses = {
			H(-26, 20, 24, 18, 2, 180, 0.7),
			H(26, 22, 22, 18, 2, 180, 0.45, "store"),
		},
		art = {
			A("RuinBlock", -22, -24, 34, 0),
			A("TankWreck", 14, -4, 22, 70),
			A("Debris", 24, -26, 18, 60),
			A("BurntCar", -14, 2, 14, 15),
			A("Barricade", 36, 0, 12, 90),
		},
		kits = {
			K("sandbags", 4, 12, 0, 12),
			K("sandbags", -36, 2, 90, 10),
			K("barrier", 30, -10, 10),
			K("barrier", 2, -22, 80),
		},
		craters = { { 0, 24, 9 }, { 30, -14, 11 }, { -6, -8, 7 } },
		fires = { { 16, -4 }, { -22, -14 } },
		path = { { 0, 0, 14, 84, 90 } },
		crowd = 16,
	},
	-- a workshop yard under a water tower
	works = {
		houses = { H(-26, -20, 26, 22, 1, 0, 0.4, "works"), H(30, 26, 18, 16, 2, -90, 0.3, "office") },
		art = {
			A("FactoryMachine", 20, -16, 24, -30),
			A("WaterTower", -30, 24, 17, 0),
			A("Tanker", 4, 28, 24, 80),
			A("Dumpster", 36, 4, 9, 90),
		},
		kits = {
			K("container", 0, 8, 10),
			K("container", 6, -34, 90),
			K("barrel", -6, -4, 0, 1),
			K("barrel", -9, -2, 0, 1),
			K("generator", 36, -30, 0),
			K("fence", -10, 38, 0, 24),
		},
		fires = { { 26, -8 } },
		path = { { 0, 0, 12, 70, 0 } },
		crowd = 13,
	},
	-- diggers stopped in the middle of a shift
	pit = {
		houses = { H(-28, 24, 20, 16, 1, 120, 0.35, "office") },
		art = {
			A("Excavator", 2, -4, 28, 40),
			A("WaterTower", 32, 26, 16, 0),
			A("Debris", -26, -20, 20, 30),
			A("Debris", 26, -24, 18, 200),
		},
		kits = {
			K("rock", -14, -30, 0, 3),
			K("rock", 34, -4, 60, 3.4),
			K("rock", 12, -34, 20, 2.6),
			K("container", -36, 0, 80),
			K("barrel", 12, 20, 0, 1),
			K("floodlightPost", -10, 34, 0),
		},
		craters = { { 0, -4, 28 } },
		fires = {},
		crowd = 12,
	},
	-- a ring of stones around something nobody should have woken
	ritual = {
		houses = {},
		art = {
			A("StoneTable", 0, 0, 12, 0),
			A("GiantBones", 0, -30, 36, 0),
			A("Shack", -34, 20, 16, 110),
			A("DeadOak", 30, 26, 15, 0),
			A("DeadBirch", 34, -8, 9, 90),
			A("DeadOak", -32, -14, 15, 200),
			A("Scarecrow", 20, 34, 5, 200),
		},
		kits = {},
		stones = { n = 9, r = 17 },
		candles = { n = 14, r = 9 },
		fires = { { 10, 10 }, { -10, 10 } },
		crowd = 15,
	},
	-- a mill that still turns some nights
	windmill = {
		houses = { H(28, 20, 22, 18, 2, -90, 0.3), H(28, -22, 20, 16, 1, -60, 0.6) },
		art = {
			A("Windmill", -20, -20, 26, 30),
			A("RuinHouse", -24, 24, 26, 120),
			A("DeadBirch", 4, -34, 9, 10),
			A("Well", 4, 6, 8, 0),
		},
		kits = {
			K("crate", 12, 8, 0),
			K("barrel", 14, -8, 0),
			K("fence", 0, 38, 0, 30),
			K("fence", -38, 0, 90, 24),
			K("lamp", 10, -2, 0),
		},
		fires = {},
		path = { { 4, 0, 7, 74, 0 } },
		crowd = 13,
	},
	-- a listening post that heard something answer
	station = {
		houses = { H(-26, 22, 22, 18, 2, 150, 0.3, "office"), H(28, 22, 18, 16, 1, -150, 0.55, "store") },
		art = { A("Dish", 0, -18, 30, 0), A("Bunker", -32, -18, 20, 60), A("Barricade", 0, 34, 12, 0) },
		kits = {
			K("radioTower", 30, -22, 0, 36),
			K("generator", 14, 4, 0),
			K("militaryCrate", -10, 6, 30),
			K("fence", 0, -40, 0, 40),
			K("floodlightPost", 36, 0, 90),
		},
		fires = { { 14, -10 } },
		crowd = 12,
	},
	-- boats stranded far from the waterline
	boats = {
		houses = { H(-28, 22, 18, 16, 1, 110, 0.4), H(28, 24, 20, 16, 2, -110, 0.5, "store") },
		art = {
			A("BoatWreck", -6, -16, 30, 30),
			A("BoatWreck", 26, -20, 22, 130),
			A("Shack", 0, 32, 15, 180),
			A("GiantBones", -34, -12, 20, 70),
		},
		kits = { K("crate", 8, 2, 10), K("crate", -14, 6, 40), K("barrel", 12, 6, 0), K("lamp", 4, 14, 0) },
		fires = { { 4, 8 } },
		crowd = 12,
	},
	-- something fell from the sky, and the soldiers who came to look are still here
	crater = {
		houses = {},
		art = {
			A("AlienPod", 0, 0, 24, 25),
			A("ArmyTent", 32, 20, 16, -110),
			A("ArmyTent", -32, 20, 16, 110),
			A("Bunker", 0, 38, 18, 180),
			A("TankWreck", -30, -18, 21, 60),
		},
		kits = {
			K("floodlightPost", 20, -22, 45),
			K("floodlightPost", -16, 26, 0),
			K("militaryCrate", 22, 28, 10),
			K("generator", 28, -4, 0),
			K("barrier", 16, 16, 45),
			K("barrier", -18, 12, -45),
		},
		craters = { { 0, 0, 34 } },
		crystals = { n = 11, r0 = 14, r1 = 30 },
		fires = {},
		crowd = 15,
	},
	-- a town square; the fountain ran red once
	plaza = {
		houses = {
			H(-28, -26, 22, 18, 2, 45, 0.55),
			H(28, -26, 22, 18, 2, -45, 0.35, "store"),
			H(-28, 28, 20, 16, 1, 135, 0.7),
			H(28, 28, 22, 18, 2, -135, 0.45, "office"),
		},
		art = {
			A("Fountain", 0, 0, 15, 0),
			A("BurntCar", 0, -28, 14, 85),
			A("StoneAngel", 0, 32, 7, 180),
		},
		kits = {
			K("bench", 12, 0, 90),
			K("bench", -12, 0, -90),
			K("lamp", 12, 12, 0),
			K("lamp", -12, -12, 0),
			K("dumpster", 38, 0, 90),
		},
		fires = { { -6, -26 } },
		path = { { 0, 0, 40, 40, 0 } },
		crowd = 17,
	},
	-- townhouses pushed into each other
	town = {
		houses = {
			H(-28, -22, 24, 18, 2, 0, 0.45),
			H(2, -26, 20, 18, 2, 0, 0.8),
			H(30, -20, 20, 18, 2, 0, 0.25, "store"),
			H(-20, 26, 22, 16, 1, 180, 0.6),
		},
		art = {
			A("Bus", 14, 6, 26, 80),
			A("BurntCar", -18, 2, 14, 100),
			A("RuinHouse", 26, 30, 24, 200),
			A("Dumpster", -36, 10, 9, 90),
		},
		kits = { K("lamp", 0, 12, 0), K("barrier", -34, -4, 20), K("crate", 6, 20, 30) },
		fires = { { -20, 2 }, { 6, -18 } },
		path = { { 0, 4, 16, 84, 90 } },
		crowd = 17,
	},
	-- a gang's stronghold (HumanService: armed people who shoot at you and at the infected)
	raiders = {
		houses = { H(0, -28, 24, 18, 2, 0, 0.3, "store") },
		art = {
			A("ArmyTent", -30, -12, 16, 80),
			A("ArmyTent", 30, -10, 16, -80),
			A("BurntCar", -20, 26, 14, 20),
			A("Barricade", 0, 36, 13, 0),
			A("Barricade", 22, 32, 12, -25),
			A("Scarecrow", -32, 10, 5, 70),
		},
		kits = {
			K("tower", 34, 14, 0, 18),
			K("sandbags", 8, 20, 0, 10),
			K("sandbags", -10, 18, 20, 10),
			K("sandbags", -16, -2, 80, 8),
			K("sandbags", 17, 2, 100, 8),
			K("militaryCrate", 6, -14, 0),
			K("militaryCrate", -8, -13, 30),
			K("container", -36, 30, 60),
			K("barrel", 14, -14, 0, 1),
			K("lamp", 0, 8, 0),
		},
		fires = { { 0, 0 } },
		crowd = 0,
		gang = 5,
	},
	-- the last honest people around: they fight, and they come along when asked
	haven = {
		houses = { H(0, -26, 22, 18, 1, 0, 0, "home") },
		art = {
			A("ArmyTent", -26, -14, 16, 70),
			A("ArmyTent", 26, -14, 16, -70),
			A("Bunker", 28, 18, 18, -90),
			A("Barricade", -10, 34, 12, 0),
		},
		kits = {
			K("sandbags", 10, 28, 0, 12),
			K("sandbags", -24, 24, 40, 12),
			K("sandbags", -34, 4, 90, 12),
			K("radioTower", -32, -30, 0, 24),
			K("militaryCrate", 8, -8, 0),
			K("bench", -6, 6, 90),
			K("bench", 6, 6, -90),
			K("bed", -14, -4, 0),
			K("generator", 16, -26, 0),
			K("floodlightPost", 0, 26, 180),
		},
		fires = { { 0, 6 } },
		crowd = 0,
		friends = 3,
	},
}

-- walls players and creatures cannot walk through, per mesh: boxes in fractions of the mesh (centre x, bottom y,
-- centre z, size x, y, z). No entry = one box of 80 % of the mesh.
local solid = {
	Well = { { 0, 0, 0, 0.6, 0.4, 0.6 } },
	WaterTower = {
		{ -0.36, 0, -0.36, 0.1, 0.6, 0.1 },
		{ 0.36, 0, -0.36, 0.1, 0.6, 0.1 },
		{ -0.36, 0, 0.36, 0.1, 0.6, 0.1 },
		{ 0.36, 0, 0.36, 0.1, 0.6, 0.1 },
	},
	Windmill = { { 0, 0, 0, 0.45, 0.95, 0.45 } },
	DeadOak = { { 0, 0, 0, 0.12, 0.7, 0.12 } },
	DeadBirch = { { 0, 0, 0, 0.12, 0.8, 0.12 } },
	GiantBones = { { 0, 0, 0, 0.3, 0.3, 0.8 } },
	Dish = { { 0, 0, 0, 0.5, 0.5, 0.5 } },
	Excavator = { { 0, 0, 0.1, 0.8, 0.55, 0.5 } },
	Fountain = { { 0, 0, 0, 0.92, 0.28, 0.92 }, { 0, 0, 0, 0.3, 0.9, 0.3 } },
	Debris = { { 0, 0, 0, 0.7, 0.45, 0.7 } },
}

return {
	schema = {
		themes = "table",
		sites = "table",
		kinds = "table",
		solid = "table",
		house = "table",
		sets = "table",
		radius = "number",
		nest = "table",
		reward = "table",
		mission = "table",
		light = "table",
	},
	data = {
		themes = themes,
		sites = sites,
		kinds = kinds,
		solid = solid,
		radius = 46, -- every piece stays inside this circle
		-- enterable houses: storey height, wall column width and thickness, door and window openings (studs)
		house = {
			storey = 11,
			column = 4.4,
			thick = 0.9,
			door = { w = 6, h = 8 },
			window = { sill = 3.4, top = 7.8 },
			stairs = { w = 5, run = 12 },
			minWall = 1.6, -- the lowest stump left of a blasted wall
			boards = 0.3, -- share of windows with planks nailed across
		},
		-- furniture per kind of house (ModelFactory/Interiors): ground floor, then upstairs
		sets = {
			home = { { "table", "stove", "sofa", "cabinet" }, { "bed", "shelf", "cabinet" } },
			store = { { "rack", "counter", "crateStack", "shelf" }, { "crateStack", "locker", "shelf" } },
			office = { { "desk", "cabinet", "locker", "desk" }, { "desk", "shelf", "bed" } },
			works = { { "machine", "workbench", "rack", "crateStack" }, { "locker", "shelf" } },
		},
		light = { color = { 255, 186, 110 }, range = 20, brightness = 1.1 },
		-- the infected nest here: they rise when a player comes `wake` studs close, `perWave` every `every` seconds until
		-- `crowd` are up; killing them clears the place for `rest` seconds
		nest = {
			wake = 95,
			inside = 48,
			every = 2.2,
			perWave = 3,
			alive = 12, -- most of one nest standing at the same time
			spread = 34,
			sleepRange = 190,
			sleepAfter = 10,
			rest = 600,
			hpMult = 0.8, -- many, but softer than the ones that roam
		},
		-- first visit of a place, and clearing it; perWorld adds on top for later worlds
		reward = {
			found = { credits = 60, xp = 60 },
			clear = { credits = 260, xp = 240 },
			perWorld = 30,
			range = 130,
		},
		-- side mission purge_<world>: ask the survivors for help, clear a nest, wipe out the gang, come back
		mission = { credits = 900, xp = 700, creditsPerWorld = 180, xpPerWorld = 140 },
	},
}
