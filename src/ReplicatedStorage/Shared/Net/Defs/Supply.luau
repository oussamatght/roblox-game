--!strict
-- Phase E41: vehicle supply crates (buy at the Garage, carry, load at a vehicle prompt).
local V = require(script.Parent.Parent.Parent.Util.Validate)
return {
	SupplyState = { kind = "func", rate = 2, burst = 4 },
	SupplyBuy = {
		kind = "func",
		rate = 2,
		burst = 4,
		check = function(id: any, n: any)
			return V.id(id) and V.integer(n, 1, 20)
		end,
	},
	SupplyCarry = {
		kind = "func",
		rate = 3,
		burst = 5,
		check = function(id: any)
			return id == nil or V.id(id)
		end,
	},
	-- server -> client: the stock changed (bought, carried, loaded)
	SupplyChanged = { kind = "event", rate = 0, burst = 0, serverToClient = true },
}
