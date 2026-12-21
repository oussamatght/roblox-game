--!strict
-- Phase E6b: the design POIs that were missing from Greywood (B), Ironworks (C) and Blackpine (D) — see
-- docs/WORLD_DESIGN.md. pos = {x, z} relative to the zone centre; size = {w, d} footprint (scatter keeps clear of it,
-- the World spec checks overlaps). Built by WorldChunks/Landmarks (one builder per `kind`); registered as POIs by
-- Logic/Pois so the map, missions and collectibles can use them. Gameplay hooks live in LandmarkService.
return {
	schema = {
		landmarks = "table",
		power = "table",
		camp = "table",
		port = "table",
		radar = "table",
	},
	data = {
		landmarks = {
			-- Greywood: cut-and-cover metro tunnel with a derailed train (dark, infected nest); survivor camp in the
			-- school yard; harbor quay on the river west of the city (outside the city pad, inside the gap to linkW)
			{
				id = "MetroTunnel",
				zone = "B",
				kind = "metroTunnel",
				pos = { 225, 225 },
				size = { 30, 112 },
				locKey = "poi.metrotunnel",
				loot = 4,
				zombies = 8,
			},
			{
				id = "SurvivorCamp",
				zone = "B",
				kind = "survivorCamp",
				pos = { -75, -30 },
				size = { 100, 24 },
				locKey = "poi.survivorcamp",
				loot = 2,
				zombies = 0,
			},
			{
				id = "Harbor",
				zone = "B",
				kind = "harbor",
				pos = { -385, 0 },
				size = { 80, 300 },
				locKey = "poi.harbor",
				loot = 5,
				zombies = 6,
				ground = 0,
			},
			-- Ironworks
			{
				id = "ContainerPort",
				zone = "C",
				kind = "containerPort",
				pos = { 240, -230 },
				size = { 120, 110 },
				locKey = "poi.containerport",
				loot = 6,
				zombies = 10,
			},
			{
				id = "Substation",
				zone = "C",
				kind = "substation",
				pos = { -60, -275 },
				size = { 60, 44 },
				locKey = "poi.substation",
				loot = 2,
				zombies = 5,
			},
			{
				id = "Scrapyard",
				zone = "C",
				kind = "scrapyard",
				pos = { -250, 250 },
				size = { 90, 70 },
				locKey = "poi.scrapyard",
				loot = 4,
				zombies = 6,
				lootTable = "scrapyard",
			},
			-- Blackpine: three lookout towers (sniper nests, rich loot up top) and the plane wreck
			{
				id = "LookoutSW",
				zone = "D",
				kind = "lookout",
				pos = { -280, -280 },
				size = { 12, 12 },
				locKey = "poi.lookout",
				loot = 1,
				zombies = 2,
			},
			{
				id = "LookoutSE",
				zone = "D",
				kind = "lookout",
				pos = { 285, -290 },
				size = { 12, 12 },
				locKey = "poi.lookout",
				loot = 1,
				zombies = 2,
			},
			{
				id = "LookoutNW",
				zone = "D",
				kind = "lookout",
				pos = { -290, 280 },
				size = { 12, 12 },
				locKey = "poi.lookout",
				loot = 1,
				zombies = 2,
			},
			{
				id = "PlaneWreck",
				zone = "D",
				kind = "planeWreck",
				pos = { 130, -250 },
				size = { 70, 44 },
				locKey = "poi.planewreck",
				loot = 4,
				zombies = 6,
			},
			-- Phase E7 Raven: radar station (scan reports infected around the airfield) and the cargo depot
			{
				id = "RavenRadar",
				zone = "E",
				kind = "radarStation",
				pos = { -290, -200 },
				size = { 40, 40 },
				locKey = "poi.ravenradar",
				loot = 2,
				zombies = 4,
			},
			{
				id = "CargoDepot",
				zone = "E",
				kind = "cargoDepot",
				pos = { 280, -20 },
				size = { 56, 44 },
				locKey = "poi.cargodepot",
				loot = 5,
				zombies = 6,
			},
			-- Phase E7 Deadwater (zone G): flooded spillway tunnel and the marsh below the dam, both with toxic water
			{
				id = "SpillwayTunnel",
				zone = "G",
				kind = "floodedTunnel",
				pos = { -230, -40 },
				size = { 26, 90 },
				locKey = "poi.spillway",
				loot = 3,
				zombies = 7,
			},
			{
				id = "DeadwaterMarsh",
				zone = "G",
				kind = "marsh",
				pos = { 60, 262 },
				size = { 160, 84 },
				locKey = "poi.marsh",
				loot = 4,
				zombies = 8,
			},
		},
		-- Ironworks substation: restoring it lights the district (GridLight parts) for the server session, makes noise
		-- that draws the infected, and pays each player once per session.
		power = { hold = 3, xp = 120, credits = 80, noiseRadius = 160 },
		-- survivor camp NPCs: talk = a random bark line; `gift` once per player per session
		camp = { barks = 5, gift = { item = "CANNED_FOOD", n = 1 }, giftWater = { item = "WATER", n = 1 } },
		-- container port maze: grid of container stacks, `open` = chance a cell is a lane; seeded so it never changes
		-- Raven radar station: one scan per `cooldown` for the whole server, counts infected within `range`
		radar = { hold = 1.5, cooldown = 90, range = 450 },
		port = { cols = 7, rows = 6, cellW = 15, cellD = 16, seed = 404, open = 0.35 },
	},
	validate = function(d: any): { string }
		local errs = {}
		local kinds = {
			metroTunnel = true,
			survivorCamp = true,
			harbor = true,
			containerPort = true,
			substation = true,
			scrapyard = true,
			lookout = true,
			planeWreck = true,
			radarStation = true,
			cargoDepot = true,
			floodedTunnel = true,
			marsh = true,
		}
		local seen = {}
		for _, l in d.landmarks do
			if not kinds[l.kind] then
				table.insert(errs, l.id .. ": unknown kind " .. tostring(l.kind))
			end
			if seen[l.id] then
				table.insert(errs, "duplicate landmark " .. l.id)
			end
			seen[l.id] = true
		end
		return errs
	end,
}
