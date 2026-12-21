--!strict
-- Forward outposts: unlocked by a mission, then usable for fast travel (from Fort Sentinel's Radio Room or another
-- outpost) and timed resupply. Fort = always available.
return {
	schema = {
		_each = { locKey = "string", unlockedBy = "string?", poi = "string", resupplySeconds = "number" },
	},
	data = {
		Fort = { locKey = "zone.A", poi = "command", resupplySeconds = 0 },
		OutpostC = {
			locKey = "poi.outpostC",
			unlockedBy = "iron_foothold",
			poi = "OutpostC",
			resupplySeconds = 300,
		},
		OutpostD = {
			locKey = "poi.outpostD",
			unlockedBy = "blackpine_outpost",
			poi = "OutpostD",
			resupplySeconds = 300,
		},
		OutpostF = {
			locKey = "poi.outpostF",
			unlockedBy = "aegis_gate",
			poi = "OutpostF",
			resupplySeconds = 300,
		},
		OutpostH = {
			locKey = "poi.outpostH",
			unlockedBy = "frost_outpost",
			poi = "OutpostH",
			resupplySeconds = 300,
		},
		OutpostG = {
			locKey = "poi.outpostG",
			unlockedBy = "aegis_prototype",
			poi = "OutpostG",
			resupplySeconds = 300,
		},
		OutpostI = {
			locKey = "poi.outpostI",
			unlockedBy = "quarry_foothold",
			poi = "OutpostI",
			resupplySeconds = 300,
		},
		OutpostJ = {
			locKey = "poi.outpostJ",
			unlockedBy = "bunker_foothold",
			poi = "OutpostJ",
			resupplySeconds = 300,
		},
		OutpostK = {
			locKey = "poi.outpostK",
			unlockedBy = "waste_foothold",
			poi = "OutpostK",
			resupplySeconds = 300,
		},
		OutpostL = {
			locKey = "poi.outpostL",
			unlockedBy = "metro_foothold",
			poi = "OutpostL",
			resupplySeconds = 300,
		},
		-- Phase E26
		OutpostM = {
			locKey = "poi.outpostM",
			unlockedBy = "village_foothold",
			poi = "OutpostM",
			resupplySeconds = 300,
		},
		OutpostN = {
			locKey = "poi.outpostN",
			unlockedBy = "lab_foothold",
			poi = "OutpostN",
			resupplySeconds = 300,
		},
		OutpostO = {
			locKey = "poi.outpostO",
			unlockedBy = "sky_foothold",
			poi = "OutpostO",
			resupplySeconds = 300,
		},
		OutpostP = {
			locKey = "poi.outpostP",
			unlockedBy = "plant_foothold",
			poi = "OutpostP",
			resupplySeconds = 300,
		}, -- E28
		OutpostQ = {
			locKey = "poi.outpostQ",
			unlockedBy = "prison_foothold",
			poi = "OutpostQ",
			resupplySeconds = 300,
		},
		OutpostR = {
			locKey = "poi.outpostR",
			unlockedBy = "sunken_foothold",
			poi = "OutpostR",
			resupplySeconds = 300,
		},
		OutpostS = {
			locKey = "poi.outpostS",
			unlockedBy = "final_foothold",
			poi = "OutpostS",
			resupplySeconds = 240,
		}, -- E29
		Raven = { locKey = "zone.E", unlockedBy = "raven_power", poi = "Tower", resupplySeconds = 300 },
	},
}
