--!strict
-- Phase E33 parties: every call is intent only; PartyService checks leader, capacity, mode and state.
local V = require(script.Parent.Parent.Parent.Util.Validate)
local MODES = { duo = true, squad = true, elite = true }
return {
	PartyCreate = {
		kind = "func",
		rate = 0.5,
		burst = 3,
		check = function(mode: any)
			return MODES[mode] == true
		end,
	},
	PartySetMode = {
		kind = "func",
		rate = 1,
		burst = 3,
		check = function(mode: any)
			return MODES[mode] == true
		end,
	},
	PartyInvite = {
		kind = "func",
		rate = 0.5,
		burst = 4,
		check = function(userId: any)
			return V.userId(userId)
		end,
	},
	PartyRespond = {
		kind = "func",
		rate = 1,
		burst = 3,
		check = function(partyId: any, accept: any)
			return V.integer(partyId, 1, 2 ^ 53) and V.bool(accept)
		end,
	},
	PartyLeave = { kind = "func", rate = 0.5, burst = 2 },
	PartyKick = {
		kind = "func",
		rate = 1,
		burst = 3,
		check = function(userId: any)
			return V.userId(userId)
		end,
	},
	PartyReady = {
		kind = "func",
		rate = 2,
		burst = 4,
		check = function(ready: any)
			return V.bool(ready)
		end,
	},
	PartyStart = {
		kind = "func",
		rate = 0.5,
		burst = 2,
		check = function(world: any)
			return world == nil or V.integer(world, 1, 20)
		end,
	},
	PartyQueue = {
		kind = "func",
		rate = 0.5,
		burst = 3,
		check = function(on: any)
			return V.bool(on)
		end,
	},
	PartyGet = { kind = "func", rate = 2, burst = 5 },
	PartyRejoin = { kind = "func", rate = 0.2, burst = 1 },
	-- server -> client
	PartyState = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	PartyInvited = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	PartyRejoinOffer = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	PartyLaunched = { kind = "event", rate = 0, burst = 0, serverToClient = true },
}
