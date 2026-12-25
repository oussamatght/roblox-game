--!strict
-- Phase H3: the five save slots. Every answer is { ok, why, list, current }.
local V = require(script.Parent.Parent.Parent.Util.Validate)
local function slot(x: any): boolean
	return V.integer(x, 1, 5)
end
return {
	SaveList = { kind = "func", rate = 1, burst = 4 },
	SaveUse = {
		kind = "func",
		rate = 0.5,
		burst = 3,
		check = slot,
	},
	SaveCreate = {
		kind = "func",
		rate = 0.5,
		burst = 3,
		check = function(n: any, difficulty: any, overwrite: any)
			return slot(n) and V.id(difficulty) and V.bool(overwrite)
		end,
	},
	SaveDelete = {
		kind = "func",
		rate = 0.5,
		burst = 3,
		check = function(n: any, really: any)
			return slot(n) and V.bool(really)
		end,
	},
}
