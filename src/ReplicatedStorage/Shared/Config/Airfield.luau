--!strict
-- Raven Airfield (Zone E) layout, relative to the zone centre. pos = {x, z}. Used by WorldChunks/ZoneE and Logic/Pois.
return {
	schema = { runway = "table", buildings = "table", pads = "table", fuel = "table", wrecks = "table" },
	data = {
		runway = { length = 520, width = 34, z = 140 }, -- east-west strip on the southern half
		buildings = {
			{
				name = "Hangar1",
				locKey = "poi.hangar1",
				pos = { -200, -120 },
				w = 70,
				d = 56,
				floors = 1,
				color = "Steel",
				loot = 4,
				zombies = 5,
				interact = "ScreamerHangar",
			},
			{
				name = "Hangar2",
				locKey = "poi.hangar2",
				pos = { -100, -120 },
				w = 70,
				d = 56,
				floors = 1,
				color = "Steel",
				loot = 4,
				zombies = 6,
				interact = "TanakaWreck",
			},
			{
				name = "Hangar3",
				locKey = "poi.hangar3",
				pos = { 0, -120 },
				w = 70,
				d = 56,
				floors = 1,
				color = "Steel",
				loot = 3,
				zombies = 5,
			},
			{
				name = "Tower",
				locKey = "poi.tower",
				pos = { 140, -60 },
				w = 22,
				d = 22,
				floors = 4,
				color = "Concrete",
				loot = 3,
				zombies = 4,
				interact = "AirfieldPower",
			},
			{
				name = "Barracks",
				locKey = "poi.airbarracks",
				pos = { 220, -150 },
				w = 44,
				d = 26,
				floors = 1,
				color = "Khaki",
				loot = 3,
				zombies = 4,
			},
		},
		pads = { { 80, 40 }, { 130, 40 }, { 180, 40 } }, -- helipads (spawn bays for helicopters)
		fuel = { { -260, 20 }, { -240, 20 }, { -220, 20 } },
		-- {x, z, yawDeg}. E14b: moved off the runway (they sat on it at z 120-150 and every free plane crashed into the
		-- one at x 120 during its take-off roll); now on the grass either side of the strip
		wrecks = { { -60, 92, 20 }, { 120, 195, -35 }, { 230, 190, 75 } },
	},
}
