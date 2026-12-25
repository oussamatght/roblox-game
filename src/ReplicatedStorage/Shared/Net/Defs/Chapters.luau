--!strict
-- Phase H2: story chapters. ChapterFx(kind, ...): face(direction) begin(chapterId) goal(id) power() doc(chapterId, docId) keypad()
-- choice(seconds) saved() boss(model) stun(model, seconds) spark(pos) alarm(seconds) done(chapterId, paid) left(reason)
local V = require(script.Parent.Parent.Parent.Util.Validate)
return {
	ChapterFx = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	-- the state of the story you are in: { chapter, host, flags, docs, members } or nil
	ChapterState = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	ChapterList = { kind = "func", rate = 1, burst = 3 },
	-- start or continue on your own save; again = begin a finished chapter anew
	ChapterStart = {
		kind = "func",
		rate = 0.5,
		burst = 2,
		check = function(id: any, again: any)
			return V.id(id) and (again == nil or V.bool(again))
		end,
	},
	ChapterLeave = { kind = "func", rate = 0.5, burst = 2 },
	ChapterCode = {
		kind = "func",
		rate = 1,
		burst = 3,
		check = function(code: any)
			return V.string(code, 8)
		end,
	},
	ChapterChoice = {
		kind = "func",
		rate = 1,
		burst = 2,
		check = function(take: any)
			return V.bool(take)
		end,
	},
}
