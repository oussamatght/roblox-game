--!strict
-- Global leaderboards (OrderedDataStore, best effort) + in-server leaderstats.
return {
	schema = { boards = "table", refreshSeconds = "number", top = "number", leaderstats = "table" },
	data = {
		boards = {
			kills = { stat = "kills", locKey = "lb.kills" },
			missions = { stat = "missions", locKey = "lb.missions" },
			bossKills = { stat = "bossKills", locKey = "lb.bossKills" },
			dawnBest = { stat = "dawnBest", locKey = "lb.dawnBest" },
			level = { stat = "level", locKey = "lb.level" },
		},
		refreshSeconds = 300,
		top = 10,
		leaderstats = { "Level", "Kills" }, -- shown in the Roblox player list
	},
}
