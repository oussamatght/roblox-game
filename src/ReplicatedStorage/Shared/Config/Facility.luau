--!strict
-- AEGIS Facility sublevels (Zone F). Each sublevel is an enclosed hall below the campus at offset {x, z} from the
-- zone centre and floor Y = -depth × index. Elevators chain Surface → Sub1 → … → Sub5; descending is gated by the
-- squad's mission (objective "Descend<k>") or by having completed that sublevel's mission before.
return {
	schema = {
		depth = "number",
		hall = "table",
		sublevels = "table",
		lockers = "number",
		breakers = "number",
		hackLength = "number",
		hackShowSeconds = "number",
		hackMaxSeconds = "number",
		hackFailLimit = "number",
		alarmWave = "number",
		elevatorRadius = "number",
		lockerNoise = "number",
		blackLedger = "table",
	},
	data = {
		depth = 60,
		hall = { 120, 20, 120 }, -- width, height, depth of each sublevel hall
		sublevels = {
			{
				id = "Sub1",
				locKey = "poi.sub1",
				offset = { -230, 230 },
				theme = "cryo",
				mission = "aegis_cryo",
				light = { 150, 200, 255 },
			},
			{
				id = "Sub2",
				locKey = "poi.sub2",
				offset = { 0, 230 },
				theme = "containment",
				mission = "aegis_containment",
				light = { 255, 120, 80 },
			},
			{
				id = "Sub3",
				locKey = "poi.sub3",
				offset = { 230, 230 },
				theme = "datacore",
				mission = "aegis_datacore",
				light = { 90, 200, 220 },
			},
			{
				id = "Sub4",
				locKey = "poi.sub4",
				offset = { 230, -230 },
				theme = "fabrication",
				mission = "aegis_fabrication",
				light = { 255, 180, 90 },
			},
			{
				id = "Sub5",
				locKey = "poi.sub5",
				offset = { -230, -230 },
				theme = "choir",
				mission = "aegis_prototype",
				light = { 120, 255, 230 },
			},
		},
		surfaceMission = "aegis_gate", -- mission whose last step is the first descent
		lockers = 4, -- Sub1 keycard: one of N cryo lockers holds the card
		lockerNoise = 2, -- zombies woken by opening a wrong locker
		breakers = 4, -- Sub2 power routing switches
		hackLength = 6, -- Sub3 terminal sequence length
		hackShowSeconds = 4,
		hackMaxSeconds = 35,
		hackFailLimit = 3,
		alarmWave = 8, -- zombies released on a failed hack
		elevatorRadius = 30, -- squadmates within this radius ride along
		-- Phase E11: Black Ledger, AEGIS's surviving automated security (not infected, never PvP). Ceiling turrets and
		-- patrol drones shoot players they can see after a visible red lock-on; bullets work, explosives work better.
		-- Placement: site = POI (Sub1..Sub5 halls or a surface POI); turrets at (x, z) from it, drones orbit it.
		blackLedger = {
			activeRange = 160, -- units only think while a player is this close (cheap when nobody is in the facility)
			respawn = 600, -- seconds before a destroyed unit comes back (only if nobody is near)
			turret = {
				hp = 600,
				armor = 0.3,
				damage = 6, -- tuned in Studio: 8 left a standing player at 8 HP after 6 s under two turrets
				interval = 0.25,
				burst = 6,
				rest = 2,
				windup = 0.9,
				range = 70,
				spread = 0.12,
				xp = 120,
				credits = 60,
			},
			drone = {
				hp = 220,
				armor = 0.1,
				damage = 5,
				interval = 0.4,
				burst = 4,
				rest = 1.2,
				windup = 0.7,
				range = 50,
				spread = 0.18,
				orbit = 18,
				height = 9,
				speed = 0.35,
				xp = 70,
				credits = 35,
			},
			explosiveMult = 2,
			sites = {
				-- gate turrets sit on the roof's south edge, facing the road in; the gate walls are cover
				{ site = "SecurityGate", turrets = { { -14, -8 }, { 14, -8 } }, drones = 0, surface = true },
				{ site = "Sub2", turrets = { { -45, -45 }, { 45, 45 } }, drones = 1 },
				{ site = "Sub3", turrets = { { -45, 45 }, { 45, -45 } }, drones = 2 },
				{ site = "Sub4", turrets = { { -45, -45 }, { 45, -45 }, { 0, 45 } }, drones = 2 },
			},
		},
	},
}
