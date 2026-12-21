--!strict
-- Phase E11: Black Ledger placement and tuning, ending/beacon award gear, collectible targets from the design.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local Shops = require(Shared.Logic.Shops)
local Loc = require(Shared.Localization)

local function hasKey(k: string): boolean
	return Loc.t(k) ~= k
end

return function(t)
	t.test("Black Ledger sites exist and units are fair (visible windup, beatable)", function()
		local bl = Config.get("Facility").blackLedger
		local n = 0
		for _, s in bl.sites do
			t.ok(Pois.get(s.site) ~= nil, "site " .. s.site)
			n += #s.turrets + s.drones
		end
		t.ok(n >= 10, "enough units: " .. n)
		for _, kind in { "turret", "drone" } do
			local u = bl[kind]
			t.ok(u.windup >= 0.5, kind .. " telegraphs before firing")
			t.ok(u.damage * u.burst < 100, kind .. " cannot kill a full-health player in one burst")
			t.ok(u.rest > 0 and u.hp > 0, kind .. " rests between bursts")
			t.ok(hasKey("ledger." .. kind), kind .. " name localized")
		end
		t.ok(bl.explosiveMult > 1, "explosives are the answer")
	end)

	t.test("ending and beacon gear is awarded, never sold", function()
		local story, market = Config.get("Story"), Config.get("Market")
		for _, e in { "cure", "seal", "burn" } do
			local id = story.endingRewards[e]
			t.ok(id ~= nil and market.cosmetics[id] ~= nil and market.cosmetics[id].award, e .. " award gear")
			t.ok(hasKey("title." .. e), "title." .. e)
		end
		for _, id in story.beaconSet do
			t.ok(market.cosmetics[id] and market.cosmetics[id].award, id .. " award")
		end
		local profile = { owned = { cosmetics = {} }, level = 99 }
		local bundle = {
			Shops = Config.get("Shops"),
			Weapons = Config.get("Weapons"),
			Attachments = Config.get("Attachments"),
			Items = Config.get("Items"),
			Ammo = Config.get("Ammo"),
			Vehicles = Config.get("Vehicles"),
			Market = market,
		}
		local offers = Shops.offers("Outfitter", bundle, profile)
		t.ok(#offers > 0, "the Outfitter sells something")
		for _, o in offers do
			t.ok(
				not market.cosmetics[o.id] or not market.cosmetics[o.id].award,
				o.id .. " must not be for sale"
			)
		end
		profile.owned.cosmetics.HELM_CURE = true
		local found = false
		for _, o in Shops.offers("Outfitter", bundle, profile) do
			found = found or o.id == "HELM_CURE"
		end
		t.ok(found, "owned award gear is listed so it can be worn")
	end)

	t.test("collectibles reach the design targets where promised", function()
		local count: { [string]: number } = {}
		local slots: { [number]: string } = {}
		for _, c in Config.get("Story").collectibles do
			count[c.kind] = (count[c.kind] or 0) + 1
			t.ok(Pois.get(c.poi) ~= nil, c.id .. " poi " .. c.poi)
			t.ok(slots[c.slot] == nil, c.id .. " slot " .. c.slot .. " unique")
			slots[c.slot] = c.id
			t.ok(hasKey(c.titleKey) and hasKey(c.textKey), c.id .. " text")
		end
		t.eq(count.beacon, 12)
		t.eq(count.dogtag, 25)
		t.ok((count.document or 0) >= 38, "documents " .. tostring(count.document))
		t.ok((count.audiolog or 0) >= 30, "audio logs " .. tostring(count.audiolog))
	end)
end
