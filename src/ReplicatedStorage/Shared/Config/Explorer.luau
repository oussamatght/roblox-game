--!strict
-- Phase E70: the Explorer's Book: eight stamps for the second land of every world (Config/Frontiers). It shows what there
-- is to do there and rewards doing all of it. Service: ExplorerService. Screen: Explorer. Texts: explorer.*, stamp.*
return {
	schema = {
		stamps = "table",
		stamp = "table",
		page = "table",
		every = "table",
	},
	data = {
		stamps = { "visit", "beacon", "treasure", "fish", "balloon", "target", "zip", "race" },
		stamp = { credits = 100, xp = 120 }, -- for each new stamp
		page = { credits = 1500, perWorld = 80, xp = 1500, tokens = 2 }, -- all eight of a world
		every = { credits = 50000, tokens = 20 }, -- all pages
	},
}
