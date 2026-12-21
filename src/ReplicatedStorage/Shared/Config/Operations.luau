--!strict
-- Daily (3) and weekly (2) operations picked deterministically from these pools by day/week number, so every
-- server shows the same set. kind: kills | headshots | zoneKills | missions | rescues | revives | drive | boss | events.
return {
	schema = { daily = "table", weekly = "table", dailyCount = "number", weeklyCount = "number" },
	data = {
		dailyCount = 3,
		weeklyCount = 2,
		daily = {
			{ id = "d_kills", kind = "kills", n = 120, credits = 500, xp = 400 },
			{ id = "d_heads", kind = "headshots", n = 40, credits = 550, xp = 450 },
			{ id = "d_cityKills", kind = "zoneKills", zone = "B", n = 80, credits = 450, xp = 380 },
			{ id = "d_ironKills", kind = "zoneKills", zone = "C", n = 60, credits = 600, xp = 500 },
			{ id = "d_missions", kind = "missions", n = 2, credits = 600, xp = 500 },
			{ id = "d_revives", kind = "revives", n = 3, credits = 450, xp = 400 },
			{ id = "d_drive", kind = "drive", n = 3000, credits = 400, xp = 350 },
			{ id = "d_events", kind = "events", n = 2, credits = 500, xp = 420 },
		},
		weekly = {
			{ id = "w_kills", kind = "kills", n = 1500, credits = 3500, xp = 3000, tokens = 2 },
			{ id = "w_boss", kind = "boss", n = 2, credits = 4000, xp = 3500, tokens = 3 },
			{ id = "w_missions", kind = "missions", n = 12, credits = 4000, xp = 3200, tokens = 2 },
			{ id = "w_rescues", kind = "rescues", n = 6, credits = 3000, xp = 2600, tokens = 2 },
			{
				id = "w_forest",
				kind = "zoneKills",
				zone = "D",
				n = 400,
				credits = 3200,
				xp = 2800,
				tokens = 2,
			},
		},
	},
}
