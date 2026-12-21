--!strict
-- Phase E3 marketplace: traders (who staffs each shop, what they say), sell-back, purchase confirmation, the Fort
-- warehouse and the Outfitter's cosmetic gear. Prices of goods still come from Items/Weapons/etc. (one place).
return {
	schema = {
		sellRatio = "number",
		confirmAbove = "number",
		storage = "table",
		traders = "table",
		cosmetics = "table",
		stalls = "table",
	},
	data = {
		sellRatio = 0.4, -- credits back per credit of an item's shop price
		confirmAbove = 400, -- purchases at or above this price (and every sale) ask for confirmation
		storage = {
			slots = 16, -- distinct item types in the warehouse
			stackMult = 4, -- warehouse holds stack * stackMult of each item
		},
		-- every shop has a trader: portrait NPC + dialogue lines (loc keys). `uniform` is a Palette colour name.
		-- lines: greet (random on open), buy (after a purchase), poor (can't afford), sell (after a sale)
		traders = {
			Armory = {
				nameKey = "trader.armory.name",
				titleKey = "trader.armory.title",
				uniform = "DarkOlive",
				lines = {
					greet = { "trader.armory.g1", "trader.armory.g2", "trader.armory.g3" },
					buy = { "trader.armory.b1", "trader.armory.b2" },
					poor = { "trader.poor1" },
				},
			},
			Medical = {
				nameKey = "trader.medical.name",
				titleKey = "trader.medical.title",
				uniform = "White",
				lines = {
					greet = { "trader.medical.g1", "trader.medical.g2" },
					buy = { "trader.medical.b1" },
					poor = { "trader.poor1" },
				},
			},
			Garage = {
				nameKey = "trader.garage.name",
				titleKey = "trader.garage.title",
				uniform = "Khaki",
				lines = {
					greet = { "trader.garage.g1", "trader.garage.g2" },
					buy = { "trader.garage.b1" },
					poor = { "trader.poor1" },
				},
			},
			Workshop = {
				nameKey = "trader.workshop.name",
				titleKey = "trader.workshop.title",
				uniform = "Rust",
				lines = {
					greet = { "trader.workshop.g1", "trader.workshop.g2" },
					buy = { "trader.workshop.b1" },
					poor = { "trader.poor2" },
				},
			},
			MessHall = {
				nameKey = "trader.mess.name",
				titleKey = "trader.mess.title",
				uniform = "White",
				lines = {
					greet = { "trader.mess.g1", "trader.mess.g2" },
					buy = { "trader.mess.b1" },
					poor = { "trader.poor1" },
				},
			},
			Trader = {
				nameKey = "trader.general.name",
				titleKey = "trader.general.title",
				uniform = "Khaki",
				lines = {
					greet = { "trader.general.g1", "trader.general.g2", "trader.general.g3" },
					buy = { "trader.general.b1", "trader.general.b2" },
					poor = { "trader.poor2" },
					sell = { "trader.general.s1", "trader.general.s2" },
				},
			},
			Outfitter = {
				nameKey = "trader.outfit.name",
				titleKey = "trader.outfit.title",
				uniform = "Steel",
				lines = {
					greet = { "trader.outfit.g1", "trader.outfit.g2" },
					buy = { "trader.outfit.b1" },
					poor = { "trader.poor1" },
				},
			},
			Warehouse = {
				nameKey = "trader.store.name",
				titleKey = "trader.store.title",
				uniform = "DarkOlive",
				lines = { greet = { "trader.store.g1", "trader.store.g2" } },
			},
		},
		-- cosmetic operator gear (fictional, procedural): worn over the avatar, visible to the squad.
		-- slot: helmet | vest. color = RGB. level gates; currency credits or tokens.
		cosmetics = {
			HELM_OLIVE = {
				slot = "helmet",
				nameKey = "cos.helm_olive",
				color = { 75, 83, 32 },
				price = 150,
				currency = "credits",
				level = 1,
			},
			HELM_DESERT = {
				slot = "helmet",
				nameKey = "cos.helm_desert",
				color = { 176, 150, 104 },
				price = 250,
				currency = "credits",
				level = 3,
			},
			HELM_ARCTIC = {
				slot = "helmet",
				nameKey = "cos.helm_arctic",
				color = { 226, 232, 238 },
				price = 400,
				currency = "credits",
				level = 6,
			},
			HELM_NIGHT = {
				slot = "helmet",
				nameKey = "cos.helm_night",
				color = { 28, 30, 34 },
				price = 600,
				currency = "credits",
				level = 10,
			},
			HELM_ECHO = {
				slot = "helmet",
				nameKey = "cos.helm_echo",
				color = { 235, 160, 30 },
				price = 5,
				currency = "tokens",
				level = 12,
			},
			VEST_OLIVE = {
				slot = "vest",
				nameKey = "cos.vest_olive",
				color = { 60, 68, 36 },
				price = 200,
				currency = "credits",
				level = 1,
			},
			VEST_COYOTE = {
				slot = "vest",
				nameKey = "cos.vest_coyote",
				color = { 140, 112, 74 },
				price = 300,
				currency = "credits",
				level = 4,
			},
			VEST_URBAN = {
				slot = "vest",
				nameKey = "cos.vest_urban",
				color = { 92, 98, 104 },
				price = 450,
				currency = "credits",
				level = 8,
			},
			VEST_MEDIC = {
				slot = "vest",
				nameKey = "cos.vest_medic",
				color = { 210, 210, 205 },
				price = 450,
				currency = "credits",
				level = 8,
			},
			-- Phase E11 award gear (award = true: never sold; granted by an ending or by all 12 ECHO Beacons)
			HELM_CURE = {
				slot = "helmet",
				nameKey = "cos.helm_cure",
				color = { 225, 240, 238 },
				price = 0,
				currency = "credits",
				level = 1,
				award = true,
			},
			VEST_SEAL = {
				slot = "vest",
				nameKey = "cos.vest_seal",
				color = { 70, 84, 104 },
				price = 0,
				currency = "credits",
				level = 1,
				award = true,
			},
			HELM_BURN = {
				slot = "helmet",
				nameKey = "cos.helm_burn",
				color = { 48, 30, 24 },
				price = 0,
				currency = "credits",
				level = 1,
				award = true,
			},
			HELM_BEACON = {
				slot = "helmet",
				nameKey = "cos.helm_beacon",
				color = { 255, 140, 20 },
				price = 0,
				currency = "credits",
				level = 1,
				award = true,
			},
			VEST_BEACON = {
				slot = "vest",
				nameKey = "cos.vest_beacon",
				color = { 30, 34, 38 },
				price = 0,
				currency = "credits",
				level = 1,
				award = true,
			},
			VEST_ECHO = {
				slot = "vest",
				nameKey = "cos.vest_echo",
				color = { 38, 44, 30 },
				price = 8,
				currency = "tokens",
				level = 15,
			},
		},
		-- Market Row in Fort Sentinel (zone A local coords, stalls face +Z toward the mess hall)
		stalls = {
			{ id = "Trader", x = -38, z = -66, color = "Red", signKey = "market.trader" },
			{ id = "Outfitter", x = 0, z = -66, color = "Olive", signKey = "market.outfitter" },
			{ id = "Warehouse", x = 38, z = -66, color = "Amber", signKey = "market.warehouse" },
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		for id, c in d.cosmetics do
			if c.slot ~= "helmet" and c.slot ~= "vest" then
				table.insert(errs, id .. ": bad slot")
			end
			if c.currency ~= "credits" and c.currency ~= "tokens" then
				table.insert(errs, id .. ": bad currency")
			end
		end
		if d.sellRatio <= 0 or d.sellRatio >= 1 then
			table.insert(errs, "sellRatio must be in (0,1) so buy/sell can't print money")
		end
		return errs
	end,
}
