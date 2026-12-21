--!strict
-- Phase E44 (Phase 4, owner: "each world has its own boss, plus mini-bosses and varied zombie types spread across the
-- map"). Every world's two mini-bosses (Config/Ecosystems, tier "miniboss") hold a lair at a place of that world that
-- no mission uses, plus a cave lair in the E43 underground of worlds 1 and 2.
--   lairs   : id, world, mob = Config/Zombies id (the world's own miniboss), poi = Logic/Pois name (+ offset {x, z})
--   wake    : a living player this close (studs) wakes the lair: the mini-boss and its guards spawn
--   guards  : how many of the world's ordinary infected stand with it
--   sleep   : nobody within `sleepRange` for `sleepAfter` seconds: the lair is put back to sleep (mob removed, no
--             reward, wakes again on the next visit)
--   respawn : seconds before a killed lair can wake again
--   reward  : paid to every player within `rewardRange` when the mini-boss dies (on top of the normal kill reward);
--             `first` = extra the first time a player clears that lair (saved in the profile)
--   tick    : seconds between lair checks
-- All numbers are fictional game balance.
return {
	schema = {
		lairs = "table",
		wake = "number",
		guards = "number",
		sleepRange = "number",
		sleepAfter = "number",
		respawn = "number",
		reward = "table",
		rewardRange = "number",
		tick = "number",
		groundSearch = "number",
	},
	data = {
		wake = 110,
		guards = 3,
		sleepRange = 260,
		sleepAfter = 60,
		respawn = 600,
		reward = { credits = 200, xp = 150, first = { credits = 300, xp = 250 } },
		rewardRange = 140,
		tick = 1,
		groundSearch = 14,
		lairs = {
			{ id = "w1_butcher", world = 1, mob = "GreyButcher", poi = "Office" },
			{ id = "w1_warden", world = 1, mob = "GreyWarden", poi = "MetroTunnel" },
			{ id = "w1_jungle", world = 1, mob = "GreyButcher", poi = "OGJungle", offset = { 30, 20 } },
			{ id = "w2_foreman", world = 2, mob = "IronForeman", poi = "Scrapyard" },
			{ id = "w2_crane", world = 2, mob = "IronCrane", poi = "ContainerPort" },
			{ id = "w2_grotto", world = 2, mob = "IronForeman", poi = "DMGrotto", offset = { 20, 20 } },
			{ id = "w3_antler", world = 3, mob = "PineAntler", poi = "LookoutNW" },
			{ id = "w3_rootmother", world = 3, mob = "PineRootmother", poi = "PlaneWreck" },
			{ id = "w4_rampchief", world = 4, mob = "RavenRampChief", poi = "CargoDepot" },
			{ id = "w4_turbine", world = 4, mob = "RavenTurbine", poi = "Hangar3" },
			{ id = "w5_avalanche", world = 5, mob = "FrostAvalanche", poi = "WeatherStation" },
			{ id = "w5_matron", world = 5, mob = "FrostMatron", poi = "SkiLodge" },
			{ id = "w6_winch", world = 6, mob = "PortWinch", poi = "PumpHouse1" },
			{ id = "w6_captain", world = 6, mob = "PortCaptain", poi = "LakesideInn" },
			{ id = "w7_warden", world = 7, mob = "LabWarden", poi = "AdminBlock" },
			{ id = "w7_chimera", world = 7, mob = "LabChimera", poi = "AegisBarracks" },
			{ id = "w8_colonel", world = 8, mob = "BunkerColonel", poi = "GuardHouse" },
			{ id = "w8_tanker", world = 8, mob = "BunkerTanker", poi = "MotorPool" },
			{ id = "w9_reactor", world = 9, mob = "RadReactor", poi = "DeconStation" },
			{ id = "w9_halflife", world = 9, mob = "RadHalfLife", poi = "RuinedHomeA" },
			{ id = "w10_driller", world = 10, mob = "MetroDriller", poi = "SignalBox" },
			{ id = "w10_brood", world = 10, mob = "MetroBrood", poi = "Arcade" },
			{ id = "w11_juggernaut", world = 11, mob = "SandJuggernaut", poi = "QuarryOffice" },
			{ id = "w11_marshal", world = 11, mob = "DesertMarshal", poi = "WorkerCamp" },
			{ id = "w12_bellringer", world = 12, mob = "VillageBellringer", poi = "Farmstead" },
			{ id = "w12_harvester", world = 12, mob = "VillageHarvester", poi = "MillHouse" },
			{ id = "w13_tumor", world = 13, mob = "BioTumor", poi = "CryoBlock" },
			{ id = "w13_surgeon", world = 13, mob = "BioSurgeon", poi = "StaffDorms" },
			{ id = "w14_gargoyle", world = 14, mob = "SkyGargoyle", poi = "KeeperLodge" },
			{ id = "w14_stormcaller", world = 14, mob = "SkyStormcaller", poi = "SkyHangar" },
			{ id = "w15_transformer", world = 15, mob = "VoltTransformer", poi = "SwitchgearHall" },
			{ id = "w15_turbine", world = 15, mob = "VoltTurbine", poi = "CoalStore" },
			{ id = "w16_executioner", world = 16, mob = "Executioner", poi = "WardenOffice" },
			{ id = "w16_kennel", world = 16, mob = "PrisonKennel", poi = "PrisonMess" },
			{ id = "w17_spawn", world = 17, mob = "LeviathanSpawn", poi = "FishMarket" },
			{ id = "w17_hydra", world = 17, mob = "SunkenHydra", poi = "HarbourMaster" },
			{ id = "w18_twin", world = 18, mob = "ShadowTwin", poi = "ResearchArchive" },
			{ id = "w18_weaver", world = 18, mob = "ShadowWeaver", poi = "ContainmentRing" },
		},
	},
}
