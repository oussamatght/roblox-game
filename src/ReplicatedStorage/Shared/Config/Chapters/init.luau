--!strict
-- Phase H2: the story chapters played inside levels made in Blender (ServerStorage/Levels, tools/blender).
--   goals  : in order; a goal is done when its flag is set. mark = where the guide points (marks of the level)
--   use    : things to hold E on. at = mark, gives = flag, needs = flags, hold = seconds, piece = kit piece shown there
--   docs   : papers and recordings, at = mark (text: ch.<chapter>.doc.<id>, title .t)
--   loot   : small supplies, once per save
--   foes   : infected at a mark; from = flag that brings them ("" = there from the beginning), awake = they come at once
--   doors  : what the `needs` of a door in the level means: the flag that opens it ("" = never by hand)
-- Every number of the boss and of the escape is here too. Rules: Logic/Chapter. Runs in ChapterService.
-- Optional: next = the chapter that follows, films = { boss, person, take, leave } film ids, music = { calm, later },
--   person = who waits at the mark Ines (body = ArtLibrary/Folk, or piece = a figure from the level's Blender kit), voices = { [flag] = speaker of ch.<id>.say.<flag> }, gift = weapon found inside,
--   boss.wakes / gear / panel / cut / look. Further chapters: one child module each (Hospital).
local Hospital = require(script.Hospital)
local Transmitter = require(script.Transmitter)
local chapters: { any } = {
	{
		id = "Station",
		n = 1,
		world = 1, -- which world's infected look the films use
		code = "0317",
		start = "Start",
		safe = "SafeSpawn",
		save = "Save",
		film = "ch_station_open",
		films = {
			boss = "ch_station_warden",
			person = "ch_station_ines",
			take = "ch_station_end_take",
			leave = "ch_station_end_leave",
		},
		next = "Hospital",
		music = { calm = "DreadA", later = "DreadD" },
		person = { body = "Ines", name = "ch.ines", height = 5.7, goes = "take" }, -- goes = the choice that takes her along
		voices = {},
		goals = {
			{ id = "phone", flag = "phone", mark = "Phone" },
			{ id = "safe", flag = "keycard", mark = "SafeBox" },
			{ id = "fuse", flag = "fuse2", mark = "Fuse_locker" },
			{ id = "fusebox", flag = "fuses", mark = "FuseBox" },
			{ id = "power", flag = "power", mark = "GenSwitch" },
			{ id = "warden", flag = "warden", mark = "Arena" },
			{ id = "ines", flag = "ines", mark = "Ines" },
			{ id = "choice", flag = "choice", mark = "Ines" },
			{ id = "escape", flag = "out", mark = "ExitZone" },
		},
		use = {
			{ id = "phone", at = "Phone", gives = "phone", needs = {}, hold = 0.4, glow = "light" },
			{ id = "fuse2", at = "Fuse_locker", gives = "fuse2", needs = {}, hold = 0.6, glow = true },
			{
				id = "armorykey",
				at = "ArmoryKey",
				gives = "armorykey",
				needs = { "power" },
				hold = 0.4,
				glow = true,
			},
			{ id = "shotgun", at = "Shotgun", gives = "shotgun", needs = {}, hold = 0.8, glow = true },
			{ id = "fuses", at = "FuseBox", gives = "fuses", needs = { "keycard", "fuse2" }, hold = 2 },
			{ id = "power", at = "GenSwitch", gives = "power", needs = { "fuses" }, hold = 3 },
		},
		docs = {
			{ id = "desk", at = "Doc_desk" },
			{ id = "calls", at = "Doc_calls" },
			{ id = "duty", at = "Doc_duty" },
			{ id = "warden", at = "Doc_warden" },
			{ id = "generator", at = "Doc_generator" },
			{ id = "rest", at = "Doc_break" },
			{ id = "cell", at = "Doc_cell" },
			{ id = "ines", at = "Doc_ines" },
		},
		loot = {
			{ at = "L_bull1", ammo = "light", n = 24 },
			{ at = "L_bull2", item = "BANDAGE", n = 1 },
			{ at = "L_cap", ammo = "light", n = 24 },
			{ at = "L_evi1", ammo = "shell", n = 10 },
			{ at = "L_evi2", item = "FRAG", n = 1 },
			{ at = "L_safe1", item = "MEDKIT", n = 1 },
			{ at = "L_safe2", item = "BANDAGE", n = 2 },
			{ at = "L_lock", ammo = "light", n = 30 },
			{ at = "L_arm1", ammo = "shell", n = 14 },
			{ at = "L_arm2", ammo = "medium", n = 45 },
			{ at = "L_gen", item = "BANDAGE", n = 1 },
			{ at = "L_cells", ammo = "shell", n = 8 },
			{ at = "L_corr", ammo = "light", n = 20 },
			{ at = "L_corrb", item = "BANDAGE", n = 1 },
			{ at = "L_disp", item = "MEDKIT", n = 1 },
		},
		foes = {
			{ at = "H_bull1", kind = "Walker", from = "" },
			{ at = "H_bull2", kind = "Walker", from = "" },
			{ at = "H_bull3", kind = "Crawler", from = "" },
			{ at = "H_corr1", kind = "Walker", from = "phone" },
			{ at = "H_lock1", kind = "Runner", from = "fuse2", awake = true },
			{ at = "H_lock2", kind = "Walker", from = "" },
			{ at = "H_stairb", kind = "Walker", from = "" },
			{ at = "H_corrb", kind = "Walker", from = "" },
			{ at = "H_gen1", kind = "Crawler", from = "" },
			{ at = "H_gen2", kind = "Walker", from = "" },
			{ at = "H_cell1", kind = "Walker", from = "power" },
			{ at = "H_cell2", kind = "Walker", from = "power" },
			{ at = "H_evi1", kind = "Runner", from = "power" },
			{ at = "H_arm1", kind = "Walker", from = "power" },
			{ at = "H_lobby1", kind = "Walker", from = "warden" },
			{ at = "H_lobby2", kind = "Runner", from = "warden" },
		},
		doors = {
			power = "power",
			armorykey = "armorykey",
			keycard = "warden", -- the lock needs the card, the power and the end of the lockdown
			warden = "choice",
			sealed = "",
			["end"] = "",
		},
		-- the two doors the story opens or closes by itself
		opens = { { door = "GenCells", flag = "power" }, { door = "CorrCells", flag = "warden" } },
		-- the way back is shut from the moment the fight starts until it is over
		arena = { door = "GenCells", room = "Cells" },
		boss = {
			kind = "StationWarden",
			wakes = "power",
			panel = {
				name = "ch.panel",
				action = "ch.do.panel",
				wait = "ch.panel.wait",
				hold = 0.5,
				color = { 150, 200, 255 },
			},
			look = "current",
			gear = { -- his riot shield and helmet, made in Blender
				{ "riot_shield", "Root", CFrame.new(-1.1, -0.4, -2.5) },
				{ "riot_helmet", "Head", CFrame.new() },
			},
			at = "Warden",
			panels = { "Panel1", "Panel2", "Panel3" },
			shield = 0.12, -- what gets through the shield from the front
			front = 0.35, -- cosine: how wide the shield covers
			stunned = 1.6, -- damage while he hangs in the current
			stun = 7,
			out = 14, -- the live floor lies this far in front of a panel
			reach = 13, -- and is this wide (radius)
			warn = 0.7,
			recharge = 16,
			supply = { light = 24, shell = 4 }, -- for everybody with each panel: nobody gets stuck without bullets
			slam = { every = 7, warn = 1.2, radius = 10, damage = 34, range = 34 },
			rage = 0.45, -- health share at which he calls for help and gets faster
			rageSpeed = 1.3,
			calls = { "H_cell1", "H_cell2" },
			callKind = "Runner",
		},
		escape = {
			seconds = 100,
			after = 25, -- from here on the horde is on top of you
			every = 3.5,
			max = 7,
			spots = {
				"H_lobby1",
				"H_lobby2",
				"H_stairb",
				"H_corrb",
				"H_gen1",
				"H_cell1",
				"H_sally1",
				"H_sally2",
			},
			kinds = { "Walker", "Runner", "Walker" },
			reach = 12, -- studs from the exit mark
		},
		weapon = "COYOTE",
		gift = { use = "shotgun", ammo = "shell", n = 12 },
		reward = { credits = 2500, xp = 900, tokens = 5 },
		again = { credits = 400, xp = 150, tokens = 0 }, -- every further time
	},
	Hospital.def,
	Transmitter.def,
}

local C = {}

-- in-engine films; offsets are studs from the middle of the level (x east, z south, y up)
C.films = {
	ch_station_open = {
		music = "DreadC",
		shots = {
			{ card = "ch.Station.card", body = "ch.Station.card.d", t = 5.5 },
			{
				anchor = true,
				free = true,
				from = { -46, 7, 96 },
				to = { -22, 5, 84 },
				look = { 6, 11, 40 },
				t = 8,
				caption = "ch.Station.place",
				line = "ch.film.open.1",
				fx = { { kind = "smoke", at = { 14, 1, 70 }, color = { 90, 90, 96 } } },
			},
			{
				anchor = true,
				free = true,
				from = { 12, 4, 86 },
				to = { 4, 6, 66 },
				look = { 0, 8, 40 },
				t = 8,
				caption = "ch.Station.place",
				line = "ch.film.open.2",
				actors = { { kind = "soldier", n = 3, from = { 0, 0, 80 }, to = { 0, 0, 52 } } },
			},
			{
				anchor = true,
				from = { 9, 9, 34 },
				to = { 6, 7, 14 },
				look = { 2, 3, 1 },
				t = 8,
				caption = "ch.Station.place",
				line = "ch.film.open.3",
				shake = 0.05,
			},
		},
	},
	ch_station_warden = {
		music = "Boss",
		shots = {
			{
				anchor = true,
				from = { 3, -8, -8 },
				to = { -4, -10, 6 },
				look = { -9.4, -11, 25 },
				t = 6,
				caption = "ch.Station.cells",
				title = "zombie.StationWarden",
				line = "ch.film.warden",
				shake = 0.25,
				fx = { { kind = "sparks", at = { -14, -7, 18 } } },
			},
		},
	},
	ch_station_ines = {
		music = "DreadE",
		shots = {
			{
				anchor = true,
				from = { -11, 6, -21 },
				to = { -6, 5.4, -27 },
				look = { 0, 4.6, -37 },
				t = 7,
				caption = "ch.Station.dispatch",
				line = "ch.film.ines.1",
			},
			{
				anchor = true,
				from = { 5, 5, -30 },
				to = { 3, 5, -32 },
				look = { 0, 4.8, -37.5 },
				t = 8,
				caption = "ch.Station.dispatch",
				line = "ch.film.ines.2",
			},
			{
				anchor = true,
				from = { -3, 5, -31 },
				to = { -2, 5, -33 },
				look = { 0, 4.8, -37.5 },
				t = 8,
				caption = "ch.Station.dispatch",
				line = "ch.film.ines.3",
			},
		},
	},
	ch_station_end_take = {
		music = "DreadB",
		shots = {
			{
				anchor = true,
				free = true,
				from = { -30, 9, 70 },
				to = { -44, 16, 100 },
				look = { -5, 7, 46 },
				t = 7,
				caption = "ch.Station.place",
				line = "ch.film.end.take.1",
				actors = { { kind = "soldier", n = 3, from = { 0, 0.3, 50 }, to = { -18, 0.3, 70 } } },
				fx = { { kind = "fire", at = { 20, 1, 46 } } },
			},
			{ card = "ch.Station.next", body = "ch.film.end.take.2", t = 8 },
		},
	},
	ch_station_end_leave = {
		music = "DreadB",
		shots = {
			{
				anchor = true,
				free = true,
				from = { -30, 9, 70 },
				to = { -44, 16, 100 },
				look = { -5, 7, 46 },
				t = 7,
				caption = "ch.Station.place",
				line = "ch.film.end.leave.1",
				actors = { { kind = "soldier", n = 3, from = { 0, 0.3, 50 }, to = { -18, 0.3, 70 } } },
				fx = { { kind = "fire", at = { 20, 1, 46 } } },
			},
			{ card = "ch.Station.next", body = "ch.film.end.leave.2", t = 8 },
		},
	},
}

-- own creatures: like = the entry of Config/Zombies they start from
C.creatures = {
	StationWarden = {
		like = "Brute",
		nameKey = "zombie.StationWarden",
		descKey = "zombie.StationWarden.d",
		tier = "miniboss",
		art = "StationWarden",
		hp = 1500,
		speed = 9,
		damage = 26,
		attackRange = 7.5,
		attackCd = 2.2,
		sight = 220,
		scale = 1.35,
		armor = 0,
		xp = 260,
		credits = 200,
		special = "none",
		weight = 0,
		minThreat = 99,
		nightOnly = false,
	},
	WardMatron = Hospital.creatures.WardMatron,
	TheCantor = Transmitter.creatures.TheCantor,
}

return {
	schema = {
		list = "table",
		site = { at = "table", gap = "number", max = "number", early = "number" },
		look = "table",
		guest = "table",
		prompt = "number",
		hud = { hide = "table" },
		link = { map = "string", ttl = "number", every = "number" },
		reach = "number",
		tick = "number",
		calm = "number",
		idle = "table",
	},
	data = {
		list = chapters,
		-- levels stand far south of every world; each running story gets its own copy
		site = { at = { 0, 60, -5000 }, gap = 420, max = 4, early = 4 },
		-- the calm screen of a chapter: parts of the open world's HUD that are put away meanwhile (Gui or Gui/Child)
		hud = {
			hide = {
				"HUD/MenuBar",
				"HUD/MissionCard",
				"HUD/Compass",
				"HUD/Wallet",
				"HUD/MoneyDeltas",
				"HUD/Objective",
				"MissionGuide/EdgeArrow",
				"Minimap/Minimap",
				"Tutorial/*",
				"FortHUD/*",
				"SupplyHint/*",
			},
		},
		link = { map = "EchoStories", ttl = 75, every = 25 }, -- StoryLinkService: cards of running stories
		prompt = 9,
		idle = { range = 60, breath = 0.5, sway = 0.7, turn = 9 }, -- H9: Ines, Tomas and Jonas, in degrees
		reach = 15,
		tick = 0.3,
		calm = 0.75, -- infected inside are this fast: narrow rooms need time to react
		guest = { credits = 1200, xp = 500 }, -- a friend's first time through, on the friend's own save
		-- LightingController: the air of a level
		look = {
			Station = {
				clock = 2.4, -- its own night on this client; the server's clock goes on for everybody else
				ambient = { 30, 33, 38 },
				outdoor = { 46, 56, 80 },
				fog = { 60, 72, 86 },
				density = 0.26,
				haze = 1.2,
				brightness = 1.1,
				diffuse = 0.22,
				specular = 0.35,
				contrast = 0.1,
				saturation = -0.16,
				tint = { 236, 244, 246 },
			},
			Hospital = Hospital.look,
			Transmitter = Transmitter.look,
		},
	},
	films = C.films, -- chapter 1
	later = { Hospital.films, Transmitter.films }, -- the chapters after it
	creatures = C.creatures,
}
