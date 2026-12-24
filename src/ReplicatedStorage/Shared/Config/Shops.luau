--!strict
-- Shop definitions. Offers are generated from other configs (Weapons/Attachments/Items/Ammo) so prices live in ONE place.
local rarityTier = { Common = 1, Uncommon = 1, Rare = 2, Epic = 3, Legendary = 4 }
return {
	schema = {
		shops = "table",
		rarityTier = "table",
		recipes = "table",
		meals = "table",
		materials = "table",
		maxDistance = "number",
		salvageRatio = "number",
		healCooldown = "number",
	},
	data = {
		maxDistance = 30, -- player must be this close to the shop's interact marker
		salvageRatio = 0.3, -- scrap returned per credit of weapon price
		healCooldown = 60,
		rarityTier = rarityTier,
		shops = {
			Armory = {
				facility = "armory",
				upgrade = "armory",
				kinds = { "weapon", "attachment", "ammo", "throwable" },
			},
			Medical = { facility = "medical", upgrade = "medical", kinds = { "consumable", "heal" } },
			Garage = { facility = "garage", upgrade = "garage", kinds = { "vehicle" } },
			Workshop = { facility = "workshop", upgrade = "workshop", kinds = { "craft", "salvage" } },
			MessHall = { facility = "mess", upgrade = "mess", kinds = { "meal" } },
			-- Market Row (Phase E3): no facility upgrade, always tier 1
			Trader = { facility = "market", kinds = { "consumable", "material" }, sells = true },
			Outfitter = { facility = "market", kinds = { "cosmetic" } },
		},
		consumables = {
			"MEDKIT",
			"ARMOR_PLATE",
			"ADRENALINE",
			"REPAIR_KIT",
			"SELF_REVIVE",
			"BANDAGE",
			"CANNED_FOOD",
			"WATER",
			"BATTERY",
			"HAND_WARMER",
		},
		materials = { "CLOTH", "CHEMICALS", "PARTS" },
		throwables = { "FRAG", "FLASH", "SMOKE", "DECOY", "FLARE", "SENTRY", "BARRICADE", "RADIO_BEACON" },
		recipes = {
			craft_ammo_medium = {
				nameKey = "craft.ammo_medium",
				tier = 1,
				scrap = 8,
				credits = 0,
				gives = { kind = "ammo", id = "medium", amount = 30 },
			},
			craft_ammo_light = {
				nameKey = "craft.ammo_light",
				tier = 1,
				scrap = 6,
				credits = 0,
				gives = { kind = "ammo", id = "light", amount = 45 },
			},
			craft_medkit = {
				nameKey = "craft.medkit",
				tier = 1,
				scrap = 12,
				credits = 0,
				gives = { kind = "item", id = "MEDKIT", amount = 1 },
			},
			craft_plate = {
				nameKey = "craft.plate",
				tier = 1,
				scrap = 10,
				credits = 0,
				gives = { kind = "item", id = "ARMOR_PLATE", amount = 1 },
			},
			craft_repair = {
				nameKey = "craft.repair",
				tier = 2,
				scrap = 25,
				credits = 0,
				gives = { kind = "item", id = "REPAIR_KIT", amount = 1 },
			},
			craft_flash = {
				nameKey = "craft.flash",
				tier = 2,
				scrap = 18,
				credits = 0,
				gives = { kind = "item", id = "FLASH", amount = 1 },
			},
			craft_grip = {
				nameKey = "craft.grip",
				tier = 2,
				scrap = 60,
				credits = 100,
				gives = { kind = "unlock", id = "att_GRIP", amount = 1 },
			},
			-- material recipes (Phase E2): `materials` are inventory items consumed on craft
			craft_bandage = {
				nameKey = "craft.bandage",
				tier = 1,
				scrap = 1,
				credits = 0,
				materials = { CLOTH = 2 },
				gives = { kind = "item", id = "BANDAGE", amount = 2 },
			},
			craft_battery = {
				nameKey = "craft.battery",
				tier = 1,
				scrap = 3,
				credits = 0,
				materials = { PARTS = 1, CHEMICALS = 1 },
				gives = { kind = "item", id = "BATTERY", amount = 1 },
			},
			craft_fieldmedkit = {
				nameKey = "craft.fieldmedkit",
				tier = 2,
				scrap = 4,
				credits = 0,
				materials = { CLOTH = 1, CHEMICALS = 2 },
				gives = { kind = "item", id = "MEDKIT", amount = 1 },
			},
			craft_fieldrepair = {
				nameKey = "craft.fieldrepair",
				tier = 2,
				scrap = 8,
				credits = 0,
				materials = { PARTS = 3 },
				gives = { kind = "item", id = "REPAIR_KIT", amount = 1 },
			},
			craft_compensator = {
				nameKey = "craft.compensator",
				tier = 3,
				scrap = 110,
				credits = 200,
				gives = { kind = "unlock", id = "att_COMPENSATOR", amount = 1 },
			},
		},
		meals = {
			hearty = {
				nameKey = "meal.hearty",
				descKey = "meal.hearty.d",
				tier = 1,
				price = 120,
				seconds = 900,
				buff = "MaxHealth",
				value = 125,
			},
			quick = {
				nameKey = "meal.quick",
				descKey = "meal.quick.d",
				tier = 1,
				price = 150,
				seconds = 900,
				buff = "SpeedMult",
				value = 1.06,
			},
			focus = {
				nameKey = "meal.focus",
				descKey = "meal.focus.d",
				tier = 2,
				price = 240,
				seconds = 900,
				buff = "RecoilMult",
				value = 0.88,
			},
			scholar = {
				nameKey = "meal.scholar",
				descKey = "meal.scholar.d",
				tier = 3,
				price = 360,
				seconds = 900,
				buff = "XpMult",
				value = 1.15,
			},
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		local items = require(script.Parent.Items).data
		for _, id in d.consumables do
			if not items[id] then
				table.insert(errs, "unknown consumable " .. id)
			end
		end
		for _, id in d.materials do
			if not items[id] or items[id].kind ~= "material" then
				table.insert(errs, "bad material " .. id)
			end
		end
		for _, id in d.throwables do
			if not items[id] then
				table.insert(errs, "unknown throwable " .. id)
			end
		end
		for rid, r in d.recipes do
			for mat, n in r.materials or {} do
				if not items[mat] or items[mat].kind ~= "material" or n <= 0 then
					table.insert(errs, rid .. ": bad material " .. tostring(mat))
				end
			end
		end
		return errs
	end,
}
