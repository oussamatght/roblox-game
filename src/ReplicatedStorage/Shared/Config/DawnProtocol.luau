--!strict
-- Dawn Protocol (post-game skeleton): endless escalating waves at Lakeside Dam (Zone G), started from the dam's
-- control house beacon by a squad with at least one ending unlocked. Extract any time to bank the payout.
-- weeklyRaid modifiers rotate by UTC week; endings flavour the briefing (dominant server-wide ending).
return {
	schema = {
		waveSeconds = "number",
		baseSize = "number",
		sizePerWave = "number",
		maxWaveSize = "number",
		eliteEvery = "number",
		elites = "table",
		roster = "table",
		bossWave = "number",
		boss = "string",
		creditsPerWave = "number",
		xpPerWave = "number",
		tokensEvery = "number",
		wipePayout = "number",
		spawnRadius = "table",
		modifiers = "table",
	},
	data = {
		waveSeconds = 35,
		baseSize = 6,
		sizePerWave = 2,
		maxWaveSize = 22,
		eliteEvery = 4,
		elites = { "Juggernaut", "Conductor", "Stalker", "Mimic" },
		roster = {
			"Walker",
			"Runner",
			"Crawler",
			"Brute",
			"Toxic",
			"Spitter",
			"Leaper",
			"Bloater",
			"Screamer",
			"Armored",
		},
		bossWave = 10,
		boss = "Tidecaller",
		creditsPerWave = 220,
		xpPerWave = 160,
		tokensEvery = 5,
		wipePayout = 0.5, -- fraction paid if the whole squad goes down
		spawnRadius = { 40, 80 },
		modifiers = {
			{ id = "elites", locKey = "dawn.mod.elites", eliteEvery = 2 },
			{ id = "swarm", locKey = "dawn.mod.swarm", sizeMult = 1.5 },
			{ id = "fog", locKey = "dawn.mod.fog", weather = "ToxicFog" },
			{ id = "night", locKey = "dawn.mod.night", night = true },
		},
	},
}
