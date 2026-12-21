--!strict
local V = require(script.Parent.Parent.Parent.Util.Validate)
return {
	Fire = {
		kind = "event",
		rate = 28,
		burst = 40,
		check = function(dir: any, clientTime: any, aiming: any)
			return V.unitVector(dir) and V.time(clientTime) and V.bool(aiming)
		end,
	},
	Reload = { kind = "event", rate = 3, burst = 5 },
	EquipSlot = {
		kind = "event",
		rate = 6,
		burst = 10,
		check = function(slot: any)
			return V.id(slot)
		end,
	},
	Throw = {
		kind = "event",
		rate = 2,
		burst = 4,
		check = function(itemId: any, dir: any, clientTime: any)
			return V.id(itemId) and V.unitVector(dir) and V.time(clientTime)
		end,
	},
	UseItem = {
		kind = "event",
		rate = 2,
		burst = 4,
		check = function(itemId: any)
			return V.id(itemId)
		end,
	},
	-- hand one item to a nearby player (SurvivalService validates range, stock and the receiver's stack)
	GiveItem = {
		kind = "event",
		rate = 2,
		burst = 3,
		check = function(target: any, itemId: any)
			return V.instance(target) and V.id(itemId)
		end,
	},
	Sprint = {
		kind = "event",
		rate = 6,
		burst = 10,
		check = function(on: any)
			return V.bool(on)
		end,
	},
	AttachmentEquip = {
		kind = "event",
		rate = 2,
		burst = 4,
		check = function(weaponId: any, slot: any, attId: any)
			return V.id(weaponId) and V.id(slot) and (attId == nil or V.id(attId))
		end,
	},
	-- Phase E30: drop the weapon in a slot (it lands in front of you; anyone can pick it up)
	DropWeapon = {
		kind = "event",
		rate = 2,
		burst = 3,
		check = function(slot: any)
			return V.id(slot)
		end,
	},
	-- server -> client
	LoadoutUpdate = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	AmmoUpdate = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	-- E36: every ammo type you carry, for the Inventory Ammo tab (no arguments)
	AmmoReserves = { kind = "func", rate = 2, burst = 4 },
	HitConfirm = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	DamageIndicator = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	ShotFx = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	-- Phase E16: streak / multi-kill callouts, power-up pick-ups, explosions, airstrike flares, golden runner news
	Mayhem = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	-- Phase E27: kill-drop pickups for the pickup feed ("ammo"|"item", id, amount)
	Pickup = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	VitalsUpdate = { kind = "event", rate = 0, burst = 0, serverToClient = true },
}
