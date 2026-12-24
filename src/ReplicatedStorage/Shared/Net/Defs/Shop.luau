--!strict
local V = require(script.Parent.Parent.Parent.Util.Validate)
return {
	ShopCatalog = {
		kind = "func",
		rate = 4,
		burst = 6,
		check = function(shopId: any)
			return V.id(shopId)
		end,
	},
	ShopBuy = {
		kind = "func",
		rate = 3,
		burst = 5,
		check = function(shopId: any, offerId: any, slot: any)
			return V.id(shopId)
				and V.id(offerId)
				and (
					slot == nil
					or table.find({ "primary", "secondary", "melee", "slot4", "slot5", "slot6" }, slot)
						~= nil
				)
		end,
	},
	-- Phase E64: the free test shop (category, item or "*" = the whole category)
	FreeTest = {
		kind = "func",
		rate = 4,
		burst = 8,
		check = function(category: any, id: any)
			return V.id(category) and (id == "*" or V.string(id, 48))
		end,
	},
	ShopSell = {
		kind = "func",
		rate = 3,
		burst = 5,
		check = function(shopId: any, itemId: any, n: any)
			return V.id(shopId) and V.id(itemId) and V.integer(n, 1, 50)
		end,
	},
	RangeDrill = {
		kind = "func",
		rate = 1,
		burst = 2,
		check = function(elite: any)
			return elite == nil or V.bool(elite)
		end,
	},
	CommsIntel = { kind = "func", rate = 2, burst = 4 },
	CommsDrop = { kind = "func", rate = 1, burst = 2 },
	StorageState = { kind = "func", rate = 3, burst = 5 },
	StorageMove = {
		kind = "func",
		rate = 4,
		burst = 6,
		check = function(dir: any, itemId: any, n: any)
			return (dir == "in" or dir == "out") and V.id(itemId) and V.integer(n, 1, 50)
		end,
	},
	CosmeticEquip = {
		kind = "func",
		rate = 3,
		burst = 5,
		check = function(slot: any, id: any)
			return (slot == "helmet" or slot == "vest") and V.string(id, 32)
		end,
	},
	Salvage = {
		kind = "func",
		rate = 2,
		burst = 4,
		check = function(weaponId: any)
			return V.id(weaponId)
		end,
	},
	BaseUpgrade = {
		kind = "func",
		rate = 2,
		burst = 3,
		check = function(id: any)
			return V.id(id)
		end,
	},
	BaseState = { kind = "func", rate = 3, burst = 5 },
	Equip = {
		kind = "func",
		rate = 4,
		burst = 6,
		check = function(slot: any, weaponId: any)
			return V.id(slot) and V.id(weaponId)
		end,
	},
	HealStation = { kind = "func", rate = 1, burst = 2 },
	ProfileState = { kind = "func", rate = 3, burst = 5 },
	OpenScreen = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	MapCells = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	MapRequest = { kind = "func", rate = 1, burst = 2 },
	-- E15b: static map detail built from the real world (water, trees, NPCs, stations, intel pickups)
	MapDetail = { kind = "func", rate = 1, burst = 2 },
}
