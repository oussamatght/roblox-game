--!strict
-- Phase H5: joining a friend's story, in this server or in another one.
local V = require(script.Parent.Parent.Parent.Util.Validate)
return {
	StoryFriends = {
		kind = "func",
		rate = 0.5,
		burst = 3,
		check = function(ids: any)
			if type(ids) ~= "table" or #ids > 20 then
				return false
			end
			local n = 0
			for _, id in ids do
				n += 1
				if n > 20 or not V.userId(id) then
					return false
				end
			end
			return true
		end,
	},
	StoryJoin = {
		kind = "func",
		rate = 0.5,
		burst = 2,
		check = function(host: any)
			return V.userId(host)
		end,
	},
}
