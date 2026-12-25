--!strict
-- Story data: chapters, NPCs, radio lines, cutscenes, collectibles (placed at Greywood POIs by StoryService).
local data = {}
data.chapters = {
	{ id = 1, nameKey = "chapter.1" },
	{ id = 2, nameKey = "chapter.2" },
	{ id = 3, nameKey = "chapter.3" },
	{ id = 4, nameKey = "chapter.4" },
	{ id = 5, nameKey = "chapter.5" },
	{ id = 6, nameKey = "chapter.6" },
}
data.npcs = {
	voss = {
		nameKey = "char.voss",
		radioKey = "radio.voss",
		facility = "command",
		color = "Olive",
		barks = { "bark.voss" },
	},
	anvil = {
		nameKey = "char.anvil",
		radioKey = "radio.anvil",
		facility = "armory",
		color = "DarkSteel",
		barks = { "bark.anvil" },
	},
	wrench = {
		nameKey = "char.wrench",
		radioKey = "radio.wrench",
		facility = "garage",
		color = "Rust",
		barks = { "bark.wrench" },
	},
	okafor = {
		nameKey = "char.okafor",
		radioKey = "radio.okafor",
		facility = "medical",
		color = "White",
		barks = { "bark.okafor" },
	},
	tanaka = {
		nameKey = "char.tanaka",
		radioKey = "radio.tanaka",
		facility = "radio",
		color = "Khaki",
		barks = { "bark.tanaka" },
	},
}
-- Phase E54: 3D bodies of people who stand in the world (ServerStorage/ArtLibrary/Creatures). bodies = NPC id -> body;
-- rules = { name pattern, body } for everybody else; height in studs
data.npcArt = {
	height = 5.8,
	besideDoor = 6, -- where the Fort's people stand: studs beside the door and in front of the building
	beforeDoor = 4,
	bodies = {
		voss = "Voss",
		anvil = "Anvil",
		wrench = "Wrench",
		okafor = "Okafor",
		tanaka = "Tanaka",
		kessler = "Kessler",
		pilot = "Tanaka",
		medic = "Okafor",
		survivor = "Ally",
		Trader_Armory = "EchoOperator",
		Trader_Workshop = "EchoOperator",
	},
	rules = { { "^Survivor", "Ally" }, { "^Trader_", "Ally" } },
}
-- radio lines per mission: { speaker, key, seconds }
data.radio = {
	lost_signal = { start = { "voss", "r.lost_signal.start" }, done = { "signal", "r.lost_signal.done" } },
	first_horde = { start = { "voss", "r.first_horde.start" }, done = { "voss", "r.first_horde.done" } },
	find_kessler = { start = { "signal", "r.find_kessler.start" }, done = { "voss", "r.find_kessler.done" } },
	hospital_generator = {
		start = { "kessler", "r.hospital_generator.start" },
		done = { "okafor", "r.hospital_generator.done" },
	},
	mall_abomination = {
		start = { "voss", "r.mall_abomination.start" },
		done = { "voss", "r.mall_abomination.done" },
	},
	raven_recon = { start = { "voss", "r.raven_recon.start" }, done = { "voss", "r.raven_recon.done" } },
	raven_power = { start = { "wrench", "r.raven_power.start" }, done = { "voss", "r.raven_power.done" } },
	find_tanaka = { start = { "voss", "r.find_tanaka.start" }, done = { "tanaka", "r.find_tanaka.done" } },
	iron_foothold = { start = { "voss", "r.iron_foothold.start" }, done = { "voss", "r.iron_foothold.done" } },
	iron_juggernaut = {
		start = { "signal", "r.iron_juggernaut.start" },
		done = { "anvil", "r.iron_juggernaut.done" },
	},
	blackpine_outpost = {
		start = { "tanaka", "r.blackpine_outpost.start" },
		done = { "voss", "r.blackpine_outpost.done" },
	},
	signal_source = {
		start = { "signal", "r.signal_source.start" },
		done = { "signal", "r.signal_source.done" },
	},
	aegis_gate = { start = { "voss", "r.aegis_gate.start" }, done = { "signal", "r.aegis_gate.done" } },
	aegis_cryo = { start = { "signal", "r.aegis_cryo.start" }, done = { "okafor", "r.aegis_cryo.done" } },
	aegis_containment = {
		start = { "signal", "r.aegis_containment.start" },
		done = { "wrench", "r.aegis_containment.done" },
	},
	aegis_datacore = {
		start = { "kessler", "r.aegis_datacore.start" },
		done = { "kessler", "r.aegis_datacore.done" },
	},
	aegis_fabrication = {
		start = { "anvil", "r.aegis_fabrication.start" },
		done = { "signal", "r.aegis_fabrication.done" },
	},
	aegis_prototype = {
		start = { "halvorsen", "r.aegis_prototype.start" },
		done = { "signal", "r.aegis_prototype.done" },
	},
	generic = { start = { "voss", "r.generic.start" }, done = { "voss", "r.generic.done" } },
}
-- Phase E15b: AEGIS specimen hall for the intro film. A dark closed room far outside the play area (always streamed
-- to clients), one inert model of each infected type in a row, a spotlight on each. Camera per specimen: `cam`
-- offset from the specimen's feet, looking at `lookY` above them. Bosses get `bossCam`.
data.showcase = {
	origin = { 0, 400, -2600 },
	spacing = 22,
	types = {
		"Walker",
		"Runner",
		"Crawler",
		"Brute",
		"Armored",
		"Spitter",
		"Toxic",
		"Screamer",
		"Leaper",
		"Bloater",
		"Stalker",
		"Juggernaut",
		"Abomination",
	},
	cam = { 3, 4.5, 10 },
	bossCam = { 8, 12, 28 },
	lookY = 3.5,
	bossLookY = 8,
	light = { 255, 236, 200 },
}

-- cutscenes: camera keyframes relative to a zone centre (offset, lookOffset, seconds) + subtitle keys
data.cutscenes = {
	-- Phase E15b intro film (first play; replay from the pause menu): story cards, a tour of the worlds, every kind
	-- of infected in the AEGIS specimen hall (built by ShowcaseService), how-to-play cards with the player's own
	-- keys, then the Fort. Shot kinds: camera move (zone-relative from/to/look), card (full-screen text), showcase
	-- (one shot per data.showcase.types entry). Hold any key for 1 s to skip.
	intro = {
		zone = "A",
		once = true,
		shots = {
			{ card = "cs.intro.card.title", body = "cs.intro.card.lazarus", t = 7 },
			{
				zone = "F",
				from = { -330, 180, -330 },
				to = { -120, 120, -200 },
				look = { 0, 0, 0 },
				t = 6,
				line = "cs.intro.aegis",
			},
			{
				zone = "B",
				from = { 320, 150, -360 },
				to = { 120, 90, -200 },
				look = { 0, 10, 0 },
				t = 6,
				line = "cs.intro.1",
			},
			{
				zone = "B",
				from = { -300, 70, 100 },
				to = { -120, 45, 40 },
				look = { 60, 10, 0 },
				t = 5,
				line = "cs.intro.greywood",
			},
			{
				zone = "E",
				from = { 330, 120, 260 },
				to = { 150, 80, 120 },
				look = { 0, 5, 0 },
				t = 5,
				line = "cs.intro.airfield",
			},
			{
				zone = "C",
				from = { -320, 140, -320 },
				to = { -140, 90, -160 },
				look = { 0, 10, 0 },
				t = 5,
				line = "cs.intro.ironworks",
			},
			{
				zone = "H",
				from = { 300, 130, 300 },
				to = { 140, 80, 140 },
				look = { 0, 5, 0 },
				t = 5,
				line = "cs.intro.frost",
			},
			{
				zone = "I",
				from = { -320, 170, 320 },
				to = { -150, 110, 150 },
				look = { 0, -10, 0 },
				t = 5,
				line = "cs.intro.quarry",
			},
			{ card = "cs.intro.card.hollow", body = "cs.intro.card.hollow.d", t = 6 },
			{ showcase = true, t = 3.6 },
			{ from = { 0, 120, 420 }, to = { 0, 60, 200 }, look = { 0, 10, 0 }, t = 5, line = "cs.intro.2" },
			{ card = "cs.intro.how1", body = "cs.intro.how1.d", t = 7 },
			{ card = "cs.intro.how2", body = "cs.intro.how2.d", t = 7 },
			{ card = "cs.intro.how3", body = "cs.intro.how3.d", t = 6 },
			{ card = "cs.intro.how4", body = "cs.intro.how4.d", t = 7 },
			{ card = "cs.intro.how5", body = "cs.intro.how5.d", t = 6 },
			{ from = { 0, 18, 150 }, to = { 0, 12, 120 }, look = { 0, 8, -120 }, t = 4, line = "cs.intro.3" },
		},
	},
	signal = {
		zone = "D",
		once = true,
		shots = {
			{
				from = { -20, 60, -120 },
				to = { -45, 30, -170 },
				look = { -60, 4, -220 },
				t = 5,
				line = "cs.signal.1",
			},
			{
				from = { -60, 10, -190 },
				to = { -60, 8, -200 },
				look = { -60, 5, -220 },
				t = 4,
				line = "cs.signal.2",
			},
			{
				from = { -75, 6, -205 },
				to = { -65, 6, -208 },
				look = { -60, 5, -220 },
				t = 5,
				line = "cs.signal.3",
			},
		},
	},
	ending_cure = {
		zone = "F",
		once = false,
		shots = {
			{ from = { 0, 30, 120 }, to = { 0, 60, 40 }, look = { 0, 20, 40 }, t = 5, line = "cs.cure.1" },
			{ from = { -80, 120, 200 }, to = { 0, 220, 300 }, look = { 0, 0, 0 }, t = 6, line = "cs.cure.2" },
		},
	},
	ending_seal = {
		zone = "F",
		once = false,
		shots = {
			{ from = { 0, 40, -320 }, to = { 0, 30, -280 }, look = { 0, 10, 40 }, t = 5, line = "cs.seal.1" },
			{
				from = { 120, 90, -200 },
				to = { 200, 160, -300 },
				look = { 0, 0, 40 },
				t = 6,
				line = "cs.seal.2",
			},
		},
	},
	ending_burn = {
		zone = "F",
		once = false,
		shots = {
			{ from = { 0, 300, 300 }, to = { 0, 260, 200 }, look = { 0, 0, 40 }, t = 5, line = "cs.burn.1" },
			{
				from = { -300, 60, -300 },
				to = { -260, 80, -260 },
				look = { 0, 30, 40 },
				t = 6,
				line = "cs.burn.2",
			},
		},
	},
	kessler = {
		zone = "B",
		once = true,
		shots = {
			{
				from = { -200, 30, -150 },
				to = { -230, 18, -180 },
				look = { -255, 8, -255 },
				t = 4,
				line = "cs.kessler.1",
			},
			{
				from = { -240, 14, -200 },
				to = { -250, 12, -220 },
				look = { -255, 6, -255 },
				t = 4,
				line = "cs.kessler.2",
			},
		},
	},
}
-- Phase E16: story scenes. arrive_<zone> plays the first time a player reaches each world (CinematicService); the
-- first shot carries the world name as its title. boss_reveal is anchored on the boss (shots are offsets from it, times
-- the boss scale) and "@subject" stands for that boss: its name as title, cs.boss.<id> as the line.
data.cinematics = {
	calmRadius = 45, -- an arrival scene waits until no infected is this close
	bossRadius = 300, -- players this close to a boss when it appears see its reveal
	checkEvery = 1.5,
	protectMargin = 4, -- extra seconds of protection (spoken lines can stretch a shot)
}
data.cutscenes.arrive_B = {
	zone = "B",
	once = true,
	shots = {
		{
			zone = "B",
			from = { -330, 190, -330 },
			to = { -200, 120, -210 },
			look = { 0, 20, 0 },
			t = 6,
			title = "zone.B",
			line = "cs.arrive.B.1",
		},
		{
			zone = "B",
			from = { 250, 45, -120 },
			to = { 120, 35, -60 },
			look = { -40, 15, 40 },
			t = 5.5,
			line = "cs.arrive.B.2",
		},
	},
}
data.cutscenes.arrive_E = {
	zone = "E",
	once = true,
	shots = {
		{
			zone = "E",
			from = { 340, 150, -260 },
			to = { 200, 90, -150 },
			look = { 0, 5, 0 },
			t = 6,
			title = "zone.E",
			line = "cs.arrive.E.1",
		},
		{
			zone = "E",
			from = { -200, 30, 180 },
			to = { -80, 22, 120 },
			look = { 60, 8, 0 },
			t = 5.5,
			line = "cs.arrive.E.2",
		},
	},
}
data.cutscenes.arrive_C = {
	zone = "C",
	once = true,
	shots = {
		{
			zone = "C",
			from = { -320, 170, 320 },
			to = { -190, 110, 190 },
			look = { 0, 15, 0 },
			t = 6,
			title = "zone.C",
			line = "cs.arrive.C.1",
		},
		{
			zone = "C",
			from = { 200, 40, -200 },
			to = { 110, 30, -110 },
			look = { 0, 12, 0 },
			t = 5.5,
			line = "cs.arrive.C.2",
		},
	},
}
data.cutscenes.arrive_D = {
	zone = "D",
	once = true,
	shots = {
		{
			zone = "D",
			from = { 320, 140, -320 },
			to = { 190, 90, -190 },
			look = { 0, 8, 0 },
			t = 6,
			title = "zone.D",
			line = "cs.arrive.D.1",
		},
		{
			zone = "D",
			from = { -150, 25, 120 },
			to = { -70, 18, 60 },
			look = { 40, 10, -40 },
			t = 5.5,
			line = "cs.arrive.D.2",
		},
	},
}
data.cutscenes.arrive_H = {
	zone = "H",
	once = true,
	shots = {
		{
			zone = "H",
			from = { -320, 160, 280 },
			to = { -190, 100, 170 },
			look = { 0, 5, 0 },
			t = 6,
			title = "zone.H",
			line = "cs.arrive.H.1",
		},
		{
			zone = "H",
			from = { 180, 30, -150 },
			to = { 90, 22, -70 },
			look = { -40, 6, 40 },
			t = 5.5,
			line = "cs.arrive.H.2",
		},
	},
}
data.cutscenes.arrive_F = {
	zone = "F",
	once = true,
	shots = {
		{
			zone = "F",
			from = { 0, 220, -360 },
			to = { 0, 140, -230 },
			look = { 0, 0, 0 },
			t = 6,
			title = "zone.F",
			line = "cs.arrive.F.1",
		},
		{
			zone = "F",
			from = { 260, 40, 120 },
			to = { 150, 30, 70 },
			look = { 0, 10, 0 },
			t = 5.5,
			line = "cs.arrive.F.2",
		},
	},
}
data.cutscenes.arrive_G = {
	zone = "G",
	once = true,
	shots = {
		{
			zone = "G",
			from = { 330, 170, 330 },
			to = { 200, 110, 200 },
			look = { 0, 10, 0 },
			t = 6,
			title = "zone.G",
			line = "cs.arrive.G.1",
		},
		{
			zone = "G",
			from = { -180, 35, -200 },
			to = { -90, 28, -110 },
			look = { 30, 10, 30 },
			t = 5.5,
			line = "cs.arrive.G.2",
		},
	},
}
data.cutscenes.arrive_I = {
	zone = "I",
	once = true,
	shots = {
		{
			zone = "I",
			from = { -320, 200, -320 },
			to = { -190, 130, -190 },
			look = { 0, -10, 0 },
			t = 6,
			title = "zone.I",
			line = "cs.arrive.I.1",
		},
		{
			zone = "I",
			from = { 220, 45, 180 },
			to = { 120, 35, 100 },
			look = { 0, 0, 0 },
			t = 5.5,
			line = "cs.arrive.I.2",
		},
	},
}
data.cutscenes.boss_reveal = {
	zone = "A", -- unused: every shot is anchored on the boss
	once = false,
	shots = {
		{
			anchor = true,
			from = { -9, 2, -11 },
			to = { -6, 3.2, -8 },
			look = { 0, 2.6, 0 },
			t = 3.4,
			title = "@subject",
		},
		{
			anchor = true,
			from = { 7, 5, 10 },
			to = { 12, 7.5, 16 },
			look = { 0, 2.2, 0 },
			t = 4.6,
			title = "@subject",
			line = "@subject",
		},
	},
}
data.collectibles = {
	{
		id = "doc_1",
		kind = "document",
		titleKey = "doc.1",
		textKey = "doc.1.d",
		poi = "RadioStation",
		slot = 1,
	},
	{ id = "doc_2", kind = "document", titleKey = "doc.2", textKey = "doc.2.d", poi = "Hospital", slot = 2 },
	{ id = "doc_3", kind = "document", titleKey = "doc.3", textKey = "doc.3.d", poi = "Mall", slot = 3 },
	{
		id = "doc_4",
		kind = "document",
		titleKey = "doc.4",
		textKey = "doc.4.d",
		poi = "PoliceStation",
		slot = 4,
	},
	{ id = "doc_5", kind = "document", titleKey = "doc.5", textKey = "doc.5.d", poi = "School", slot = 5 },
	{
		id = "doc_6",
		kind = "document",
		titleKey = "doc.6",
		textKey = "doc.6.d",
		poi = "HarborWarehouse",
		slot = 6,
	},
	{
		id = "doc_7",
		kind = "document",
		titleKey = "doc.7",
		textKey = "doc.7.d",
		poi = "MetroStation",
		slot = 7,
	},
	{
		id = "doc_8",
		kind = "document",
		titleKey = "doc.8",
		textKey = "doc.8.d",
		poi = "Apartments1",
		slot = 8,
	},
	{
		id = "doc_9",
		kind = "document",
		titleKey = "doc.9",
		textKey = "doc.9.d",
		poi = "Apartments2",
		slot = 9,
	},
	{
		id = "doc_10",
		kind = "document",
		titleKey = "doc.10",
		textKey = "doc.10.d",
		poi = "Office",
		slot = 10,
	},
	{
		id = "doc_11",
		kind = "document",
		titleKey = "doc.11",
		textKey = "doc.11.d",
		poi = "ParkingGarage",
		slot = 11,
	},
	{
		id = "doc_12",
		kind = "document",
		titleKey = "doc.12",
		textKey = "doc.12.d",
		poi = "Apartments3",
		slot = 12,
	},
	{ id = "log_1", kind = "audiolog", titleKey = "log.1", textKey = "log.1.d", poi = "School", slot = 21 },
	{
		id = "log_2",
		kind = "audiolog",
		titleKey = "log.2",
		textKey = "log.2.d",
		poi = "HarborWarehouse",
		slot = 22,
	},
	{
		id = "log_3",
		kind = "audiolog",
		titleKey = "log.3",
		textKey = "log.3.d",
		poi = "MetroStation",
		slot = 23,
	},
	{
		id = "log_4",
		kind = "audiolog",
		titleKey = "log.4",
		textKey = "log.4.d",
		poi = "Apartments1",
		slot = 24,
	},
	{
		id = "log_5",
		kind = "audiolog",
		titleKey = "log.5",
		textKey = "log.5.d",
		poi = "Apartments2",
		slot = 25,
	},
	{ id = "log_6", kind = "audiolog", titleKey = "log.6", textKey = "log.6.d", poi = "Office", slot = 26 },
	{
		id = "log_7",
		kind = "audiolog",
		titleKey = "log.7",
		textKey = "log.7.d",
		poi = "ParkingGarage",
		slot = 27,
	},
	{
		id = "log_8",
		kind = "audiolog",
		titleKey = "log.8",
		textKey = "log.8.d",
		poi = "Apartments3",
		slot = 28,
	},
	{
		id = "log_9",
		kind = "audiolog",
		titleKey = "log.9",
		textKey = "log.9.d",
		poi = "RadioStation",
		slot = 29,
	},
	{
		id = "log_10",
		kind = "audiolog",
		titleKey = "log.10",
		textKey = "log.10.d",
		poi = "Hospital",
		slot = 30,
	},
	{
		id = "tag_1",
		kind = "dogtag",
		titleKey = "tag.1",
		textKey = "tag.1.d",
		poi = "Apartments1",
		slot = 41,
	},
	{
		id = "tag_2",
		kind = "dogtag",
		titleKey = "tag.2",
		textKey = "tag.2.d",
		poi = "Apartments2",
		slot = 42,
	},
	{ id = "tag_3", kind = "dogtag", titleKey = "tag.3", textKey = "tag.3.d", poi = "Office", slot = 43 },
	{
		id = "tag_4",
		kind = "dogtag",
		titleKey = "tag.4",
		textKey = "tag.4.d",
		poi = "ParkingGarage",
		slot = 44,
	},
	{
		id = "tag_5",
		kind = "dogtag",
		titleKey = "tag.5",
		textKey = "tag.5.d",
		poi = "Apartments3",
		slot = 45,
	},
	{
		id = "tag_6",
		kind = "dogtag",
		titleKey = "tag.6",
		textKey = "tag.6.d",
		poi = "RadioStation",
		slot = 46,
	},
	{
		id = "doc_13",
		kind = "document",
		titleKey = "doc.13",
		textKey = "doc.13.d",
		poi = "SteelMill",
		slot = 13,
	},
	{
		id = "doc_14",
		kind = "document",
		titleKey = "doc.14",
		textKey = "doc.14.d",
		poi = "Foundry",
		slot = 14,
	},
	{
		id = "doc_15",
		kind = "document",
		titleKey = "doc.15",
		textKey = "doc.15.d",
		poi = "RailYard",
		slot = 15,
	},
	{
		id = "doc_16",
		kind = "document",
		titleKey = "doc.16",
		textKey = "doc.16.d",
		poi = "WorkersHousing",
		slot = 16,
	},
	{
		id = "doc_17",
		kind = "document",
		titleKey = "doc.17",
		textKey = "doc.17.d",
		poi = "RangerStation",
		slot = 17,
	},
	{
		id = "doc_18",
		kind = "document",
		titleKey = "doc.18",
		textKey = "doc.18.d",
		poi = "Bunker",
		slot = 18,
	},
	{
		id = "doc_19",
		kind = "document",
		titleKey = "doc.19",
		textKey = "doc.19.d",
		poi = "Hangar3",
		slot = 19,
	},
	{ id = "doc_20", kind = "document", titleKey = "doc.20", textKey = "doc.20.d", poi = "Tower", slot = 20 },
	{
		id = "log_11",
		kind = "audiolog",
		titleKey = "log.11",
		textKey = "log.11.d",
		poi = "Warehouse1",
		slot = 31,
	},
	{
		id = "log_12",
		kind = "audiolog",
		titleKey = "log.12",
		textKey = "log.12.d",
		poi = "FuelDepot",
		slot = 32,
	},
	{
		id = "log_13",
		kind = "audiolog",
		titleKey = "log.13",
		textKey = "log.13.d",
		poi = "LoggingCamp",
		slot = 33,
	},
	{
		id = "log_14",
		kind = "audiolog",
		titleKey = "log.14",
		textKey = "log.14.d",
		poi = "CaveMouth",
		slot = 34,
	},
	{
		id = "log_15",
		kind = "audiolog",
		titleKey = "log.15",
		textKey = "log.15.d",
		poi = "Bunker",
		slot = 35,
	},
	{
		id = "log_16",
		kind = "audiolog",
		titleKey = "log.16",
		textKey = "log.16.d",
		poi = "Hangar1",
		slot = 36,
	},
	{ id = "tag_7", kind = "dogtag", titleKey = "tag.7", textKey = "tag.7.d", poi = "Cabin1", slot = 47 },
	{ id = "tag_8", kind = "dogtag", titleKey = "tag.8", textKey = "tag.8.d", poi = "Warehouse2", slot = 48 },
	{
		id = "doc_21",
		kind = "document",
		titleKey = "doc.21",
		textKey = "doc.21.d",
		poi = "SecurityGate",
		slot = 71,
	},
	{
		id = "doc_22",
		kind = "document",
		titleKey = "doc.22",
		textKey = "doc.22.d",
		poi = "AdminBlock",
		slot = 72,
	},
	{
		id = "doc_23",
		kind = "document",
		titleKey = "doc.23",
		textKey = "doc.23.d",
		poi = "LabWing",
		slot = 73,
	},
	{
		id = "doc_24",
		kind = "document",
		titleKey = "doc.24",
		textKey = "doc.24.d",
		poi = "AegisBarracks",
		slot = 74,
	},
	{
		id = "doc_25",
		kind = "document",
		titleKey = "doc.25",
		textKey = "doc.25.d",
		poi = "DamControl",
		slot = 75,
	},
	{
		id = "log_17",
		kind = "audiolog",
		titleKey = "log.17",
		textKey = "log.17.d",
		poi = "AdminBlock",
		slot = 76,
	},
	{
		id = "log_18",
		kind = "audiolog",
		titleKey = "log.18",
		textKey = "log.18.d",
		poi = "LabWing",
		slot = 77,
	},
	{
		id = "log_19",
		kind = "audiolog",
		titleKey = "log.19",
		textKey = "log.19.d",
		poi = "AegisMotorpool",
		slot = 78,
	},
	{
		id = "log_20",
		kind = "audiolog",
		titleKey = "log.20",
		textKey = "log.20.d",
		poi = "LakesideInn",
		slot = 79,
	},
	-- Phase E6b: lore at the new landmarks
	{
		id = "doc_26",
		kind = "document",
		titleKey = "doc.26",
		textKey = "doc.26.d",
		poi = "PlaneWreck",
		slot = 81,
	},
	{
		id = "doc_27",
		kind = "document",
		titleKey = "doc.27",
		textKey = "doc.27.d",
		poi = "ContainerPort",
		slot = 82,
	},
	{
		id = "doc_28",
		kind = "document",
		titleKey = "doc.28",
		textKey = "doc.28.d",
		poi = "Harbor",
		slot = 83,
	},
	{
		id = "log_21",
		kind = "audiolog",
		titleKey = "log.21",
		textKey = "log.21.d",
		poi = "Substation",
		slot = 84,
	},
	{
		id = "log_22",
		kind = "audiolog",
		titleKey = "log.22",
		textKey = "log.22.d",
		poi = "SurvivorCamp",
		slot = 85,
	},
	{ id = "tag_9", kind = "dogtag", titleKey = "tag.9", textKey = "tag.9.d", poi = "LookoutNW", slot = 86 },
	-- Phase E7: Raven and Deadwater lore
	{
		id = "doc_29",
		kind = "document",
		titleKey = "doc.29",
		textKey = "doc.29.d",
		poi = "CargoDepot",
		slot = 87,
	},
	{
		id = "log_23",
		kind = "audiolog",
		titleKey = "log.23",
		textKey = "log.23.d",
		poi = "RavenRadar",
		slot = 88,
	},
	{
		id = "doc_30",
		kind = "document",
		titleKey = "doc.30",
		textKey = "doc.30.d",
		poi = "SpillwayTunnel",
		slot = 89,
	},
	{
		id = "log_24",
		kind = "audiolog",
		titleKey = "log.24",
		textKey = "log.24.d",
		poi = "DeadwaterMarsh",
		slot = 90,
	},
	{
		id = "mpart_1",
		kind = "part",
		titleKey = "mpart.1",
		textKey = "mpart.d",
		poi = "ParkingGarage",
		slot = 61,
	},
	{
		id = "mpart_2",
		kind = "part",
		titleKey = "mpart.2",
		textKey = "mpart.d",
		poi = "HarborWarehouse",
		slot = 62,
	},
	{
		id = "mpart_3",
		kind = "part",
		titleKey = "mpart.3",
		textKey = "mpart.d",
		poi = "PoliceStation",
		slot = 63,
	},
	-- Phase E11: 12 hidden ECHO Beacons (all 12 unlock the Beacon operator set), more dog tags, AEGIS documents and logs
	{
		id = "beacon_1",
		kind = "beacon",
		titleKey = "beacon.title",
		textKey = "beacon.d",
		poi = "Mall",
		slot = 91,
	},
	{
		id = "beacon_2",
		kind = "beacon",
		titleKey = "beacon.title",
		textKey = "beacon.d",
		poi = "Hospital",
		slot = 92,
	},
	{
		id = "beacon_3",
		kind = "beacon",
		titleKey = "beacon.title",
		textKey = "beacon.d",
		poi = "SteelMill",
		slot = 93,
	},
	{
		id = "beacon_4",
		kind = "beacon",
		titleKey = "beacon.title",
		textKey = "beacon.d",
		poi = "CaveMouth",
		slot = 94,
	},
	{
		id = "beacon_5",
		kind = "beacon",
		titleKey = "beacon.title",
		textKey = "beacon.d",
		poi = "Tower",
		slot = 95,
	},
	{
		id = "beacon_6",
		kind = "beacon",
		titleKey = "beacon.title",
		textKey = "beacon.d",
		poi = "SecurityGate",
		slot = 96,
	},
	{
		id = "beacon_7",
		kind = "beacon",
		titleKey = "beacon.title",
		textKey = "beacon.d",
		poi = "DamControl",
		slot = 97,
	},
	{
		id = "beacon_8",
		kind = "beacon",
		titleKey = "beacon.title",
		textKey = "beacon.d",
		poi = "LakesideInn",
		slot = 98,
	},
	{
		id = "beacon_9",
		kind = "beacon",
		titleKey = "beacon.title",
		textKey = "beacon.d",
		poi = "MetroStation",
		slot = 99,
	},
	{
		id = "beacon_10",
		kind = "beacon",
		titleKey = "beacon.title",
		textKey = "beacon.d",
		poi = "PlaneWreck",
		slot = 100,
	},
	{
		id = "beacon_11",
		kind = "beacon",
		titleKey = "beacon.title",
		textKey = "beacon.d",
		poi = "RavenRadar",
		slot = 101,
	},
	{
		id = "beacon_12",
		kind = "beacon",
		titleKey = "beacon.title",
		textKey = "beacon.d",
		poi = "DeadwaterMarsh",
		slot = 102,
	},
	{ id = "tag_10", kind = "dogtag", titleKey = "tag.10", textKey = "tag.10.d", poi = "School", slot = 103 },
	{
		id = "tag_11",
		kind = "dogtag",
		titleKey = "tag.11",
		textKey = "tag.11.d",
		poi = "PoliceStation",
		slot = 104,
	},
	{
		id = "tag_12",
		kind = "dogtag",
		titleKey = "tag.12",
		textKey = "tag.12.d",
		poi = "HarborWarehouse",
		slot = 105,
	},
	{
		id = "tag_13",
		kind = "dogtag",
		titleKey = "tag.13",
		textKey = "tag.13.d",
		poi = "MetroStation",
		slot = 106,
	},
	{
		id = "tag_14",
		kind = "dogtag",
		titleKey = "tag.14",
		textKey = "tag.14.d",
		poi = "Foundry",
		slot = 107,
	},
	{
		id = "tag_15",
		kind = "dogtag",
		titleKey = "tag.15",
		textKey = "tag.15.d",
		poi = "RailYard",
		slot = 108,
	},
	{
		id = "tag_16",
		kind = "dogtag",
		titleKey = "tag.16",
		textKey = "tag.16.d",
		poi = "WorkersHousing",
		slot = 109,
	},
	{
		id = "tag_17",
		kind = "dogtag",
		titleKey = "tag.17",
		textKey = "tag.17.d",
		poi = "LoggingCamp",
		slot = 110,
	},
	{
		id = "tag_18",
		kind = "dogtag",
		titleKey = "tag.18",
		textKey = "tag.18.d",
		poi = "RangerStation",
		slot = 111,
	},
	{ id = "tag_19", kind = "dogtag", titleKey = "tag.19", textKey = "tag.19.d", poi = "Cabin1", slot = 112 },
	{
		id = "tag_20",
		kind = "dogtag",
		titleKey = "tag.20",
		textKey = "tag.20.d",
		poi = "Hangar3",
		slot = 113,
	},
	{
		id = "tag_21",
		kind = "dogtag",
		titleKey = "tag.21",
		textKey = "tag.21.d",
		poi = "CargoDepot",
		slot = 114,
	},
	{
		id = "tag_22",
		kind = "dogtag",
		titleKey = "tag.22",
		textKey = "tag.22.d",
		poi = "AegisBarracks",
		slot = 115,
	},
	{
		id = "tag_23",
		kind = "dogtag",
		titleKey = "tag.23",
		textKey = "tag.23.d",
		poi = "AegisMotorpool",
		slot = 116,
	},
	{
		id = "tag_24",
		kind = "dogtag",
		titleKey = "tag.24",
		textKey = "tag.24.d",
		poi = "LookoutNW",
		slot = 117,
	},
	{
		id = "tag_25",
		kind = "dogtag",
		titleKey = "tag.25",
		textKey = "tag.25.d",
		poi = "ContainerPort",
		slot = 118,
	},
	{
		id = "doc_31",
		kind = "document",
		titleKey = "doc.31",
		textKey = "doc.31.d",
		poi = "SecurityGate",
		slot = 119,
	},
	{
		id = "doc_32",
		kind = "document",
		titleKey = "doc.32",
		textKey = "doc.32.d",
		poi = "SecurityGate",
		slot = 120,
	},
	{
		id = "doc_33",
		kind = "document",
		titleKey = "doc.33",
		textKey = "doc.33.d",
		poi = "LabWing",
		slot = 121,
	},
	{
		id = "doc_34",
		kind = "document",
		titleKey = "doc.34",
		textKey = "doc.34.d",
		poi = "LabWing",
		slot = 122,
	},
	{
		id = "doc_35",
		kind = "document",
		titleKey = "doc.35",
		textKey = "doc.35.d",
		poi = "AdminBlock",
		slot = 123,
	},
	{
		id = "doc_36",
		kind = "document",
		titleKey = "doc.36",
		textKey = "doc.36.d",
		poi = "Bunker",
		slot = 124,
	},
	{
		id = "doc_37",
		kind = "document",
		titleKey = "doc.37",
		textKey = "doc.37.d",
		poi = "Tower",
		slot = 125,
	},
	{
		id = "doc_38",
		kind = "document",
		titleKey = "doc.38",
		textKey = "doc.38.d",
		poi = "DamControl",
		slot = 126,
	},
	{
		id = "log_25",
		kind = "audiolog",
		titleKey = "log.25",
		textKey = "log.25.d",
		poi = "LabWing",
		slot = 127,
	},
	{
		id = "log_26",
		kind = "audiolog",
		titleKey = "log.26",
		textKey = "log.26.d",
		poi = "SecurityGate",
		slot = 128,
	},
	{
		id = "log_27",
		kind = "audiolog",
		titleKey = "log.27",
		textKey = "log.27.d",
		poi = "Hospital",
		slot = 129,
	},
	{
		id = "log_28",
		kind = "audiolog",
		titleKey = "log.28",
		textKey = "log.28.d",
		poi = "AdminBlock",
		slot = 130,
	},
	{
		id = "log_29",
		kind = "audiolog",
		titleKey = "log.29",
		textKey = "log.29.d",
		poi = "Hangar1",
		slot = 131,
	},
	{
		id = "log_30",
		kind = "audiolog",
		titleKey = "log.30",
		textKey = "log.30.d",
		poi = "Bunker",
		slot = 132,
	},
}
-- cutscenes played to the squad when a mission completes
data.missionCutscenes = { find_kessler = "kessler", signal_source = "signal" } -- ending_<choice> is played by EndingService
-- story interactables spawned at POIs
-- Phase E11: endgame rewards (Config/Market cosmetics with award = true are never sold)
data.endingRewards = { cure = "HELM_CURE", seal = "VEST_SEAL", burn = "HELM_BURN" }
data.beaconSet = { "HELM_BEACON", "VEST_BEACON" }
data.interactables = {
	{ id = "KesslerCell", poi = "Hospital", locKey = "char.kessler" },
}
data.cutscenes.arrive_J = {
	zone = "J",
	once = true,
	shots = {
		{
			zone = "J",
			from = { -320, 140, -320 },
			to = { -180, 80, -180 },
			look = { 0, 0, 60 },
			t = 6,
			title = "zone.J",
			line = "cs.arrive.J.1",
		},
		{
			zone = "J",
			from = { 200, 40, -60 },
			to = { 110, 32, 20 },
			look = { 0, 8, 150 },
			t = 5.5,
			line = "cs.arrive.J.2",
		},
	},
}
data.cutscenes.arrive_K = {
	zone = "K",
	once = true,
	shots = {
		{
			zone = "K",
			from = { -320, 190, -320 },
			to = { -180, 130, -180 },
			look = { 0, 0, 60 },
			t = 6,
			title = "zone.K",
			line = "cs.arrive.K.1",
		},
		{
			zone = "K",
			from = { 200, 40, -60 },
			to = { 110, 32, 20 },
			look = { 0, 8, 150 },
			t = 5.5,
			line = "cs.arrive.K.2",
		},
	},
}
-- Phase E26: worlds 12-14 (Zone O's shots are relative to the island's ground, 520 studs up)
data.cutscenes.arrive_M = {
	zone = "M",
	once = true,
	shots = {
		{
			zone = "M",
			from = { -320, 120, -340 },
			to = { -200, 70, -220 },
			look = { 0, 10, 80 },
			t = 6,
			title = "zone.M",
			line = "cs.arrive.M.1",
		},
		{
			zone = "M",
			from = { 40, 14, 300 },
			to = { -40, 10, 240 },
			look = { -150, 20, 140 },
			t = 5.5,
			line = "cs.arrive.M.2",
		},
	},
}
data.cutscenes.arrive_N = {
	zone = "N",
	once = true,
	shots = {
		{
			zone = "N",
			from = { 320, 150, -340 },
			to = { 200, 90, -220 },
			look = { 0, 10, 120 },
			t = 6,
			title = "zone.N",
			line = "cs.arrive.N.1",
		},
		{
			zone = "N",
			from = { -40, 8, 0 },
			to = { -20, 7, 20 },
			look = { 0, 9, 40 },
			t = 5.5,
			line = "cs.arrive.N.2",
		},
	},
}
data.cutscenes.arrive_O = {
	zone = "O",
	once = true,
	shots = {
		{
			zone = "O",
			from = { -520, -160, -380 },
			to = { -420, 40, -260 },
			look = { 0, -40, 0 },
			t = 6,
			title = "zone.O",
			line = "cs.arrive.O.1",
		},
		{
			zone = "O",
			from = { -240, 6, 0 },
			to = { -200, 12, 30 },
			look = { 60, 30, 170 },
			t = 5.5,
			line = "cs.arrive.O.2",
		},
	},
}
-- Phase E29: world 18, the final world
data.cutscenes.arrive_S = {
	zone = "S",
	once = true,
	shots = {
		{
			zone = "S",
			from = { -260, 160, -380 },
			to = { -140, 90, -240 },
			look = { 0, 40, 220 },
			t = 6.5,
			title = "zone.S",
			line = "cs.arrive.S.1",
		},
		{
			zone = "S",
			from = { 40, 8, 120 },
			to = { 20, 14, 170 },
			look = { 0, 50, 260 },
			t = 6,
			line = "cs.arrive.S.2",
		},
	},
}
-- Phase E28: worlds 15-17
data.cutscenes.arrive_P = {
	zone = "P",
	once = true,
	shots = {
		{
			zone = "P",
			from = { 300, 140, -360 },
			to = { 180, 90, -240 },
			look = { -150, 40, 200 },
			t = 6,
			title = "zone.P",
			line = "cs.arrive.P.1",
		},
		{
			zone = "P",
			from = { 180, 12, 30 },
			to = { 200, 10, 50 },
			look = { 230, 6, 100 },
			t = 5.5,
			line = "cs.arrive.P.2",
		},
	},
}
data.cutscenes.arrive_Q = {
	zone = "Q",
	once = true,
	shots = {
		{
			zone = "Q",
			from = { -200, 90, -420 },
			to = { -80, 60, -330 },
			look = { 0, 10, 60 },
			t = 6,
			title = "zone.Q",
			line = "cs.arrive.Q.1",
		},
		{
			zone = "Q",
			from = { -60, 6, -80 },
			to = { -30, 6, -50 },
			look = { 0, 4, -20 },
			t = 5.5,
			line = "cs.arrive.Q.2",
		},
	},
}
data.cutscenes.arrive_R = {
	zone = "R",
	once = true,
	shots = {
		{
			zone = "R",
			from = { 250, 40, -380 },
			to = { 150, 20, -250 },
			look = { 0, 15, 200 },
			t = 6,
			title = "zone.R",
			line = "cs.arrive.R.1",
		},
		{
			zone = "R",
			from = { -200, 8, 180 },
			to = { -230, 14, 210 },
			look = { -280, 30, 280 },
			t = 5.5,
			line = "cs.arrive.R.2",
		},
	},
}
data.cutscenes.arrive_L = {
	zone = "L",
	once = true,
	shots = {
		{
			zone = "L",
			from = { -320, 120, -320 },
			to = { -180, 60, -180 },
			look = { 0, 0, 60 },
			t = 6,
			title = "zone.L",
			line = "cs.arrive.L.1",
		},
		{
			zone = "L",
			from = { 200, 40, -60 },
			to = { 110, 32, 20 },
			look = { 0, 8, 150 },
			t = 5.5,
			line = "cs.arrive.L.2",
		},
	},
}
-- Phase E24 "real films" (owner: "make the videos like a real film you create"). In-engine films, not video files:
-- camera moves with fades and a film grade, actors (the world's own infected, soldiers) walking through the shot,
-- effects (explosions, fire, smoke, sparks, flares, lightning), camera shake and a music cue. Actors and effects are
-- client-only presentation built by CutsceneController (Shared/Models/Resident rigs, built-in Fire/Smoke/Explosion;
-- no asset ids). Offsets of `anchor` shots are relative to the anchor (the player on arrival / victory, the boss for
-- boss scenes); `arrival = true` splices in the world's hand-made arrive_<zone> shots.
--   world_<n>   : chapter film, the first time a player reaches world n (its region, or its trial for worlds 12-20)
--   victory_<n> : when world n is completed
--   boss_reveal : every boss's first appearance (E16, now with shake / flash / music)
--   boss_down   : the death of a boss, for the players near it
-- All can be replayed from Pause > Story (in the Fort).
data.film = {
	fade = 0.35, -- black dip at the start / end of every camera shot (s)
	grade = { contrast = 0.14, saturation = -0.22, brightness = -0.02, tint = { 255, 238, 222 } },
	focus = { far = 0.3, near = 0, focusDistance = 32, inFocusRadius = 45 },
	actors = { max = 30, spread = 7, stride = 7, eyes = 0.18, team = 4.5 }, -- team = studs between the players in a chapter film
	shake = { frequency = 9, decay = 2.5 },
	replayZone = "A", -- replays only in the Fort (a playing film protects the player)
	victoryDelay = 2, -- s after the completion, so a boss_down scene plays first
}

-- per world: the effects of its threat shot and how many infected walk at the camera
local looks: { any } = {
	{
		horde = 12,
		fx = {
			{ kind = "fire", at = { 16, 0, 22 } },
			{ kind = "smoke", at = { -18, 0, 34 } },
			{ kind = "explosion", at = { 26, 0, 48 }, delay = 2.6 },
		},
	},
	{
		horde = 10,
		fx = {
			{ kind = "sparks", at = { 10, 6, 20 } },
			{ kind = "smoke", at = { -14, 0, 30 }, color = { 60, 56, 52 } },
			{ kind = "fire", at = { 20, 0, 40 } },
		},
	},
	{
		horde = 9,
		fx = {
			{ kind = "smoke", at = { 0, 0, 28 }, color = { 170, 175, 170 } },
			{ kind = "smoke", at = { -20, 0, 18 }, color = { 150, 155, 150 } },
		},
	},
	{
		horde = 10,
		fx = {
			{ kind = "explosion", at = { 22, 0, 44 }, delay = 1.8 },
			{ kind = "fire", at = { -16, 0, 30 } },
			{ kind = "flare", at = { 0, 30, 60 }, color = { 255, 80, 60 } },
		},
	},
	{
		horde = 8,
		fx = {
			{ kind = "smoke", at = { 0, 0, 24 }, color = { 235, 240, 250 } },
			{ kind = "smoke", at = { 18, 0, 40 }, color = { 225, 232, 245 } },
		},
	},
	{
		horde = 10,
		fx = {
			{ kind = "smoke", at = { -12, 0, 26 }, color = { 120, 130, 125 } },
			{ kind = "flare", at = { 14, 26, 50 }, color = { 255, 120, 60 } },
		},
	},
	{
		horde = 9,
		fx = {
			{ kind = "flash", at = { 0, 8, 30 }, color = { 120, 220, 255 } },
			{ kind = "sparks", at = { 12, 5, 22 } },
			{ kind = "smoke", at = { -16, 0, 34 }, color = { 90, 110, 120 } },
		},
	},
	{
		horde = 10,
		fx = {
			{ kind = "flare", at = { 0, 22, 45 }, color = { 255, 40, 40 } },
			{ kind = "sparks", at = { -10, 6, 24 } },
			{ kind = "explosion", at = { 20, 0, 50 }, delay = 3 },
		},
	},
	{
		horde = 11,
		fx = {
			{ kind = "smoke", at = { 0, 0, 30 }, color = { 120, 200, 90 } },
			{ kind = "flash", at = { 10, 10, 50 }, color = { 160, 255, 120 } },
			{ kind = "fire", at = { -18, 0, 36 } },
		},
	},
	{
		horde = 10,
		fx = {
			{ kind = "sparks", at = { 8, 8, 18 } },
			{ kind = "smoke", at = { -10, 0, 28 }, color = { 70, 70, 75 } },
			{ kind = "flash", at = { 0, 6, 40 }, color = { 255, 220, 160 } },
		},
	},
	{
		horde = 11,
		fx = {
			{ kind = "smoke", at = { 0, 0, 32 }, color = { 205, 175, 130 } },
			{ kind = "explosion", at = { -22, 0, 46 }, delay = 2.2 },
			{ kind = "fire", at = { 18, 0, 38 } },
		},
	},
	{
		horde = 9,
		fx = {
			{ kind = "fire", at = { 18, 0, 34 } },
			{ kind = "smoke", at = { -10, 0, 26 }, color = { 160, 160, 165 } },
		},
	},
	{
		horde = 10,
		fx = {
			{ kind = "smoke", at = { 0, 0, 26 }, color = { 110, 220, 90 } },
			{ kind = "flash", at = { 14, 8, 36 }, color = { 140, 255, 120 } },
		},
	},
	{
		horde = 9,
		fx = {
			{ kind = "lightning", at = { 10, 0, 50 } },
			{ kind = "lightning", at = { -24, 0, 40 }, delay = 2.4 },
			{ kind = "smoke", at = { 0, 0, 30 }, color = { 190, 200, 215 } },
		},
	},
	{
		horde = 10,
		fx = {
			{ kind = "lightning", at = { 0, 0, 46 }, delay = 1 },
			{ kind = "sparks", at = { 14, 8, 24 } },
			{ kind = "sparks", at = { -14, 8, 30 } },
		},
	},
	{
		horde = 12,
		fx = {
			{ kind = "flare", at = { 0, 24, 50 }, color = { 255, 50, 50 } },
			{ kind = "sparks", at = { 12, 6, 22 } },
			{ kind = "fire", at = { -18, 0, 34 } },
		},
	},
	{
		horde = 9,
		fx = {
			{ kind = "smoke", at = { 0, 0, 26 }, color = { 120, 150, 170 } },
			{ kind = "smoke", at = { 16, 0, 42 }, color = { 100, 130, 150 } },
		},
	},
	{
		horde = 10,
		fx = {
			{ kind = "smoke", at = { 0, 0, 28 }, color = { 110, 60, 150 } },
			{ kind = "flash", at = { 0, 10, 44 }, color = { 190, 90, 255 } },
		},
	},
	{
		horde = 11,
		fx = {
			{ kind = "flash", at = { 0, 8, 32 }, color = { 255, 120, 80 } },
			{ kind = "sparks", at = { -12, 6, 22 } },
			{ kind = "explosion", at = { 18, 0, 46 }, delay = 2.8 },
		},
	},
	{
		horde = 14,
		fx = {
			{ kind = "explosion", at = { 24, 0, 52 }, delay = 1.5 },
			{ kind = "explosion", at = { -22, 0, 44 }, delay = 3.2 },
			{ kind = "fire", at = { 0, 0, 40 } },
			{ kind = "lightning", at = { 8, 0, 70 }, delay = 0.6 },
		},
	},
}
data.film.looks = looks

local FINAL_WORLD = require(script.Parent.Campaign).data.finalWorld
for n = 1, 20 do
	local look = looks[n]
	local shots: { any } = {
		{ card = "film.chapter", body = "film.w" .. n .. ".card", t = 5 },
	}
	if n <= 18 then -- worlds with a region (E26: 12-14, E28: 15-17, E29: 18, the last)
		table.insert(shots, { arrival = true })
	else
		-- worlds without a region: an establishing move over the trial arena
		table.insert(shots, {
			anchor = true,
			from = { -60, 42, -60 },
			to = { -30, 26, -34 },
			look = { 0, 4, 20 },
			t = 6,
			caption = "film.caption",
			title = "film.name",
			line = "film.w" .. n .. ".2",
			fx = { look.fx[1] },
		})
	end
	-- the threat: this world's infected walk out of the smoke at the camera
	table.insert(shots, {
		anchor = true,
		from = { -6, 3.5, -4 },
		to = { -2, 4.5, 2 },
		look = { 0, 4, 40 },
		t = 7,
		caption = "film.caption",
		line = "film.w" .. n .. ".1",
		shake = 0.18,
		fx = look.fx,
		actors = { { kind = "infected", n = look.horde, from = { 0, 0, 58 }, to = { 0, 0, 16 } } },
	})
	data.cutscenes["world_" .. n] = { world = n, music = "Tension", once = true, shots = shots }

	local win: { any } = {
		{
			anchor = true,
			from = { 14, 3, -18 },
			to = { 20, 9, -4 },
			look = { 0, 3, 8 },
			t = 6.5,
			caption = "film.caption",
			title = "film.secured",
			line = "film.win.w" .. n,
			fx = {
				{ kind = "flare", at = { 0, 28, 30 }, color = { 90, 255, 120 } },
				{ kind = "smoke", at = { -14, 0, 26 }, color = { 120, 120, 120 } },
			},
			actors = { { kind = "soldier", n = 5, from = { -16, 0, -6 }, to = { 10, 0, 18 } } },
		},
		{
			-- E30a: the campaign ends at Campaign.finalWorld (18): its victory card is the ending, not "next world"
			card = if n < FINAL_WORLD then "film.next" else "film.end",
			body = if n < FINAL_WORLD then "film.next.d" else "film.end.d",
			t = 5,
		},
	}
	data.cutscenes["victory_" .. n] = { world = n, music = "Safe", once = true, shots = win }
end

data.cutscenes.boss_down = {
	zone = "A", -- unused: anchored on the boss
	music = "Boss",
	once = false,
	shots = {
		{
			anchor = true,
			from = { -12, 3, -14 },
			to = { -8, 5, -10 },
			look = { 0, 2, 0 },
			t = 4.2,
			title = "@subject",
			caption = "film.down.caption",
			line = "film.down",
			shake = 0.45,
			fall = true, -- a stand-in boss (replays) falls over
			fx = {
				{ kind = "explosion", at = { 0, 2, 0 }, delay = 0.5 },
				{ kind = "smoke", at = { 0, 0, 0 }, color = { 60, 55, 50 } },
			},
		},
		{
			anchor = true,
			from = { 18, 12, 22 },
			to = { 26, 20, 30 },
			look = { 0, 2, 0 },
			t = 4,
			caption = "film.down.caption",
			fall = true,
			fx = {
				{ kind = "fire", at = { 2, 0, 1 } },
				{ kind = "smoke", at = { -1, 0, -2 }, color = { 50, 48, 45 } },
			},
		},
	},
}
-- E24: the boss reveal gets a flash, shake and the boss music
data.cutscenes.boss_reveal.music = "Boss"
data.cutscenes.boss_reveal.shots[1].fx = { { kind = "flash", at = { 0, 3, 0 }, color = { 255, 80, 60 } } }
data.cutscenes.boss_reveal.shots[2].shake = 0.3
-- Phase E25: the final boss (The Origin, world 20) has its own entrance and death films; data.bossFilms maps a boss
-- to them (others use boss_reveal / boss_down). Offsets are x the boss's scale.
data.bossFilms = { TheOrigin = { reveal = "origin_reveal", down = "origin_down" } }
data.cutscenes.origin_reveal = {
	zone = "A", -- unused: anchored on the boss
	music = "Boss",
	once = false,
	shots = {
		{ card = "film.origin.card.t", body = "film.origin.card", t = 5 },
		{
			anchor = true,
			from = { -12, 0.6, -16 },
			to = { -8, 1, -11 },
			look = { 0, 3, 0 },
			t = 5,
			caption = "film.origin.caption",
			line = "film.origin.1",
			shake = 0.2,
			fx = {
				{ kind = "lightning", at = { 6, 0, 8 } },
				{ kind = "smoke", at = { -3, 0, 2 }, color = { 120, 30, 40 } },
				{ kind = "lightning", at = { -8, 0, 4 }, delay = 2.5 },
			},
		},
		{
			anchor = true,
			from = { -3, 3.2, -4.5 },
			to = { -2, 2.6, -3.4 },
			look = { 0, 2.8, 0 },
			t = 4.5,
			title = "@subject",
			caption = "film.origin.caption",
			line = "@subject",
			shake = 0.5,
			fx = { { kind = "flash", at = { 0, 3, 0 }, color = { 255, 40, 60 } } },
		},
		{
			anchor = true,
			from = { 6, 5, 7 },
			to = { 9, 7, 10 },
			look = { 0, 2, 0 },
			t = 5,
			caption = "film.origin.caption",
			line = "film.origin.2",
			fx = { { kind = "lightning", at = { 3, 0, -4 }, delay = 1 } },
		},
	},
}
data.cutscenes.origin_down = {
	zone = "A",
	music = "Boss",
	once = false,
	shots = {
		{
			anchor = true,
			from = { -6, 1.5, -7 },
			to = { -4, 2.5, -5 },
			look = { 0, 1.5, 0 },
			t = 5,
			title = "@subject",
			caption = "film.down.caption",
			line = "film.origin.down.1",
			shake = 0.7,
			fall = true,
			fx = {
				{ kind = "explosion", at = { 0, 2, 0 }, delay = 0.4 },
				{ kind = "explosion", at = { 2, 1, 1 }, delay = 1.6 },
				{ kind = "explosion", at = { -2, 3, -1 }, delay = 2.8 },
			},
		},
		{
			anchor = true,
			from = { 8, 6, 10 },
			to = { 12, 10, 14 },
			look = { 0, 1, 0 },
			t = 5.5,
			caption = "film.down.caption",
			line = "film.origin.down.2",
			fall = true,
			fx = {
				{ kind = "fire", at = { 0, 0, 0 } },
				{ kind = "smoke", at = { 1, 0, -1 }, color = { 40, 36, 34 } },
				{ kind = "lightning", at = { -4, 0, 6 }, delay = 1.2 },
			},
		},
		{ card = "film.credits", body = "film.credits.d", t = 7 },
	},
}
-- Phase E30a: every boss gets its own entrance film, built from Config/BossLook (camera style, effects, colour):
-- a title card with its name and tagline, its signature camera move with its effects, then the close-up. The Origin
-- keeps its hand-made films.
local BossLook = require(script.Parent.BossLook).data
local STYLE: { [string]: { from: { number }, to: { number }, look: { number } } } = {
	charge = { from = { -2, 0.5, -15 }, to = { -1, 1.2, -7 }, look = { 0, 3, 0 } },
	orbit = { from = { -13, 3, -5 }, to = { 6, 3.5, -12 }, look = { 0, 2.6, 0 } },
	crane = { from = { -4, 20, -10 }, to = { -3, 4, -8 }, look = { 0, 2.5, 0 } },
	rise = { from = { -3.5, 0.4, -6 }, to = { -3, 6.5, -6.5 }, look = { 0, 4.5, 0 } },
}
local FX_AT: { [string]: { at: { number }, delay: number?, tinted: boolean } } = {
	smoke = { at = { -4, 0, 3 }, tinted = false },
	flash = { at = { 0, 3, 0 }, delay = 0.8, tinted = true },
	explosion = { at = { 5, 0, 6 }, delay = 1.4, tinted = false },
	sparks = { at = { 2, 3, -1 }, tinted = true },
	lightning = { at = { 6, 0, 6 }, delay = 0.5, tinted = false },
	fire = { at = { -3, 0, -3 }, tinted = false },
	flare = { at = { 0, 14, 8 }, tinted = true },
	ring = { at = { 0, 0, 0 }, delay = 0.3, tinted = true },
	beam = { at = { 0, 0, 0 }, tinted = true },
}
local bossIds: { string } = {}
for id in BossLook.looks do
	table.insert(bossIds, id)
end
table.sort(bossIds)
for _, id in bossIds do
	local look = BossLook.looks[id]
	if data.bossFilms[id] == nil then
		local st = STYLE[look.style]
		local fx: { any } = {}
		for _, kind in look.fx do
			local f = FX_AT[kind]
			table.insert(fx, {
				kind = kind,
				at = f.at,
				delay = f.delay,
				color = if f.tinted then look.aura else nil,
			})
		end
		data.cutscenes["reveal_" .. id] = {
			zone = "A", -- unused: anchored on the boss
			music = "Boss",
			once = false,
			shots = {
				{ card = "zombie." .. id, body = "boss.tag." .. id, t = 4 },
				{ anchor = true, from = st.from, to = st.to, look = st.look, t = 4.6, shake = 0.25, fx = fx },
				{
					anchor = true,
					from = { -3, 3.2, -4.6 },
					to = { -2, 2.7, -3.4 },
					look = { 0, 2.8, 0 },
					t = 4,
					title = "@subject",
					line = "@subject",
					shake = 0.4,
					fx = { { kind = "flash", at = { 0, 3, 0 }, color = look.aura } },
				},
			},
		}
		data.bossFilms[id] = { reveal = "reveal_" .. id, down = "boss_down" }
	end
end

-- Phase E30a: easter egg films. Owner: "make the easter egg a peak video with cinema and animation". Every egg plays
-- a short film when found (the relic spins in its light, a shock ring, a beam into the sky); the crown, the last egg,
-- plays a long finale, and finding all of them plays the collector's film. Anchored on the egg (or the player).
local Secrets = require(script.Parent.Secrets).data
data.eggFilms = { final = "crown", finale = "egg_finale", all = "egg_all" }
for _, sc in Secrets.list do
	data.cutscenes["egg_" .. sc.id] = {
		zone = "A",
		music = "Safe",
		once = false,
		shots = {
			{
				anchor = true,
				from = { -7, 1.4, -7 },
				to = { -3.6, 2.2, -3.6 },
				look = { 0, 1.6, 0 },
				t = 4.2,
				title = "secret." .. sc.id,
				caption = "film.egg.caption",
				line = "secret." .. sc.id .. ".d",
				fx = {
					{ kind = "relic", at = { 0, 1.6, 0 }, color = sc.color },
					{ kind = "ring", at = { 0, 0, 0 }, delay = 0.6, color = sc.color },
					{ kind = "sparks", at = { 0, 2, 0 }, color = sc.color },
				},
			},
			{
				anchor = true,
				from = { 3, 3, 5 },
				to = { 10, 24, 15 },
				look = { 0, 7, 0 },
				t = 4.2,
				title = "film.egg.title",
				caption = "film.egg.caption",
				fx = {
					{ kind = "relic", at = { 0, 1.6, 0 }, color = sc.color },
					{ kind = "beam", at = { 0, 0, 0 }, color = { 190, 110, 255 } },
					{ kind = "flash", at = { 0, 2, 0 }, color = sc.color, delay = 0.4 },
				},
			},
		},
	}
end
local GOLD = { 255, 205, 80 }
local VIOLET = { 170, 90, 255 }
data.cutscenes.egg_finale = {
	zone = "A",
	music = "Boss",
	once = false,
	shots = {
		{ card = "film.egg.final.t", body = "film.egg.final.card", t = 5 },
		{
			anchor = true,
			from = { -1, 0.6, -12 },
			to = { -0.5, 1.4, -5 },
			look = { 0, 1.8, 0 },
			t = 5.5,
			caption = "film.egg.caption",
			line = "film.egg.final.1",
			shake = 0.12,
			fx = {
				{ kind = "relic", at = { 0, 1.8, 0 }, color = GOLD },
				{ kind = "smoke", at = { -3, 0, 2 }, color = { 70, 40, 110 } },
				{ kind = "lightning", at = { 7, 0, 6 }, delay = 2.2 },
			},
		},
		{
			anchor = true,
			from = { 11, 3, -7 },
			to = { 6, 4.5, 11 },
			look = { 0, 1.8, 0 },
			t = 5.5,
			caption = "film.egg.caption",
			line = "film.egg.final.2",
			shake = 0.2,
			fx = {
				{ kind = "relic", at = { 0, 1.8, 0 }, color = GOLD },
				{ kind = "ring", at = { 0, 0, 0 }, delay = 1, color = VIOLET },
				{ kind = "ring", at = { 0, 0, 0 }, delay = 2.6, color = GOLD },
				{ kind = "sparks", at = { 0, 2.2, 0 }, color = GOLD },
			},
		},
		{
			anchor = true,
			from = { -16, 3, -16 },
			to = { -9, 2.6, -9 },
			look = { 0, 1.8, 0 },
			t = 6,
			caption = "film.egg.caption",
			line = "film.egg.final.3",
			fx = {
				{ kind = "relic", at = { 0, 1.8, 0 }, color = GOLD },
				{ kind = "flare", at = { 6, 16, 10 }, color = VIOLET },
			},
			actors = { { kind = "soldier", n = 6, from = { -22, 0, -18 }, to = { -6, 0, -4 } } },
		},
		{
			anchor = true,
			from = { 4, 4, 6 },
			to = { 28, 64, 38 },
			look = { 0, 26, 0 },
			t = 6.5,
			title = "film.egg.final.title",
			caption = "film.egg.caption",
			line = "film.egg.final.4",
			shake = 0.3,
			fx = {
				{ kind = "relic", at = { 0, 1.8, 0 }, color = GOLD },
				{ kind = "beam", at = { 0, 0, 0 }, color = GOLD },
				{ kind = "flash", at = { 0, 3, 0 }, color = GOLD, delay = 0.3 },
				{ kind = "ring", at = { 0, 0, 0 }, delay = 0.5, color = GOLD },
				{ kind = "lightning", at = { -9, 0, 7 }, delay = 1.8 },
			},
		},
		{ card = "film.egg.final.end.t", body = "film.egg.final.end", t = 6 },
	},
}
data.cutscenes.egg_all = {
	zone = "A",
	music = "Safe",
	once = false,
	shots = {
		{
			anchor = true,
			from = { -10, 3, -12 },
			to = { 8, 9, -14 },
			look = { 0, 4, 0 },
			t = 6,
			title = "film.egg.all.title",
			caption = "film.egg.caption",
			line = "film.egg.all.1",
			fx = {
				{ kind = "flare", at = { -8, 22, 10 }, color = { 255, 80, 60 } },
				{ kind = "flare", at = { 0, 26, 14 }, color = GOLD },
				{ kind = "flare", at = { 8, 22, 10 }, color = { 90, 255, 120 } },
				{ kind = "ring", at = { 0, 0, 0 }, delay = 0.8, color = VIOLET },
				{ kind = "beam", at = { 0, 0, 6 }, color = VIOLET },
			},
			actors = { { kind = "soldier", n = 5, from = { -14, 0, 10 }, to = { -2, 0, 3 } } },
		},
		{ card = "film.egg.all.t", body = "film.egg.all", t = 6 },
	},
}

-- Phase E54: every manga film (Config/Manga) is the cutscene manga_<film>, so the film player, its protection, the
-- Story menu and the test command treat it like any other film.
do
	local Manga = require(script.Parent.Parent.Logic.Manga)
	local manga = require(script.Parent.Manga).data
	for film, f in manga.films do
		local shots = {}
		for _, id in f.pages do
			table.insert(shots, { page = id, t = Manga.pageLength(manga.look, manga.pages[id]) })
		end
		data.cutscenes["manga_" .. film] = { music = f.music, shots = shots }
	end
end

-- Phase H2: the films of the story chapters (Config/Chapters)
for id, film in require(script.Parent.Chapters).films do
	data.cutscenes[id] = film
end
for _, films in require(script.Parent.Chapters).later do
	for id, film in films do
		data.cutscenes[id] = film
	end
end

return {
	schema = {
		chapters = "table",
		npcs = "table",
		npcArt = {
			height = "number",
			besideDoor = "number",
			beforeDoor = "number",
			bodies = "table",
			rules = "table",
		},
		radio = "table",
		cutscenes = "table",
		collectibles = "table",
		interactables = "table",
		missionCutscenes = "table",
		endingRewards = "table",
		beaconSet = "table",
		showcase = "table",
		cinematics = "table",
		film = "table",
		bossFilms = "table",
		eggFilms = { final = "string", finale = "string", all = "string" },
	},
	data = data,
}
