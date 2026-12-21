--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Shops = require(Shared.Logic.Shops)
local Schema = require(Shared.Logic.ProfileSchema)
local Config = require(Shared.Config)

local function cfg(): any
	return {
		Shops = Config.get("Shops"),
		Weapons = Config.get("Weapons"),
		Attachments = Config.get("Attachments"),
		Items = Config.get("Items"),
		Ammo = Config.get("Ammo"),
		Vehicles = Config.get("Vehicles"),
		Market = Config.get("Market"),
	}
end

return function(t)
	t.test("every shop builds offers with localized names", function()
		local profile = Schema.default()
		for id in Config.get("Shops").shops do
			local offers = Shops.offers(id, cfg(), profile)
			t.ok(#offers > 0, "shop " .. id .. " has offers")
			for _, o in offers do
				t.ok(type(o.nameKey) == "string" and o.price >= 0, id .. "/" .. o.id)
			end
		end
	end)
	t.test("starter weapons are owned and cannot be rebought", function()
		local profile = Schema.default()
		for _, o in Shops.offers("Armory", cfg(), profile) do
			if o.kind == "weapon" and profile.owned.weapons[o.id] then
				local ok, why = Shops.canBuy(o, profile, 4)
				t.eq(ok, false)
				t.eq(why, "owned")
			end
		end
	end)
	t.test("purchase gates: level, tier, funds", function()
		local profile = Schema.default()
		local offer: any = {
			id = "X",
			kind = "weapon",
			nameKey = "x",
			price = 100,
			currency = "credits",
			level = 5,
			tier = 2,
		}
		profile.credits = 1000
		t.eq(select(2, Shops.canBuy(offer, profile, 4)), "level")
		profile.level = 5
		t.eq(select(2, Shops.canBuy(offer, profile, 1)), "tier")
		profile.credits = 50
		t.eq(select(2, Shops.canBuy(offer, profile, 2)), "funds")
		profile.credits = 100
		t.eq(Shops.canBuy(offer, profile, 2), true)
	end)
	t.test("medical tier discounts consumables only", function()
		local profile = Schema.default()
		profile.base.medical = 2
		t.eq(
			Shops.price(
				{
					id = "M",
					kind = "item",
					nameKey = "x",
					price = 100,
					currency = "credits",
					level = 1,
					tier = 1,
				} :: any,
				profile
			),
			90
		)
		t.eq(
			Shops.price(
				{
					id = "W",
					kind = "weapon",
					nameKey = "x",
					price = 100,
					currency = "credits",
					level = 1,
					tier = 1,
				} :: any,
				profile
			),
			100
		)
	end)
	t.test("base upgrades: requirements and max tier", function()
		local ups = Config.get("BaseUpgrades")
		local profile = Schema.default()
		profile.level, profile.credits, profile.scrap, profile.tokens = 50, 1e6, 1e6, 100
		t.eq(select(2, Shops.canUpgrade("defenses", ups.defenses, ups, profile)), "requires")
		profile.base.radio = 1
		t.eq(Shops.canUpgrade("defenses", ups.defenses, ups, profile), true)
		profile.base.range = ups.range.maxTier
		t.eq(select(2, Shops.canUpgrade("range", ups.range, ups, profile)), "max")
	end)
end
