--!strict
-- Phase E8: rules shared by every mission. Failure conditions, time limits, replay and retry, escort NPCs.
-- Per-mission overrides live in Config/Missions (timeLimit = seconds, 0 = none).
return {
	schema = {
		timeLimits = "table",
		wipeFails = "boolean",
		wipeGrace = "number",
		retryDelay = "number",
		replay = "table",
		escort = "table",
		npcs = "table",
		failReasons = "table",
	},
	data = {
		-- default time limit by mission type (seconds, 0 = none); timed objectives (defend/restore) have their own clock
		timeLimits = {
			clear = 1200,
			retrieve = 1200,
			investigate = 0,
			defend = 0,
			restore = 0,
			rescue = 1200,
			escort = 1200,
			extract = 900,
			bosshunt = 1800,
		},
		wipeFails = true, -- the whole squad dead or downed fails the run (solo: dying fails it)
		wipeGrace = 4, -- seconds every squad member must stay dead/downed before the run fails
		retryDelay = 5, -- seconds after a failure before the same squad may start it again
		-- side missions can be replayed after a cooldown for reduced rewards; main missions are played once
		replay = { cooldown = 600, credits = 0.5, xp = 0.5, tokens = 0, rep = 0 },
		escort = {
			followDistance = 7, -- stops this close to the squad member it follows
			catchUp = 70, -- further than this from everyone: the NPC rejoins the nearest squad member
			stuckTime = 6, -- seconds without progress before it rejoins
			zombieRange = 7, -- zombies this close hurt the NPC (they mostly fight the squad, so keep it generous)
			zombieDps = 12,
			lure = 40, -- zombies within this range are drawn to the NPC
			lureEvery = 3,
			arriveRadius = 40,
			hurtLine = 0.5, -- says its "hurt" line once below this health fraction
		},
		-- NPCs that walk with the squad (objective kind "escort"); color is a Palette.Color name
		npcs = {
			kessler = { nameKey = "char.kessler", color = "White", hp = 350, speed = 13, lines = "kessler" },
			survivor = { nameKey = "npc.survivor", color = "Khaki", hp = 250, speed = 14, lines = "survivor" },
			medic = { nameKey = "npc.medic", color = "White", hp = 300, speed = 14, lines = "medic" },
			pilot = { nameKey = "char.tanaka", color = "Khaki", hp = 400, speed = 15, lines = "tanaka" },
		},
		failReasons = { "abandon", "left", "wipe", "time", "convoy", "escort" },
	},
	validate = function(d: any): { string }
		local errs = {}
		for id, n in d.npcs do
			if n.hp <= 0 or n.speed <= 0 then
				table.insert(errs, "npc " .. id .. ": hp and speed must be positive")
			end
		end
		if d.replay.cooldown < 0 then
			table.insert(errs, "replay.cooldown must be >= 0")
		end
		return errs
	end,
}
