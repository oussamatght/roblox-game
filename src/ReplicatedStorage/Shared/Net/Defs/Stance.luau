--!strict
-- Player stance / gear intents (Phase E1). Server validates state and owns the resulting attributes.
local V = require(script.Parent.Parent.Parent.Util.Validate)
return {
	Crouch = {
		kind = "event",
		rate = 4,
		burst = 6,
		check = function(on: any)
			return V.bool(on)
		end,
	},
	Flashlight = {
		kind = "event",
		rate = 3,
		burst = 5,
		check = function(on: any)
			return V.bool(on)
		end,
	},
	Dodge = { kind = "event", rate = 2, burst = 2 },
	UseAbility = { kind = "event", rate = 2, burst = 3 },
	-- server -> client: ability result ("ok" | "cooldown" | "nothing", abilityId, readyAt server time)
	AbilityResult = { kind = "event", rate = 0, burst = 0, serverToClient = true },
}
