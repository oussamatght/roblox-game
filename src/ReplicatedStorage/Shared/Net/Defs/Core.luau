--!strict
local V = require(script.Parent.Parent.Parent.Util.Validate)
return {
	Ping = { kind = "func", rate = 2, burst = 4 },
	ClientReady = { kind = "event", rate = 1, burst = 2 },
	SetSetting = {
		kind = "event",
		rate = 5,
		burst = 10,
		check = function(key: any, value: any)
			return V.id(key) and (V.bool(value) or V.number(value, -1e6, 1e6) or V.string(value, 32))
		end,
	},
	Notify = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	-- Phase E14: (amount, reasonCategory, currency) after every successful credit / token / scrap change
	MoneyDelta = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	ProfileUpdate = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	Admin = {
		kind = "event",
		rate = 3,
		burst = 5,
		check = function(cmd: any, a: any, b: any)
			return V.string(cmd, 24) and (a == nil or V.string(a, 48)) and (b == nil or V.string(b, 48))
		end,
	},
}
