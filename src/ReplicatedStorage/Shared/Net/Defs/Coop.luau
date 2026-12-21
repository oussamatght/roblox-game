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
	-- server -> client
	DeathReport = { kind = "event", rate = 0, burst = 0, serverToClient = true },
}
