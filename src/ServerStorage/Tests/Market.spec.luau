--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Market = require(Shared.Logic.Market)
local Shops = require(Shared.Logic.Shops)
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

return function(t)
	local market = Config.get("Market")
	local items = Config.get("Items")

	t.test("selling never pays more than buying (no money loop)", function()
		for id, it in items do
			if it.price > 0 then
				t.ok(Market.sellPrice(market, it, 1) < it.price, id)
				t.ok(Market.sellPrice(market, it, 1) >= 1, id)
			end
		end
		t.eq(Market.sellPrice(market, items.MEDKIT, 3), Market.sellPrice(market, items.MEDKIT, 1) * 3)
		t.eq(Market.sellPrice(market, nil, 1), 0)
	end)

	t.test("canSell rejects missing items", function()
		t.eq(select(2, Market.canSell(market, items.MEDKIT, 0, 1)), "none")
		t.eq(select(2, Market.canSell(market, items.MEDKIT, 1, 2)), "none")
		t.ok((Market.canSell(market, items.MEDKIT, 2, 2)))
	end)

	t.test("warehouse deposit respects slots and per-item cap", function()
		local storage = {}
		for i = 1, market.storage.slots do
			storage["X" .. i] = 1
		end
		t.eq(select(2, Market.canDeposit(market, storage, "MEDKIT", items.MEDKIT, 1, 1)), "slots")
		storage.X1 = nil
		t.ok((Market.canDeposit(market, storage, "MEDKIT", items.MEDKIT, 1, 1)))
		local cap = Market.storageCap(market, items.MEDKIT)
		t.eq(select(2, Market.canDeposit(market, { MEDKIT = cap }, "MEDKIT", items.MEDKIT, 1, 1)), "full")
		t.eq(select(2, Market.canDeposit(market, {}, "MEDKIT", items.MEDKIT, 0, 1)), "none")
	end)

	t.test("warehouse withdraw respects backpack stack", function()
		local st = { MEDKIT = 5 }
		t.eq(select(2, Market.canWithdraw(st, "MEDKIT", items.MEDKIT, items.MEDKIT.stack, 1)), "full")
		t.eq(select(2, Market.canWithdraw(st, "MEDKIT", items.MEDKIT, 0, 6)), "none")
		t.ok((Market.canWithdraw(st, "MEDKIT", items.MEDKIT, 0, 2)))
	end)

	t.test("confirmation threshold and trader lines", function()
		t.ok(Market.needsConfirm(market, market.confirmAbove, false))
		t.ok(not Market.needsConfirm(market, market.confirmAbove - 1, false))
		t.ok(Market.needsConfirm(market, 1, true))
		for id, tr in market.traders do
			t.ok(Loc.has(tr.nameKey) and Loc.has(tr.titleKey), id)
			for _, lines in tr.lines do
				for _, k in lines do
					t.ok(Loc.has(k), k)
				end
			end
			t.ok(Market.line(market, id, "greet", 7) ~= nil, id)
		end
	end)

	t.test("market shops offer materials and cosmetics; cosmetics have loc keys", function()
		local cfg = {
			Shops = Config.get("Shops"),
			Weapons = Config.get("Weapons"),
			Attachments = Config.get("Attachments"),
			Items = items,
			Ammo = Config.get("Ammo"),
			Vehicles = Config.get("Vehicles"),
			Market = market,
		}
		local profile = {
			level = 1,
			credits = 0,
			owned = { weapons = {}, vehicles = {}, cosmetics = { HELM_OLIVE = true } },
			unlocks = {},
			base = {},
		}
		local kinds = {}
		for _, o in Shops.offers("Trader", cfg, profile) do
			kinds[o.id] = o.kind
		end
		t.eq(kinds.CLOTH, "item")
		t.eq(kinds.MEDKIT, "item")
		local n, owned = 0, 0
		for _, o in Shops.offers("Outfitter", cfg, profile) do
			n += 1
			owned += o.owned and 1 or 0
			t.ok(Loc.has(o.nameKey), o.id)
		end
		t.ok(n >= 10)
		t.eq(owned, 1)
		for _, s in market.stalls do
			t.ok(market.traders[s.id] ~= nil and Loc.has(s.signKey), s.id)
		end
	end)
end
