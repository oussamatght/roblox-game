--!strict
local V = require(script.Parent.Parent.Parent.Util.Validate)
return {
	LootOpened = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	WorldCatalog = { kind = "func", rate = 1, burst = 2 },
	WorldProgressionRequest = { kind = "func", rate = 1, burst = 2 },
	-- Phase E20: Proving Ground trials
	TrialEnter = {
		kind = "func",
		rate = 0.5,
		burst = 2,
		check = function(world: any)
			return V.integer(world, 1, 20)
		end,
	},
	TrialLeave = { kind = "func", rate = 0.5, burst = 2 },
	-- Phase E23: teleport to an unlocked world (0 = the Fort); the server checks unlock, travel point and cooldown
	WorldTravel = {
		kind = "func",
		rate = 0.5,
		burst = 2,
		check = function(world: any)
			return V.integer(world, 0, 20)
		end,
	},
	-- Phase E24: Pause > Story, the films this player has seen and a replay (server: only in the Fort, seen films)
	StoryFilms = { kind = "func", rate = 1, burst = 3 },
	StoryReplay = {
		kind = "func",
		rate = 0.5,
		burst = 2,
		check = function(key: any)
			return V.id(key)
		end,
	},
	-- Phase E25 easter eggs: the ones this player found (with their spots), and a find
	SecretList = { kind = "func", rate = 1, burst = 3 },
	SecretFound = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	TrialState = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	WorldProgressionChanged = { kind = "event", rate = 0, burst = 0, serverToClient = true },
}
