--!strict
-- Phase E6a: doors, safe houses, supply caches and furnished interiors for Greywood (B), Ironworks (C) and
-- Blackpine (D). Positions are {x, z} relative to the zone centre (Config.Zones[zone].center), like ZoneLayouts.
-- Doors: every building in B/C/D gets a hinged front door; zombies pressed against a closed door bash it open.
-- Safe houses: small reinforced buildings that a squad secures (hold the door prompt with no infected nearby). Once
-- secured for the server they shelter players (InShelter: zombies ignore you, fast travel works from there), and
-- offer a bed (full heal, cooldown), a stash (your warehouse) and a supply cache.
-- Caches: lockers/crates rolled from Config.LootTables[tier.lootTable] through LootService, per-player cooldown.
-- Interiors: furniture set per building, chosen by name (`byBuilding`), built by ModelFactory/Interiors.
return {
	schema = {
		zones = "table",
		door = "table",
		secure = "table",
		rest = "table",
		safehouses = "table",
		cacheTiers = "table",
		caches = "table",
		interiors = "table",
		byBuilding = "table",
		furnish = "table",
		groundY = "table",
	},
	data = {
		zones = { "B", "C", "D", "E", "G", "H" }, -- regions whose buildings get doors + interiors (E/G/H: Phase E7)
		groundY = { B = 0.6, C = 0.05, D = 0.05, E = 0.05, G = 0.05, H = 0.05 }, -- walkable surface height (Greywood blocks have a raised sidewalk)
		door = {
			width = 5.8,
			height = 7.9,
			swing = 0.35, -- seconds to open/close
			angle = 100, -- degrees, swings inward
			toggleCooldown = 0.6,
			bashRange = 6, -- zombies within this distance of a closed door bash it
			bashPerZombie = 1, -- per second per zombie (hp)
			hp = 8,
			brokenFor = 45, -- a bashed-open door can't be closed for this long
			tick = 1,
		},
		secure = {
			hold = 2.5,
			clearRadius = 45, -- no living infected this close to the safe house
			xp = 150,
			credits = 120,
		},
		rest = { cooldown = 300, heal = 1000 },
		safehouses = {
			{
				id = "SH_B",
				zone = "B",
				pos = { -75, 225 },
				w = 26,
				d = 20,
				color = "Khaki",
				locKey = "shelter.SH_B",
			},
			{
				id = "SH_C",
				zone = "C",
				pos = { 100, 250 },
				w = 26,
				d = 20,
				color = "Concrete",
				locKey = "shelter.SH_C",
			},
			{
				id = "SH_D",
				zone = "D",
				pos = { 110, -40 },
				w = 24,
				d = 18,
				color = "Wood",
				locKey = "shelter.SH_D",
			},
			-- Phase E7
			{
				id = "SH_E",
				zone = "E",
				pos = { -60, 40 },
				w = 26,
				d = 20,
				color = "Steel",
				locKey = "shelter.SH_E",
			},
			{
				id = "SH_G",
				zone = "G",
				pos = { -100, 130 },
				w = 24,
				d = 18,
				color = "Wood",
				locKey = "shelter.SH_G",
			},
			{
				id = "SH_H",
				zone = "H",
				pos = { 130, 40 },
				w = 24,
				d = 18,
				color = "Wood",
				locKey = "shelter.SH_H",
			},
		},
		cacheTiers = {
			civil = { lootTable = "cacheCivil", cooldown = 600, rich = false, locKey = "cache.civil" },
			military = { lootTable = "cacheMilitary", cooldown = 900, rich = true, locKey = "cache.military" },
		},
		-- military caches sit at dangerous spots (police, mill, bunker); civil ones in back streets and camps
		caches = {
			{ zone = "B", pos = { -225, 225 }, tier = "civil" },
			{ zone = "B", pos = { 75, 225 }, tier = "civil" },
			{ zone = "B", pos = { 185, 195 }, tier = "military" },
			{ zone = "B", pos = { 75, -272 }, tier = "military" },
			{ zone = "C", pos = { -240, -10 }, tier = "civil" },
			{ zone = "C", pos = { 260, 40 }, tier = "civil" },
			{ zone = "C", pos = { -120, -20 }, tier = "military" },
			{ zone = "D", pos = { -270, 40 }, tier = "civil" },
			{ zone = "D", pos = { 150, 180 }, tier = "civil" },
			{ zone = "D", pos = { -20, -180 }, tier = "military" },
			-- Phase E7
			{ zone = "E", pos = { 300, 200 }, tier = "civil" },
			{ zone = "E", pos = { -300, -120 }, tier = "civil" },
			{ zone = "E", pos = { 230, -105 }, tier = "military" },
			{ zone = "G", pos = { -290, 60 }, tier = "civil" },
			{ zone = "G", pos = { 240, 120 }, tier = "military" },
			{ zone = "H", pos = { -260, -240 }, tier = "civil" },
			{ zone = "H", pos = { -30, 230 }, tier = "civil" },
			{ zone = "H", pos = { 250, -60 }, tier = "military" },
		},
		-- grid cell size, one piece per `perCells` free cells, capped per floor (part budget)
		furnish = { cell = 9, perCells = 4, maxPerFloor = 12, keepOut = 4.5 },
		-- piece lists per interior kind, placed on a grid that keeps the door lane and stairwell clear
		interiors = {
			residential = { "bed", "sofa", "table", "shelf", "cabinet", "bed", "table" },
			office = { "desk", "desk", "cabinet", "desk", "shelf", "table" },
			clinic = { "bed", "bed", "cabinet", "desk", "bed", "locker" },
			store = { "rack", "rack", "counter", "rack", "rack", "shelf" },
			industrial = { "workbench", "rack", "machine", "workbench", "crateStack", "machine" },
			storage = { "rack", "crateStack", "rack", "crateStack", "rack" },
			police = { "desk", "locker", "locker", "desk", "cabinet", "table" },
			school = { "desk", "desk", "desk", "desk", "table", "shelf" },
			station = { "bench", "bench", "counter", "bench", "locker" },
			cabin = { "bed", "stove", "table", "shelf" },
		},
		byBuilding = {
			-- Greywood
			Hospital = "clinic",
			Mall = "store",
			PoliceStation = "police",
			MetroStation = "station",
			ParkingGarage = "storage",
			School = "school",
			Apartments1 = "residential",
			Apartments2 = "residential",
			Apartments3 = "residential",
			HarborWarehouse = "storage",
			RadioStation = "office",
			Office = "office",
			-- Ironworks
			SteelMill = "industrial",
			Foundry = "industrial",
			FuelDepot = "industrial",
			RailYard = "station",
			Warehouse1 = "storage",
			Warehouse2 = "storage",
			WorkersHousing = "residential",
			-- Blackpine
			RangerStation = "office",
			LoggingCamp = "industrial",
			Cabin1 = "cabin",
			Cabin2 = "cabin",
			Bunker = "storage",
			-- Raven (Hangar1 hosts the Screamer fight: door but no furniture)
			Hangar2 = "storage",
			Hangar3 = "storage",
			Tower = "office",
			Barracks = "residential",
			-- Lakeside Dam / Deadwater (BoatHouse hosts the Leviathan: no furniture)
			DamControl = "office",
			PumpHouse1 = "industrial",
			PumpHouse2 = "industrial",
			LakesideInn = "residential",
			-- Frostbite
			ResearchStation = "clinic",
			RadarStation = "office",
			SkiLodge = "residential",
			WeatherStation = "office",
			-- Phase E6b landmark huts
			Substation = "office",
			RadarHut = "office",
			Scrapyard = "office",
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		for _, c in d.caches do
			if not d.cacheTiers[c.tier] then
				table.insert(errs, "cache tier " .. tostring(c.tier) .. " unknown")
			end
		end
		for name, kind in d.byBuilding do
			if not d.interiors[kind] then
				table.insert(errs, name .. ": interior kind " .. tostring(kind) .. " unknown")
			end
		end
		local seen = {}
		for _, s in d.safehouses do
			if seen[s.id] then
				table.insert(errs, "duplicate safe house " .. s.id)
			end
			seen[s.id] = true
			if s.w < 16 or s.d < 14 then
				table.insert(errs, s.id .. ": too small for bed + stash + cache")
			end
		end
		if d.door.hp <= 0 or d.door.bashPerZombie <= 0 then
			table.insert(errs, "door hp and bash must be positive")
		end
		return errs
	end,
}
