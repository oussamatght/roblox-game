--!strict
-- Loot tables per zone. entry = { kind, id, weight, min, max }. kinds: credits | scrap | ammo | item | unlock.
-- Zone tables are layered on top of "base". Rarity is by weight.
return {
	schema = {
		_each = {
			_each = { kind = "string", id = "string?", weight = "number", min = "number", max = "number" },
		},
	},
	data = {
		base = {
			{ kind = "credits", weight = 30, min = 20, max = 70 },
			{ kind = "scrap", weight = 22, min = 3, max = 10 },
			{ kind = "ammo", id = "light", weight = 16, min = 15, max = 45 },
			{ kind = "ammo", id = "medium", weight = 14, min = 10, max = 30 },
			{ kind = "item", id = "MEDKIT", weight = 8, min = 1, max = 1 },
			{ kind = "item", id = "ARMOR_PLATE", weight = 6, min = 1, max = 2 },
			{ kind = "item", id = "BANDAGE", weight = 10, min = 1, max = 2 },
			{ kind = "item", id = "CANNED_FOOD", weight = 7, min = 1, max = 1 },
			{ kind = "item", id = "WATER", weight = 7, min = 1, max = 1 },
			{ kind = "item", id = "BATTERY", weight = 5, min = 1, max = 1 },
			{ kind = "item", id = "CLOTH", weight = 9, min = 1, max = 3 },
			{ kind = "item", id = "CHEMICALS", weight = 6, min = 1, max = 2 },
			{ kind = "item", id = "PARTS", weight = 6, min = 1, max = 2 },
		},
		A = { { kind = "scrap", weight = 20, min = 2, max = 6 } },
		B = {
			{ kind = "ammo", id = "shell", weight = 8, min = 6, max = 14 },
			{ kind = "ammo", id = "heavy", weight = 6, min = 8, max = 18 },
			{ kind = "item", id = "FRAG", weight = 4, min = 1, max = 1 },
			{ kind = "item", id = "SMOKE", weight = 3, min = 1, max = 1 },
			{ kind = "item", id = "FLARE", weight = 5, min = 1, max = 3 },
			{ kind = "unlock", id = "att_RED_DOT", weight = 1.5, min = 1, max = 1 },
		},
		C = {
			{ kind = "scrap", weight = 30, min = 8, max = 20 },
			{ kind = "item", id = "REPAIR_KIT", weight = 8, min = 1, max = 1 },
			{ kind = "ammo", id = "fuel", weight = 6, min = 20, max = 40 },
		},
		D = {
			{ kind = "item", id = "FLASH", weight = 5, min = 1, max = 1 },
			{ kind = "ammo", id = "heavy", weight = 10, min = 10, max = 20 },
			{ kind = "unlock", id = "att_SCOPE4", weight = 1, min = 1, max = 1 },
		},
		E = {
			{ kind = "item", id = "REPAIR_KIT", weight = 10, min = 1, max = 1 },
			{ kind = "ammo", id = "rocket", weight = 1, min = 1, max = 2 },
		},
		F = {
			{ kind = "ammo", id = "cell", weight = 10, min = 10, max = 20 },
			{ kind = "item", id = "SELF_REVIVE", weight = 0.8, min = 1, max = 1 },
			{ kind = "unlock", id = "att_THERMAL", weight = 0.6, min = 1, max = 1 },
		},
		-- event supply drops: rich ammo/medical bias
		supplyDrop = {
			{ kind = "ammo", id = "medium", weight = 30, min = 30, max = 60 },
			{ kind = "ammo", id = "heavy", weight = 12, min = 10, max = 20 },
			{ kind = "item", id = "MEDKIT", weight = 20, min = 1, max = 2 },
			{ kind = "item", id = "ARMOR_PLATE", weight = 16, min = 1, max = 2 },
			{ kind = "item", id = "FRAG", weight = 10, min = 1, max = 2 },
		},
		G = { { kind = "credits", weight = 30, min = 80, max = 200 } },
		-- Phase E21: Military Bunker (military gear), Nuclear Wasteland (medicine, scrap), Metro (batteries, parts)
		J = {
			{ kind = "ammo", id = "medium", weight = 26, min = 30, max = 60 },
			{ kind = "ammo", id = "heavy", weight = 14, min = 10, max = 20 },
			{ kind = "item", id = "ARMOR_PLATE", weight = 18, min = 1, max = 2 },
			{ kind = "item", id = "FRAG", weight = 12, min = 1, max = 2 },
			{ kind = "credits", weight = 20, min = 120, max = 280 },
		},
		K = {
			{ kind = "item", id = "MEDKIT", weight = 22, min = 1, max = 2 },
			{ kind = "item", id = "BANDAGE", weight = 16, min = 1, max = 3 },
			{ kind = "scrap", weight = 26, min = 8, max = 22 },
			{ kind = "ammo", id = "shell", weight = 12, min = 6, max = 12 },
			{ kind = "credits", weight = 20, min = 120, max = 300 },
		},
		-- Phase E26
		-- Phase E29: the final world (rich: everything you need for the last fights)
		S = {
			{ kind = "ammo", id = "heavy", weight = 16, min = 12, max = 28 },
			{ kind = "ammo", id = "rocket", weight = 6, min = 1, max = 2 },
			{ kind = "item", id = "MEDKIT", weight = 16, min = 1, max = 2 },
			{ kind = "item", id = "ARMOR_PLATE", weight = 16, min = 1, max = 2 },
			{ kind = "credits", weight = 28, min = 220, max = 520 },
		},
		-- Phase E28
		P = {
			{ kind = "ammo", id = "cell", weight = 14, min = 10, max = 30 },
			{ kind = "item", id = "BATTERY", weight = 18, min = 1, max = 2 },
			{ kind = "item", id = "PARTS", weight = 16, min = 1, max = 3 },
			{ kind = "scrap", weight = 24, min = 10, max = 24 },
			{ kind = "credits", weight = 26, min = 160, max = 380 },
		},
		Q = {
			{ kind = "ammo", id = "medium", weight = 18, min = 20, max = 45 },
			{ kind = "ammo", id = "shell", weight = 14, min = 8, max = 16 },
			{ kind = "item", id = "ARMOR_PLATE", weight = 14, min = 1, max = 2 },
			{ kind = "item", id = "FLASH", weight = 8, min = 1, max = 1 },
			{ kind = "credits", weight = 26, min = 170, max = 400 },
		},
		R = {
			{ kind = "item", id = "WATER", weight = 16, min = 1, max = 2 },
			{ kind = "item", id = "MEDKIT", weight = 14, min = 1, max = 1 },
			{ kind = "ammo", id = "heavy", weight = 14, min = 10, max = 24 },
			{ kind = "scrap", weight = 20, min = 10, max = 26 },
			{ kind = "credits", weight = 28, min = 180, max = 420 },
		},
		M = {
			{ kind = "item", id = "BANDAGE", weight = 20, min = 1, max = 3 },
			{ kind = "item", id = "MEDKIT", weight = 14, min = 1, max = 1 },
			{ kind = "ammo", id = "shell", weight = 18, min = 6, max = 12 },
			{ kind = "scrap", weight = 22, min = 8, max = 20 },
			{ kind = "credits", weight = 26, min = 140, max = 340 },
		},
		N = {
			{ kind = "item", id = "MEDKIT", weight = 26, min = 1, max = 2 },
			{ kind = "item", id = "BATTERY", weight = 14, min = 1, max = 2 },
			{ kind = "ammo", id = "cell", weight = 14, min = 10, max = 30 },
			{ kind = "scrap", weight = 18, min = 8, max = 22 },
			{ kind = "credits", weight = 28, min = 150, max = 360 },
		},
		O = {
			{ kind = "item", id = "PARTS", weight = 18, min = 1, max = 3 },
			{ kind = "ammo", id = "heavy", weight = 18, min = 10, max = 30 },
			{ kind = "ammo", id = "medium", weight = 18, min = 30, max = 60 },
			{ kind = "scrap", weight = 16, min = 8, max = 22 },
			{ kind = "credits", weight = 30, min = 160, max = 380 },
		},
		L = {
			{ kind = "item", id = "BATTERY", weight = 18, min = 1, max = 2 },
			{ kind = "item", id = "PARTS", weight = 16, min = 1, max = 3 },
			{ kind = "ammo", id = "light", weight = 20, min = 30, max = 60 },
			{ kind = "scrap", weight = 20, min = 6, max = 18 },
			{ kind = "credits", weight = 20, min = 130, max = 320 },
		},
		-- Phase E15 Ashfall Quarry: blasting gear, scrap and heavy ammo
		I = {
			{ kind = "scrap", weight = 30, min = 8, max = 20 },
			{ kind = "ammo", id = "heavy", weight = 14, min = 8, max = 16 },
			{ kind = "ammo", id = "shell", weight = 12, min = 6, max = 12 },
			{ kind = "item", id = "PARTS", weight = 12, min = 1, max = 3 },
			{ kind = "credits", weight = 20, min = 100, max = 260 },
		},
		-- Phase E7 Frostbite: hand warmers and batteries are what keeps you alive up here
		H = {
			{ kind = "item", id = "HAND_WARMER", weight = 22, min = 1, max = 2 },
			{ kind = "item", id = "BATTERY", weight = 10, min = 1, max = 1 },
			{ kind = "ammo", id = "heavy", weight = 8, min = 8, max = 16 },
		},
		-- Phase E6b Ironworks scrapyard: scrap and vehicle parts
		scrapyard = {
			{ kind = "scrap", weight = 40, min = 10, max = 25 },
			{ kind = "item", id = "PARTS", weight = 25, min = 2, max = 4 },
			{ kind = "item", id = "REPAIR_KIT", weight = 10, min = 1, max = 1 },
			{ kind = "ammo", id = "fuel", weight = 8, min = 15, max = 30 },
		},
		-- Phase E6a supply caches (layered on base like the zone tables): survival goods / military kit
		cacheCivil = {
			{ kind = "item", id = "CANNED_FOOD", weight = 22, min = 1, max = 2 },
			{ kind = "item", id = "WATER", weight = 22, min = 1, max = 2 },
			{ kind = "item", id = "BANDAGE", weight = 18, min = 1, max = 3 },
			{ kind = "item", id = "BATTERY", weight = 12, min = 1, max = 2 },
			{ kind = "item", id = "CLOTH", weight = 12, min = 2, max = 4 },
			{ kind = "item", id = "MEDKIT", weight = 8, min = 1, max = 1 },
			{ kind = "item", id = "HAND_WARMER", weight = 8, min = 1, max = 2 },
		},
		cacheMilitary = {
			{ kind = "ammo", id = "medium", weight = 26, min = 30, max = 60 },
			{ kind = "ammo", id = "heavy", weight = 14, min = 10, max = 24 },
			{ kind = "ammo", id = "shell", weight = 12, min = 8, max = 16 },
			{ kind = "item", id = "ARMOR_PLATE", weight = 18, min = 1, max = 2 },
			{ kind = "item", id = "FRAG", weight = 12, min = 1, max = 2 },
			{ kind = "item", id = "MEDKIT", weight = 12, min = 1, max = 2 },
			{ kind = "item", id = "SMOKE", weight = 6, min = 1, max = 1 },
			{ kind = "item", id = "FLARE", weight = 8, min = 2, max = 4 },
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		if not d.base then
			table.insert(errs, "missing base table")
		end
		return errs
	end,
}
