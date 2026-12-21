--!strict
local V = require(script.Parent.Parent.Parent.Util.Validate)
return {
	MissionList = { kind = "func", rate = 2, burst = 4 },
	MissionStart = {
		kind = "func",
		rate = 1,
		burst = 3,
		check = function(id: any)
			return V.id(id)
		end,
	},
	DialogueChoose = {
		kind = "func",
		rate = 4,
		burst = 8,
		check = function(i: any)
			return V.integer(i, 1, 8)
		end,
	},
	MissionBrief = {
		kind = "func",
		rate = 4,
		burst = 8,
		check = function(id: any)
			return V.id(id)
		end,
	},
	MissionAbandon = {
		kind = "func",
		rate = 1,
		burst = 3,
		check = function(id: any)
			return V.id(id)
		end,
	},
	TutorialStep = {
		kind = "event",
		rate = 2,
		burst = 6,
		check = function(step: any)
			return V.string(step, 24)
		end,
	},
	-- server -> client
	MissionState = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	MissionResult = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	Radio = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	Cutscene = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	EventState = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	TutorialState = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	Collected = { kind = "event", rate = 0, burst = 0, serverToClient = true },
}
