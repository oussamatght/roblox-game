--!strict
local V = require(script.Parent.Parent.Parent.Util.Validate)
return {
	SkillState = { kind = "func", rate = 2, burst = 4 },
	SkillChoose = {
		kind = "func",
		rate = 0.5,
		burst = 2,
		check = function(cls: any)
			return V.id(cls)
		end,
	},
	SkillUnlock = {
		kind = "func",
		rate = 2,
		burst = 4,
		check = function(node: any)
			return V.string(node, 40)
		end,
	},
	SkillRespec = { kind = "func", rate = 0.2, burst = 1 },
	OutpostList = { kind = "func", rate = 1, burst = 3 },
	Travel = {
		kind = "func",
		rate = 0.3,
		burst = 1,
		check = function(id: any)
			return V.id(id)
		end,
	},
	OpsState = { kind = "func", rate = 1, burst = 3 },
	AchievementList = { kind = "func", rate = 0.5, burst = 2 },
	LeaderboardList = {
		kind = "func",
		rate = 0.5,
		burst = 2,
		check = function(board: any)
			return V.id(board)
		end,
	},
	OpClaim = {
		kind = "func",
		rate = 1,
		burst = 3,
		check = function(id: any)
			return V.id(id)
		end,
	},
}
