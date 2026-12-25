--!strict
-- Phase H3: five separate stories per player. Slot 1 is the save every player had before (key u_<id>), so nobody loses
-- anything; the others are u_<id>_s2 ... Rules: Logic/SaveSlots, DataService.switch, SaveService.
--   difficulties: damage = share of every hit that reaches the player, on top of Balance.ease; loot = supplies found in
--   chapters; pace = speed of the infected inside chapters; aim = seconds added to every warning of a boss
return {
	schema = {
		slots = "number",
		order = "table",
		default = "string",
		difficulties = {
			_each = { damage = "number", loot = "number", pace = "number", warn = "number" },
		},
		gap = "number",
		cache = "number",
	},
	data = {
		slots = 5,
		order = { "Assisted", "Normal", "Hardcore" },
		default = "Normal",
		difficulties = {
			Assisted = { damage = 0.55, loot = 1.5, pace = 0.9, warn = 0.5 },
			Normal = { damage = 1, loot = 1, pace = 1, warn = 0 },
			Hardcore = { damage = 1.7, loot = 0.6, pace = 1.15, warn = -0.2 },
		},
		gap = 3, -- seconds between two changes of the slot
		cache = 20, -- seconds the list of the other slots is remembered
	},
}
