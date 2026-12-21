--!strict
-- Phase E8: rules shared by every mission. Failure conditions, time limits, replay and retry, escort NPCs.
-- Per-mission overrides live in Config/Missions (timeLimit = seconds, 0 = none).
return {
	schema = {
		timeLimits = "table",
		wipeFails = "boolean",
		wipeGrace = "number",
		wipeReturnSeconds = "number",
		checkpoints = "boolean",
		siege = "table",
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
		-- E41 (owner: "when I die or the team dies the mission must not fail, just return and finish where we
		-- stopped"): a wipe no longer fails the run. It waits at the same objective; its clock stops while everyone is
		-- down, and each wipe adds `wipeReturnSeconds` for the walk back from the respawn point.
		wipeFails = false,
		wipeGrace = 4, -- seconds every squad member must stay dead/downed to count as a wipe
		wipeReturnSeconds = 180,
		-- the objective reached is saved per player; a run that still ends (time, leaving the game) restarts there
		checkpoints = true,
		-- E42 defend / restore waves (owner: "the monsters stop in the hangar, they don't attack what I defend"): wave
		-- zombies march on the point (never spawned on a roof or inside a building) and hit it; while they are at the
		-- point the timer stops (`contestHold` s after the last hit) until the squad clears them. Inside the Fort (a safe
		-- zone) wave zombies can still be shot; players there stay protected as everywhere in the Fort.
		siege = {
			radius = 9,
			contestHold = 1.5,
			noticeEvery = 10,
			spawnMin = 45,
			spawnMax = 70,
			maxStep = 5,
			maxWaves = 2, -- at most this many waves' worth of wave zombies alive at once
		},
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
