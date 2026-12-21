--!strict
-- Fort Sentinel warehouse (Phase E3). The backpack (InventoryService items) is per-session; the warehouse is saved in
-- the profile (profile.storage = { [itemId] = count }), so stocking up survives leaving the game. Moves only happen
-- within reach of the Warehouse stall; limits (slots, per-item cap) come from Config.Market.storage.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Server)
local Config = require(Shared.Config)
local Market = require(Shared.Logic.Market)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Storage")
local Storage = {}
Storage.Deps = { "DataService", "InventoryService" }

local data, inv: any

function Storage:Init(all)
	data, inv = all.DataService, all.InventoryService
end

local function near(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	local maxD = Config.get("Shops").maxDistance
	for _, part in CollectionService:GetTagged("Interactable") do
		local id = part:IsA("BasePart") and part:GetAttribute("InteractId")
		-- Phase E6a: a secured safe house's stash is a door to the same warehouse
		local ok = id == "Warehouse"
			or (id == "SafehouseStash" and part.Parent ~= nil and part.Parent:GetAttribute("Secured") == true)
		if ok and ((part :: BasePart).Position - root.Position).Magnitude <= maxD then
			return true
		end
	end
	return false
end

local function state(player: Player): any
	local profile, st = data.get(player), inv.get(player)
	if not profile or not st then
		return nil
	end
	local market = Config.get("Market")
	return {
		storage = profile.storage,
		backpack = st.items,
		slots = market.storage.slots,
		stackMult = market.storage.stackMult,
	}
end

-- dir "in" = backpack -> warehouse, "out" = warehouse -> backpack
function Storage.move(player: Player, dir: string, itemId: string, n: number): (boolean, string?)
	local profile, st = data.get(player), inv.get(player)
	local item = Config.get("Items")[itemId]
	if not profile or not st or not item then
		return false, "none"
	end
	if not near(player) then
		return false, "range"
	end
	local market = Config.get("Market")
	local have = st.items[itemId] or 0
	if dir == "in" then
		local ok, why = Market.canDeposit(market, profile.storage, itemId, item, have, n)
		if not ok then
			return false, why
		end
		if not inv.take(player, itemId, n) then
			return false, "none"
		end
		profile.storage[itemId] = (profile.storage[itemId] or 0) + n
	else
		local ok, why = Market.canWithdraw(profile.storage, itemId, item, have, n)
		if not ok then
			return false, why
		end
		-- take from storage first, then hand over; addItem can't fail here (stack room was checked) but stay safe
		profile.storage[itemId] -= n
		if profile.storage[itemId] <= 0 then
			profile.storage[itemId] = nil
		end
		if not inv.addItem(player, itemId, n) then
			profile.storage[itemId] = (profile.storage[itemId] or 0) + n
			return false, "full"
		end
	end
	log:debug("%s %s %dx %s", player.Name, dir, n, itemId)
	return true, nil
end

function Storage:Start()
	Net.on("StorageState", function(player)
		if not near(player) then
			return nil
		end
		return state(player)
	end)
	Net.on("StorageMove", function(player, dir, itemId, n)
		local ok, why = Storage.move(player, dir, itemId, n)
		return { ok = ok, reason = why, state = state(player) }
	end)
end

return Storage
