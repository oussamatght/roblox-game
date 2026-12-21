--!strict
-- Phase E9: co-op rules and death reports.
local V = require(script.Parent.Parent.Parent.Util.Validate)
return {
	CoopRules = {
		kind = "func",
		rate = 2,
		burst = 4,
		check = function(id: any)
			return id == nil or V.id(id)
		end,
	},
	-- E40: downed choice ("wait" | "giveup") and rejoining a teammate after giving up
	DownedChoice = {
		kind = "func",
		rate = 1,
		burst = 3,
		check = function(choice: any)
			return choice == "wait" or choice == "giveup"
		end,
	},
	RejoinTeammate = { kind = "func", rate = 0.5, burst = 2 },
	-- server -> client
	DeathReport = { kind = "event", rate = 0, burst = 0, serverToClient = true },
}
