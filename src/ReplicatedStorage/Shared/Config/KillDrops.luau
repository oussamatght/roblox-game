--!strict
-- Phase E27: what infected leave behind when a player kills them (KillDropService). Small 3D pickups on the ground:
-- an ammo box, a bundle of cash, scrap, or a supply (bandage, food, water, battery, plate, medkit). Walk over to take.
-- The rare E16 power-ups (Config/Mayhem.drops) are separate and still drop on top of these.
--   chance / count : per zombie tier, the chance of a drop and how many pickups a kill gives
--   kinds          : weights of the four pickup kinds
--   ammo.mags      : ammo given = a share of the held gun's magazine (min..max), at least ammo.min rounds
--   cash           : credits, +perWorld per world above 1 (world of the place the zombie died)
--   crateAmmoFits  : crate loot ammo of a type you carry no gun for is changed to your gun's ammo (same number of packs)
--   fullNotice     : seconds between "ammo full" messages for one player
return {
	schema = {
		chance = "table",
		count = "table",
		lifetime = "number",
		blink = "number",
		pickupRadius = "number",
		maxActive = "number",
		scatter = "number",
		kinds = "table",
		ammo = "table",
		cash = "table",
		scrap = "table",
		items = "table",
		crateAmmoFits = "boolean",
		fullNotice = "number",
		look = "table",
		weaponDrop = {
			lifetime = "number",
			maxActive = "number",
			forward = "number",
			range = "number",
			hold = "number",
		},
	},
	data = {
		chance = { normal = 0.3, special = 0.65, miniboss = 1, boss = 1 },
		count = { normal = 1, special = 1, miniboss = 2, boss = 4 },
		-- Phase E30: weapons a player drops (X): how long they stay, how many at once on the server, how far in front
		-- they land, prompt range and hold time
		weaponDrop = { lifetime = 180, maxActive = 24, forward = 3, range = 8, hold = 0.3 },
		lifetime = 45,
		blink = 8,
		pickupRadius = 5,
		maxActive = 36,
		scatter = 2.5,
		kinds = { ammo = 50, cash = 28, scrap = 8, item = 14 },
		ammo = { mags = { 0.5, 1.25 }, min = 2 },
		cash = { min = 6, max = 18, perWorld = 0.12 },
		scrap = { min = 1, max = 4 },
		items = {
			{ id = "BANDAGE", weight = 35 },
			{ id = "CANNED_FOOD", weight = 18 },
			{ id = "WATER", weight = 18 },
			{ id = "BATTERY", weight = 12 },
			{ id = "ARMOR_PLATE", weight = 10 },
			{ id = "MEDKIT", weight = 7 },
		},
		crateAmmoFits = true,
		fullNotice = 8,
		look = {
			ammo = { 255, 196, 70 },
			cash = { 110, 230, 120 },
			scrap = { 170, 180, 190 },
			item = { 240, 90, 90 },
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		local total = 0
		for _, w in d.kinds do
			total += w
		end
		if total <= 0 then
			table.insert(errs, "kinds need a positive weight")
		end
		if d.ammo.mags[1] > d.ammo.mags[2] then
			table.insert(errs, "ammo.mags min > max")
		end
		return errs
	end,
}
