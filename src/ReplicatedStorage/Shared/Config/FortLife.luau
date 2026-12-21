--!strict
-- Phase E18: the living Fort. Ambient residents with daily routines, built and animated on each client
-- (FortLifeController; presentation only, no gameplay effect, no network traffic). Positions are Fort Sentinel
-- coordinates (Zone A centre = world 0,0; the gate is in the south wall, +Z). `face` is a yaw in degrees:
-- 0 = facing north (-Z), 90 = west (-X), 180 = south (+Z), -90 = east (+X).
--
-- Routines: a list of steps { spot, act, dur, carry?, run? } done in order and repeated. Acts are animation poses
-- (Logic/FortLife.POSES); "vanish" = go inside (hidden until the routine changes). A routine may instead be
-- "wander": pick random spots from wander.spots and an act from wander.acts. Each resident has day / night / siege
-- routines (siege = Workspace SiegeState warn / wave / breached).
local data = {
	-- walk grid built at runtime from the real Fort geometry (so base-upgrade dressing is avoided)
	grid = {
		half = 182,
		cell = 3,
		scanHeight = { 0.9, 5.5 },
		perFrame = 1500,
		nearWallCost = 0.5,
		snapRadius = 8,
	},
	activeRadius = 420, -- residents only run while the camera is this close to the Fort centre
	lod = { full = 50, half = 120, far = 220, farEvery = 30 }, -- every frame / 2nd / 4th frame; beyond far every 30th
	speed = { walk = 5.5, run = 13, turn = 8 }, -- studs/s, studs/s, yaw smoothing rate
	day = { from = 6.5, to = 19.5 }, -- Lighting.ClockTime counted as day
	seed = 1818,
	-- client-built props the residents use (procedural parts, no asset ids)
	props = {
		cotHeight = 1.6, -- top of a cot; patients lie on it
		fire = { size = 4, heat = 7, light = 24, brightness = 2.4 }, -- campfire, lit at night only
		potFire = { size = 1.4, heat = 3 },
		crates = 4, -- crates in each runner pile
	},
	stride = 1.15, -- walk-cycle radians per stud
	bob = 0.14, -- body rise per step (studs)
	react = {
		faceRadius = 9, -- idle residents turn to look at a player this close
		greetRadius = 7,
		greetChance = 0.35,
		greetCooldown = 28, -- per resident
		bubbleSeconds = 3.8,
		saluteRadius = 6,
		saluteCooldown = 45,
		blockRadius = 3.2, -- a player this close in front makes a walker wait
		blockWait = 3,
		checkEvery = 0.3,
	},
	spots = {
		gate = { x = 0, z = 156 },
		gateL = { x = -15, z = 166, face = 180 },
		gateR = { x = 15, z = 166, face = 180 },
		gateL2 = { x = -26, z = 160, face = 180 },
		gateR2 = { x = 26, z = 160, face = 180 },
		plaza = { x = 0, z = 124 },
		plazaW = { x = -24, z = 112 },
		plazaE = { x = 34, z = 112 },
		campfire = { x = 22, z = 132 }, -- the fire itself (prop); seats are fire1..fire4
		fire1 = { x = 22, z = 127.5, face = 180 },
		fire2 = { x = 22, z = 136.5, face = 0 },
		fire3 = { x = 17.5, z = 132, face = -90 },
		fire4 = { x = 26.5, z = 132, face = 90 },
		messFront = { x = -6, z = 30, face = 0 },
		pot = { x = 9, z = 26 }, -- cook's pot (prop)
		cook = { x = 9, z = 30, face = 0 },
		talkA = { x = -14, z = 34, face = -90 },
		talkB = { x = -10, z = 34, face = 90 },
		market = { x = 0, z = -48, face = 0 },
		marketL = { x = -28, z = -48, face = 0 },
		marketR = { x = 28, z = -48, face = 0 },
		medical = { x = -66, z = 60, face = 90 },
		cot1 = { x = -64, z = 38 }, -- cots (props) run along Z; patients lie on them
		cot2 = { x = -64, z = 47 },
		kneel1 = { x = -59.5, z = 38, face = 90 },
		kneel2 = { x = -59.5, z = 47, face = 90 },
		garageBay = { x = 95, z = -34, face = 0 },
		car = { x = 90, z = -22 }, -- car on stands (prop)
		weld1 = { x = 85.5, z = -22, face = -90 },
		weld2 = { x = 94.5, z = -25, face = 90 },
		garageCrates = { x = 72, z = -32, face = 0 },
		armoryCrates = { x = -110, z = -34, face = 0 },
		armoryGuard = { x = -100, z = -36, face = 180 },
		command = { x = 4, z = -92, face = 0 },
		radio = { x = 126, z = -100, face = 0 },
		workshop = { x = -142, z = -102, face = 0 },
		barracks = { x = 95, z = 62, face = 0 }, -- the door residents "vanish" into
		p1 = { x = -172, z = -166 },
		p2 = { x = 172, z = -166 },
		p3 = { x = 172, z = 164 },
		p4 = { x = -172, z = 164 },
	},
	-- clothing per role: uniform, vest/apron, hat ("cap", "helmet", "beret", "chef", "none", "hood")
	looks = {
		guard = { uniform = { 75, 83, 32 }, vest = { 52, 58, 30 }, hat = "helmet", rifle = true },
		patrol = { uniform = { 92, 88, 60 }, vest = { 52, 58, 30 }, hat = "helmet", rifle = true },
		mechanic = { uniform = { 48, 70, 110 }, vest = { 40, 44, 48 }, hat = "cap" },
		medic = { uniform = { 225, 225, 220 }, vest = { 170, 40, 40 }, hat = "none" },
		patient = { uniform = { 150, 140, 120 }, vest = { 120, 110, 95 }, hat = "none" },
		cook = { uniform = { 235, 235, 230 }, vest = { 200, 200, 195 }, hat = "chef" },
		runner = { uniform = { 110, 98, 70 }, vest = { 70, 62, 44 }, hat = "beret" },
		refugee = { uniform = { 120, 100, 80 }, vest = { 90, 80, 70 }, hat = "hood", varied = true },
	},
	-- civilian clothing picked per refugee (seeded)
	civilian = {
		{ 128, 50, 45 },
		{ 60, 80, 120 },
		{ 95, 110, 70 },
		{ 140, 120, 90 },
		{ 70, 70, 75 },
		{ 160, 140, 60 },
		{ 100, 60, 100 },
	},
	skins = { { 234, 192, 160 }, { 198, 146, 108 }, { 141, 96, 66 }, { 96, 64, 44 } },
	barks = {
		guard = { "life.guard.1", "life.guard.2", "life.guard.3" },
		patrol = { "life.patrol.1", "life.patrol.2" },
		mechanic = { "life.mech.1", "life.mech.2", "life.mech.3" },
		medic = { "life.medic.1", "life.medic.2" },
		patient = { "life.patient.1" },
		cook = { "life.cook.1", "life.cook.2" },
		runner = { "life.runner.1", "life.runner.2" },
		refugee = { "life.refugee.1", "life.refugee.2", "life.refugee.3", "life.refugee.4", "life.refugee.5" },
		night = { "life.night.1" },
		siege = { "life.siege.1", "life.siege.2" },
		excuse = { "life.excuse" },
	},
	wander = {
		spots = { "plaza", "plazaW", "plazaE", "messFront", "market", "marketL", "marketR", "medical" },
		acts = { "idle", "idle", "talk", "sit" },
		dur = { 9, 24 },
	},
	residents = {
		{
			id = "gateL",
			role = "guard",
			day = { { spot = "gateL", act = "guard", dur = 600 } },
			night = { { spot = "gateL", act = "guard", dur = 600 } },
			siege = { { spot = "gateL", act = "guard", dur = 600, run = true } },
		},
		{
			id = "gateR",
			role = "guard",
			day = { { spot = "gateR", act = "guard", dur = 600 } },
			night = { { spot = "gateR", act = "guard", dur = 600 } },
			siege = { { spot = "gateR", act = "guard", dur = 600, run = true } },
		},
		{
			id = "armoryGuard",
			role = "guard",
			day = { { spot = "armoryGuard", act = "guard", dur = 600 } },
			night = { { spot = "armoryGuard", act = "guard", dur = 600 } },
			siege = { { spot = "gateL2", act = "guard", dur = 600, run = true } },
		},
		{
			id = "patrolA",
			role = "patrol",
			day = {
				{ spot = "p1", act = "idle", dur = 4 },
				{ spot = "p2", act = "idle", dur = 4 },
				{ spot = "p3", act = "idle", dur = 4 },
				{ spot = "p4", act = "idle", dur = 4 },
			},
			night = {
				{ spot = "p1", act = "idle", dur = 3 },
				{ spot = "p2", act = "idle", dur = 3 },
				{ spot = "p3", act = "idle", dur = 3 },
				{ spot = "p4", act = "idle", dur = 3 },
			},
			siege = { { spot = "gateR2", act = "guard", dur = 600, run = true } },
		},
		{
			id = "patrolB",
			role = "patrol",
			day = {
				{ spot = "p3", act = "idle", dur = 5 },
				{ spot = "p2", act = "idle", dur = 5 },
				{ spot = "p1", act = "idle", dur = 5 },
				{ spot = "p4", act = "idle", dur = 5 },
			},
			night = {
				{ spot = "p3", act = "idle", dur = 3 },
				{ spot = "p2", act = "idle", dur = 3 },
				{ spot = "p1", act = "idle", dur = 3 },
				{ spot = "p4", act = "idle", dur = 3 },
			},
			siege = { { spot = "gate", act = "guard", dur = 600, run = true } },
		},
		{
			id = "mechA",
			role = "mechanic",
			day = {
				{ spot = "weld1", act = "weld", dur = 22 },
				{ spot = "garageBay", act = "work", dur = 8 },
			},
			night = { { spot = "barracks", act = "vanish", dur = 600 } },
			siege = { { spot = "barracks", act = "vanish", dur = 600, run = true } },
		},
		{
			id = "mechB",
			role = "mechanic",
			day = {
				{ spot = "weld2", act = "work", dur = 16 },
				{ spot = "garageCrates", act = "idle", dur = 6 },
				{ spot = "weld2", act = "weld", dur = 14 },
			},
			night = { { spot = "barracks", act = "vanish", dur = 600 } },
			siege = { { spot = "barracks", act = "vanish", dur = 600, run = true } },
		},
		{
			id = "medic",
			role = "medic",
			day = {
				{ spot = "kneel1", act = "kneel", dur = 14 },
				{ spot = "kneel2", act = "kneel", dur = 14 },
				{ spot = "medical", act = "idle", dur = 8 },
			},
			night = {
				{ spot = "kneel1", act = "kneel", dur = 18 },
				{ spot = "kneel2", act = "kneel", dur = 18 },
			},
			siege = { { spot = "medical", act = "idle", dur = 600, run = true } },
		},
		{
			id = "patient1",
			role = "patient",
			day = { { spot = "cot1", act = "lie", dur = 600 } },
			night = { { spot = "cot1", act = "lie", dur = 600 } },
			siege = { { spot = "cot1", act = "lie", dur = 600 } },
		},
		{
			id = "patient2",
			role = "patient",
			day = { { spot = "cot2", act = "lie", dur = 600 } },
			night = { { spot = "cot2", act = "lie", dur = 600 } },
			siege = { { spot = "cot2", act = "lie", dur = 600 } },
		},
		{
			id = "cook",
			role = "cook",
			day = {
				{ spot = "cook", act = "stir", dur = 30 },
				{ spot = "messFront", act = "idle", dur = 6 },
			},
			night = { { spot = "barracks", act = "vanish", dur = 600 } },
			siege = { { spot = "barracks", act = "vanish", dur = 600, run = true } },
		},
		{
			id = "runnerA",
			role = "runner",
			day = {
				{ spot = "garageCrates", act = "work", dur = 3 },
				{ spot = "armoryCrates", act = "work", dur = 3, carry = true },
			},
			night = { { spot = "barracks", act = "vanish", dur = 600 } },
			siege = { { spot = "barracks", act = "vanish", dur = 600, run = true } },
		},
		{
			id = "runnerB",
			role = "runner",
			day = {
				{ spot = "armoryCrates", act = "work", dur = 3 },
				{ spot = "garageCrates", act = "work", dur = 3, carry = true },
			},
			night = { { spot = "barracks", act = "vanish", dur = 600 } },
			siege = { { spot = "barracks", act = "vanish", dur = 600, run = true } },
		},
		{
			id = "refugee1",
			role = "refugee",
			day = "wander",
			night = { { spot = "fire1", act = "sit", dur = 600 } },
			siege = { { spot = "barracks", act = "vanish", dur = 600, run = true } },
		},
		{
			id = "refugee2",
			role = "refugee",
			day = "wander",
			night = { { spot = "fire2", act = "sit", dur = 600 } },
			siege = { { spot = "barracks", act = "vanish", dur = 600, run = true } },
		},
		{
			id = "refugee3",
			role = "refugee",
			day = "wander",
			night = { { spot = "fire3", act = "talk", dur = 600 } },
			siege = { { spot = "barracks", act = "vanish", dur = 600, run = true } },
		},
		{
			id = "refugee4",
			role = "refugee",
			day = { { spot = "talkA", act = "talk", dur = 600 } },
			night = { { spot = "fire4", act = "sit", dur = 600 } },
			siege = { { spot = "barracks", act = "vanish", dur = 600, run = true } },
		},
		{
			id = "refugee5",
			role = "refugee",
			day = { { spot = "talkB", act = "idle", dur = 600 } },
			night = { { spot = "barracks", act = "vanish", dur = 600 } },
			siege = { { spot = "barracks", act = "vanish", dur = 600, run = true } },
		},
		{
			id = "refugee6",
			role = "refugee",
			day = "wander",
			night = { { spot = "barracks", act = "vanish", dur = 600 } },
			siege = { { spot = "barracks", act = "vanish", dur = 600, run = true } },
		},
	},
}

return {
	schema = {
		grid = "table",
		activeRadius = "number",
		lod = "table",
		speed = "table",
		day = "table",
		seed = "number",
		props = "table",
		stride = "number",
		bob = "number",
		react = "table",
		spots = "table",
		looks = "table",
		civilian = "table",
		skins = "table",
		barks = "table",
		wander = "table",
		residents = "table",
	},
	data = data,
}
