--!strict
local V = require(script.Parent.Parent.Parent.Util.Validate)
return {
	HackStart = { kind = "event", rate = 0, burst = 0, serverToClient = true }, -- (sequence: {string}, showSeconds)
	HackSubmit = {
		kind = "func",
		rate = 1,
		burst = 2,
		check = function(answer: any)
			return V.string(answer, 16)
		end,
	},
	EndingVoteOpen = { kind = "event", rate = 0, burst = 0, serverToClient = true }, -- (seconds)
	EndingVote = {
		kind = "event",
		rate = 2,
		burst = 3,
		check = function(choice: any)
			return choice == "cure" or choice == "seal" or choice == "burn"
		end,
	},
	EndingVoteState = { kind = "event", rate = 0, burst = 0, serverToClient = true }, -- (tally, result?)
	DawnState = { kind = "event", rate = 0, burst = 0, serverToClient = true }, -- (state|nil)
}
