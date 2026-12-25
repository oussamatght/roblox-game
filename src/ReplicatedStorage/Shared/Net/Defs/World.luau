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
	-- Phase E61: base building. State of one plot; what the player wants done there (build, upgrade, rebuild, remove,
	-- collect); effects (plot, what, position(s) or seconds, flight time)
	FortBuildState = {
		kind = "func",
		rate = 3,
		burst = 6,
		check = function(plot: any)
			return V.id(plot)
		end,
	},
	FortBuildAct = {
		kind = "func",
		rate = 2,
		burst = 4,
		check = function(plot: any, act: any, kind: any)
			return V.id(plot) and V.id(act) and (kind == nil or V.id(kind))
		end,
	},
	FortFx = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	-- Phase E65: the checkpoint flags this player found; travel from one to another
	CheckpointList = { kind = "func", rate = 1, burst = 3 },
	CheckpointTravel = {
		kind = "func",
		rate = 0.5,
		burst = 2,
		check = function(id: any)
			return V.string(id, 24)
		end,
	},
	-- Phase E68: small effects of the frontier activities (what, position)
	-- Phase E69: the parachute (true = open, false = let go; ChuteService checks the height)
	Chute = {
		kind = "event",
		rate = 3,
		burst = 6,
		check = function(open: any)
			return V.bool(open)
		end,
	},
	-- Phase E72: survivors of the second lands: their steps with this player and where the keepsakes lie; a spoken line
	FolkState = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	FolkSay = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	-- Phase E71: ride one of your animals ("" = the last one) or get off (false); MountService checks that it is yours
	Mount = {
		kind = "event",
		rate = 2,
		burst = 4,
		check = function(kind: any)
			return kind == false or V.string(kind, 24)
		end,
	},
	-- Phase E71: the animals this player has tamed: { [kind] = true }
	AnimalBook = { kind = "func", rate = 1, burst = 3 },
	-- Phase E70: the Explorer's Book of this player: { [world] = { [stamp] = true } }
	ExplorerBook = { kind = "func", rate = 1, burst = 3 },
	-- Phase E69: a race: (site id or nil, next gate, server time of the start or nil, result { medal, seconds } or nil)
	RallyState = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	AdventureFx = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	-- Phase E63: what a surprise does right now (site, what, position or number, seconds or number)
	SurpriseFx = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	WorldProgressionChanged = { kind = "event", rate = 0, burst = 0, serverToClient = true },
}
