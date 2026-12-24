--!strict
-- Server-validated shops, equip, salvage, crafting, meals, heal station and the Fort Sentinel upgrade tree.
-- Client sends intent (shopId, offerId). Everything else (distance, level, tier, funds, stock) is checked here.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local ShopLogic = require(Shared.Logic.Shops)
local SurvivalLogic = require(Shared.Logic.Survival)
local MarketLogic = require(Shared.Logic.Market)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Shop")
local Shop = {}
Shop.Deps = {
	"DataService",
	"EconomyService",
	"InventoryService",
	"AmmoService",
	"InteractService",
	"ZoneService",
	"VitalsService",
	"WorldService",
}

local data, econ, inv, ammo, interact, zones, vitals: any
local receipts: { any } = {}
local healReady: { [Player]: number } = {}

local SCREEN_FOR_INTERACT: { [string]: string } = {
	Armory = "Armory",
	Medical = "Medical",
	Garage = "Garage",
	Workshop = "Workshop",
	MessHall = "MessHall",
	Trader = "Trader",
	Outfitter = "Outfitter",
	Warehouse = "Warehouse",
	MissionBoard = "Missions",
	Barracks = "Barracks",
	RadioRoom = "Comms",
	Parking = "Parking",
	FiringRange = "Range",
	TrainingCourse = "Tutorial",
}
local SHOP_INTERACT = {
	Armory = "Armory",
	Medical = "Medical",
	Garage = "Garage",
	Workshop = "Workshop",
	MessHall = "MessHall",
	Trader = "Trader",
	Outfitter = "Outfitter",
}

function Shop:Init(all)
	data, econ, inv, ammo, interact, zones, vitals =
		all.DataService,
		all.EconomyService,
		all.InventoryService,
		all.AmmoService,
		all.InteractService,
		all.ZoneService,
		all.VitalsService
end

local function cfgBundle(): any
	return {
		Shops = Config.get("Shops"),
		Weapons = Config.get("Weapons"),
		Attachments = Config.get("Attachments"),
		Items = Config.get("Items"),
		Ammo = Config.get("Ammo"),
		Vehicles = Config.get("Vehicles"),
		Market = Config.get("Market"),
		Campaign = Config.get("Campaign"),
	}
end

local function nearInteract(player: Player, interactId: string): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	local maxD = Config.get("Shops").maxDistance
	for _, part in CollectionService:GetTagged("Interactable") do
		if
			part:IsA("BasePart")
			and part:GetAttribute("InteractId") == interactId
			and (part.Position - root.Position).Magnitude <= maxD
		then
			return true
		end
	end
	return false
end

local function shopTier(profile: any, shopId: string): number
	local up = Config.get("Shops").shops[shopId].upgrade
	return 1 + (up and profile.base[up] or 0)
end

local function serialize(offers: { any }, profile: any, tier: number): { any }
	local out = {}
	for _, o in offers do
		local ok, why = ShopLogic.canBuy(o, profile, tier, Config.get("Reputation"))
		table.insert(out, {
			id = o.id,
			kind = o.kind,
			nameKey = o.nameKey,
			price = ShopLogic.price(o, profile),
			currency = o.currency,
			level = o.level,
			world = o.world,
			tier = o.tier,
			owned = o.owned,
			canBuy = ok,
			reason = why,
			materials = o.materials,
			amount = o.amount, -- ammo packs: the card reads "<n> rounds" (was always 0 before E30)
		})
	end
	return out
end

local function catalog(player: Player, shopId: string): any
	local profile = data.get(player)
	local def = Config.get("Shops").shops[shopId]
	if not profile or not def or not nearInteract(player, SHOP_INTERACT[shopId]) then
		return nil
	end
	local tier = shopTier(profile, shopId)
	local sellable = nil
	if def.sells then
		sellable = {}
		local market, items, st = Config.get("Market"), Config.get("Items"), inv.get(player)
		for id, n in (st and st.items) or {} do
			local each = MarketLogic.sellPrice(market, items[id], 1)
			if n > 0 and each > 0 then
				table.insert(sellable, { id = id, nameKey = items[id].nameKey, count = n, each = each })
			end
		end
		table.sort(sellable, function(a, b)
			return a.id < b.id
		end)
	end
	return {
		shopId = shopId,
		tier = tier,
		offers = serialize(ShopLogic.offers(shopId, cfgBundle(), profile), profile, tier),
		credits = profile.credits,
		scrap = profile.scrap,
		tokens = profile.tokens,
		sellable = sellable,
		cosmetic = profile.cosmetic,
		level = profile.level,
	}
end

local function grant(player: Player, profile: any, offer: any, shops: any): (boolean, string?)
	if offer.kind == "weapon" then
		profile.owned.weapons[offer.id] = true
	elseif offer.kind == "vehicle" then
		profile.owned.vehicles[offer.id] = true
	elseif offer.kind == "attachment" then
		profile.unlocks["att_" .. offer.id] = true
	elseif offer.kind == "cosmetic" then
		profile.owned.cosmetics[offer.id] = true
	elseif offer.kind == "ammo" then
		if ammo.add(player, offer.ammoType, offer.amount) <= 0 then
			return false, "stock"
		end
	elseif offer.kind == "item" then
		if not inv.addItem(player, offer.id, 1) then
			return false, "stock"
		end
	elseif offer.kind == "meal" then
		local m = shops.meals[offer.id]
		local attr = m.buff == "SpeedMult" and "MealSpeed" or m.buff
		player:SetAttribute(attr, m.value)
		if m.buff == "MaxHealth" then
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.MaxHealth = m.value
				hum.Health = math.max(hum.Health, 1)
			end
		end
		vitals.recalc(player)
		task.delay(m.seconds, function()
			if player.Parent then
				player:SetAttribute(attr, nil)
				if m.buff == "MaxHealth" then
					local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					if hum then
						hum.MaxHealth = 100
					end
				end
				vitals.recalc(player)
			end
		end)
	elseif offer.kind == "craft" then
		local r = shops.recipes[offer.id]
		local g = r.gives
		local st = inv.get(player)
		if not st or not SurvivalLogic.hasMaterials(st.items, r.materials) then
			return false, "materials"
		end
		if g.kind == "ammo" then
			if ammo.add(player, g.id, g.amount) <= 0 then
				return false, "stock"
			end
		elseif g.kind == "item" then
			if not inv.addItem(player, g.id, g.amount) then
				return false, "stock"
			end
		elseif g.kind == "unlock" then
			if profile.unlocks[g.id] then
				return false, "owned"
			end
			profile.unlocks[g.id] = true
		end
		if r.credits > 0 and not econ.spend(player, "credits", r.credits, "craft:" .. offer.id) then
			return false, "funds"
		end
		for mat, n in r.materials or {} do
			inv.take(player, mat, n)
		end
	end
	return true, nil
end

-- E64 free test: a meal without paying
function Shop.serve(player: Player, profile: any, mealId: string): (boolean, string?)
	return grant(player, profile, { kind = "meal", id = mealId }, Config.get("Shops"))
end

local WEAPON_SLOTS = { "primary", "secondary", "melee", "slot4", "slot5", "slot6" }

local function buy(player: Player, shopId: string, offerId: string, replaceSlot: string?): any
	local profile = data.get(player)
	local shops = Config.get("Shops")
	local def = shops.shops[shopId]
	if not profile or not def or not nearInteract(player, SHOP_INTERACT[shopId]) then
		return { ok = false, reason = "range" }
	end
	local tier = shopTier(profile, shopId)
	local offer
	for _, o in ShopLogic.offers(shopId, cfgBundle(), profile) do
		if o.id == offerId then
			offer = o
			break
		end
	end
	if not offer then
		return { ok = false, reason = "unknown" }
	end
	local ok, why = ShopLogic.canBuy(offer, profile, tier, Config.get("Reputation"))
	if not ok then
		return { ok = false, reason = why }
	end
	if offer.kind == "weapon" then
		profile.loadout = profile.loadout or {}
		if replaceSlot and not table.find(WEAPON_SLOTS, replaceSlot) then
			return { ok = false, reason = "slot" }
		end
		-- the live slots, not the saved loadout: a gun picked up off the ground is carried but not saved
		local st = inv.get(player)
		local emptySlot: string? = nil
		for _, slot in WEAPON_SLOTS do
			local held = if st then st.slots[slot] else profile.loadout[slot]
			if not (held and held ~= "") then
				emptySlot = slot
				break
			end
		end
		-- E37 (owner: "add it in the empty slot, don't change my weapons until I drop them"): a new gun goes to
		-- the first empty slot. With all 6 full it is bought into your collection and nothing you carry changes.
		replaceSlot = emptySlot
	end
	local price = ShopLogic.price(offer, profile)
	-- grant first (can fail on full stacks) then charge; refund path keeps the ledger consistent
	local granted, gwhy = grant(player, profile, offer, shops)
	if not granted then
		return { ok = false, reason = gwhy }
	end
	if not econ.spend(player, offer.currency, price, "shop:" .. shopId .. ":" .. offerId) then
		-- should be impossible after canBuy; undo permanent grants
		if offer.kind == "weapon" then
			profile.owned.weapons[offer.id] = nil
		end
		if offer.kind == "attachment" then
			profile.unlocks["att_" .. offer.id] = nil
		end
		if offer.kind == "cosmetic" then
			profile.owned.cosmetics[offer.id] = nil
		end
		return { ok = false, reason = "funds" }
	end
	if offer.kind == "weapon" and replaceSlot then
		profile.loadout[replaceSlot] = offer.id
	end
	data.saveSoon(player) -- E39: purchases are saved within seconds
	inv.refresh(player)
	if offer.kind == "weapon" and not replaceSlot then
		Net.fire(player, "Notify", "shop.slotsFull")
	end
	local receipt = {
		t = os.time(),
		user = player.UserId,
		shop = shopId,
		offer = offerId,
		paid = price,
		currency = offer.currency,
		balance = profile[offer.currency],
	}
	table.insert(receipts, receipt)
	if #receipts > 400 then
		table.remove(receipts, 1)
	end
	log:info("%s bought %s/%s for %d %s", player.Name, shopId, offerId, price, offer.currency)
	Net.fire(player, "Notify", "notify.purchased", { item = offer.nameKey or offerId }) -- HUD translates key args
	return { ok = true, receipt = receipt }
end

function Shop.receipts(): { any }
	return receipts
end

function Shop:Start()
	interact.Interacted:Connect(function(player, id)
		local screen = SCREEN_FOR_INTERACT[id]
		if screen == "Tutorial" and not Config.get("Balance").tutorialEnabled then
			return -- tutorial removed from play; the training course stays as scenery
		end
		if screen then
			Net.fire(player, "OpenScreen", screen, id)
		end
	end)
	Net.on("ShopCatalog", catalog)
	Net.on("ShopBuy", buy)
	-- sell-back (Phase E3): only at shops with `sells`, only items, at Market.sellRatio of the price
	Net.on("ShopSell", function(player, shopId, itemId, n)
		local def = Config.get("Shops").shops[shopId]
		local item = Config.get("Items")[itemId]
		local st = inv.get(player)
		n = math.floor(tonumber(n) or 1)
		if not def or not def.sells or not st or not nearInteract(player, SHOP_INTERACT[shopId]) then
			return { ok = false, reason = "range" }
		end
		local market = Config.get("Market")
		local ok, why = MarketLogic.canSell(market, item, st.items[itemId] or 0, n)
		if not ok then
			return { ok = false, reason = why }
		end
		if not inv.take(player, itemId, n) then
			return { ok = false, reason = "none" }
		end
		local paid = MarketLogic.sellPrice(market, item, n)
		econ.add(player, "credits", paid, "sell:" .. itemId)
		log:info("%s sold %dx %s for %d", player.Name, n, itemId, paid)
		return { ok = true, paid = paid }
	end)

	-- E37: Equip never replaces a gun you carry. Already carried: switch to it. Otherwise it goes to the first
	-- empty slot; with all 6 full you are told to drop one (X). The slot argument is ignored (kept for the remote).
	Net.on("Equip", function(player, _slot, weaponId)
		local profile = data.get(player)
		local w = Config.get("Weapons")[weaponId]
		local st = inv.get(player)
		if not profile or not w or not st or not profile.owned.weapons[weaponId] then
			return false
		end
		for _, slot in WEAPON_SLOTS do
			if st.slots[slot] == weaponId then
				inv.equip(player, slot)
				return true
			end
		end
		for _, slot in WEAPON_SLOTS do
			if (st.slots[slot] or "") == "" then
				profile.loadout[slot] = weaponId
				inv.refresh(player)
				inv.equip(player, slot)
				return true
			end
		end
		Net.fire(player, "Notify", "drop.slotsfull")
		return false
	end)

	Net.on("Salvage", function(player, weaponId)
		local profile = data.get(player)
		local w = Config.get("Weapons")[weaponId]
		if
			not profile
			or not w
			or w.price <= 0
			or not profile.owned.weapons[weaponId]
			or not nearInteract(player, "Workshop")
		then
			return false
		end
		for _, id in profile.loadout do
			if id == weaponId then
				return false -- cannot salvage an equipped weapon
			end
		end
		profile.owned.weapons[weaponId] = nil
		econ.add(
			player,
			"scrap",
			math.floor(w.price * Config.get("Shops").salvageRatio),
			"salvage:" .. weaponId
		)
		return true
	end)

	Net.on("BaseState", function(player)
		local profile = data.get(player)
		if not profile then
			return nil
		end
		local out = {}
		for id, def in Config.get("BaseUpgrades") do
			local ok, why = ShopLogic.canUpgrade(id, def, Config.get("BaseUpgrades"), profile)
			out[id] = {
				tier = profile.base[id] or 0,
				max = def.maxTier,
				cost = ShopLogic.upgradeCost(def, profile.base[id] or 0),
				canUpgrade = ok,
				reason = why,
				level = def.level,
				nameKey = def.nameKey,
				descKey = def.descKey,
			}
		end
		return out
	end)

	Net.on("BaseUpgrade", function(player, id)
		local profile = data.get(player)
		local defs = Config.get("BaseUpgrades")
		local def = defs[id]
		if not profile or not def or not zones.playerInSafeZone(player) then
			return { ok = false, reason = "range" }
		end
		local ok, why = ShopLogic.canUpgrade(id, def, defs, profile)
		if not ok then
			return { ok = false, reason = why }
		end
		local cost = ShopLogic.upgradeCost(def, profile.base[id] or 0) :: any
		for cur, amount in cost do
			if amount > 0 and not econ.spend(player, cur, amount, "upgrade:" .. id) then
				return { ok = false, reason = "funds" }
			end
		end
		profile.base[id] = (profile.base[id] or 0) + 1
		player:SetAttribute("Base_" .. id, profile.base[id])
		return { ok = true, tier = profile.base[id] }
	end)

	Net.on("HealStation", function(player)
		local now = os.clock()
		if (healReady[player] or 0) > now or not nearInteract(player, "Medical") then
			return false
		end
		healReady[player] = now + Config.get("Shops").healCooldown
		vitals.heal(player, 1000)
		return true
	end)

	data.Loaded:Connect(function(player, profile)
		for id, tier in profile.base do
			player:SetAttribute("Base_" .. id, tier)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		healReady[p] = nil
	end)
end

return Shop
