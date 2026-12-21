--!strict
-- Phase E20: the Proving Ground. One arena far outside the quarantine wall that is rebuilt in the look of the chosen
-- world: waves of its infected, its two mini-bosses, then its final boss (which completes the world). It is how the
-- worlds without an open map are played. One trial at a time per server; everyone may join it.
return {
	schema = {
		origin = "table",
		size = "number",
		wall = "number",
		cover = "table",
		props = "number",
		waves = "table",
		perPlayer = "number",
		maxAlive = "number",
		spawnEvery = "number",
		breather = "number",
		stageTimeout = "number",
		returnAfter = "number",
		reward = "table",
	},
	data = {
		origin = { 9000, 300, 9000 },
		size = 230,
		wall = 26,
		cover = { count = 12, min = 34, max = 88 }, -- blocks to hide behind, between these distances of the centre
		props = 26,
		waves = { 8, 11, 14 }, -- infected per wave for one player
		perPlayer = 0.5, -- + this share for every other player
		maxAlive = 18,
		spawnEvery = 0.7,
		breather = 5,
		stageTimeout = 300, -- a stage that lasts longer than this fails the trial
		returnAfter = 12,
		reward = { credits = 400, perWorld = 60, xp = 300, xpPerWorld = 50 },
	},
}
