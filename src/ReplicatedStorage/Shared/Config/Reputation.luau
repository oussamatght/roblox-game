--!strict
-- Faction reputation (earned from missions/events). rank = number of thresholds reached.
-- gates: shop offers that need a faction rank (exclusive items).
return {
	schema = { thresholds = "table", factions = "table", gates = "table" },
	data = {
		thresholds = { 100, 300, 700, 1500 },
		factions = { "Command", "Armory", "Garage", "Medical", "Pilots" },
		gates = {
			TITAN = { faction = "Garage", rank = 2 },
			MARGARET = { faction = "Garage", rank = 1 },
			GUARDIAN = { faction = "Pilots", rank = 3 },
			HORNET_H = { faction = "Pilots", rank = 2 },
			SELF_REVIVE = { faction = "Medical", rank = 2 },
			ADRENALINE = { faction = "Medical", rank = 1 },
			THERMAL = { faction = "Armory", rank = 3 },
			SCOPE4 = { faction = "Armory", rank = 1 },
		},
	},
}
