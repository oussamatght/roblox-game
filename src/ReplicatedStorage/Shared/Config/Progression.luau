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
		-- E39 (mission bot): the cap was 60 while world 17-18 missions ask for levels 61-65 (world gates go to 69), so
		-- the campaign could not be finished; and at x1.12 the late worlds needed ~1M XP more than the main missions
		-- give. Now 70 and x1.09: the main missions alone reach each world's level; kills and side missions are extra.
		maxLevel = 70,
		baseXp = 120, -- xp needed 1 -> 2
		growth = 1.09, -- per-level multiplier
		creditsPerLevel = 60,
		tokensEvery = 5, -- 1 token every N levels
		veteranLevel = 30,
		startingCredits = 250,
	},
}
