--!strict
local V = require(script.Parent.Parent.Parent.Util.Validate)
local PINGS = { enemy = true, loot = true, danger = true, go = true }
local CHATS = {
	need_ammo = true,
	need_medic = true,
	cover_me = true,
	enemy_spotted = true,
	moving_out = true,
	thanks = true,
}
local EMOTES = { salute = true, point = true, thumbs = true, needammo = true }
return {
	SquadInvite = {
		kind = "event",
		rate = 0.5,
		burst = 3,
		check = function(userId: any)
			return V.userId(userId)
		end,
	},
	SquadRespond = {
		kind = "event",
		rate = 1,
		burst = 3,
		check = function(fromId: any, accept: any)
			return V.userId(fromId) and V.bool(accept)
		end,
	},
	SquadLeave = { kind = "event", rate = 0.5, burst = 2 },
	PingMark = {
		kind = "event",
		rate = 1.5,
		burst = 4,
		check = function(pos: any, kind: any)
			return V.vector3(pos) and PINGS[kind] == true
		end,
	},
	QuickChat = {
		kind = "event",
		rate = 0.5,
		burst = 3,
		check = function(id: any)
			return CHATS[id] == true
		end,
	},
	Emote = {
		kind = "event",
		rate = 0.5,
		burst = 2,
		check = function(id: any)
			return EMOTES[id] == true
		end,
	},
	-- server -> client
	SquadState = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	SquadInvited = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	PingShow = { kind = "event", rate = 0, burst = 0, serverToClient = true },
	QuickChatShow = { kind = "event", rate = 0, burst = 0, serverToClient = true },
}
