--!strict
return {
	schema = {
		_each = {
			nameKey = "string",
			pack = "number",
			price = "number",
			weight = "number",
			maxReserve = "number",
		},
	},
	data = {
		light = { nameKey = "ammo.light", pack = 30, price = 12, weight = 0.02, maxReserve = 300 },
		medium = { nameKey = "ammo.medium", pack = 30, price = 20, weight = 0.03, maxReserve = 240 },
		heavy = { nameKey = "ammo.heavy", pack = 20, price = 40, weight = 0.05, maxReserve = 120 },
		shell = { nameKey = "ammo.shell", pack = 12, price = 28, weight = 0.04, maxReserve = 72 },
		rocket = { nameKey = "ammo.rocket", pack = 2, price = 160, weight = 0.4, maxReserve = 8 },
		fuel = { nameKey = "ammo.fuel", pack = 40, price = 60, weight = 0.05, maxReserve = 200 },
		cell = { nameKey = "ammo.cell", pack = 30, price = 55, weight = 0.05, maxReserve = 150 },
		flare = { nameKey = "ammo.flare", pack = 2, price = 90, weight = 0.1, maxReserve = 6 },
	},
}
