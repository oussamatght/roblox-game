--!strict
return {
	schema = {
		maxLevel = "number",
		baseXp = "number",
		growth = "number",
		creditsPerLevel = "number",
		tokensEvery = "number",
		veteranLevel = "number",
		startingCredits = "number",
	},
	data = {
		maxLevel = 60,
		baseXp = 120, -- xp needed 1 -> 2
		growth = 1.12, -- per-level multiplier
		creditsPerLevel = 60,
		tokensEvery = 5, -- 1 token every N levels
		veteranLevel = 30,
		startingCredits = 250,
	},
}
