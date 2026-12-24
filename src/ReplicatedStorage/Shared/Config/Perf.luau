--!strict
-- Performance budgets (from the master prompt) checked at runtime by PerfService and in specs.
return {
	schema = {
		activeZombies = "number",
		vehicleParts = "number",
		zombieParts = "number",
		viewmodelParts = "number",
		propParts = "number",
		heartbeatMs = "number",
		sampleSeconds = "number",
		worldPartWarn = "number",
		animLod = "table",
		rangeActiveRadius = "number",
	},
	data = {
		activeZombies = 30,
		vehicleParts = 400,
		zombieParts = 60,
		viewmodelParts = 150,
		propParts = 40,
		heartbeatMs = 22, -- warn when the server's average frame exceeds this
		sampleSeconds = 10,
		worldPartWarn = 60000,
		-- Phase E12 perf pass (measured with LibMP: 31 walkers cost ~2.2 ms/frame of client posing before LOD)
		-- zombie limb posing: every frame up to `near` studs, every `midEvery` frames to `mid`, every `farEvery`
		-- frames to `far`; beyond `far` zombies are not posed (the old fixed ANIM_RANGE)
		animLod = {
			near = 32,
			mid = 70,
			far = 90,
			midEvery = 2,
			farEvery = 3,
			-- E60 crowds: at most `full` bodies every frame; out of the picture every `unseen` frames (bosses more often)
			full = 14,
			crowd = 30, -- more than this many close by: the rear ones move every `farEvery` frames
			unseen = 10,
			unseenBoss = 2,
			size = 5, -- studs around a body (scale 1) that count as the body
			margin = 25, -- studs beyond `far` that are still watched between two looks
			tick = 0.25, -- seconds between two looks at who is close
			shadow = { count = 16, range = 55 }, -- only the closest bodies cast a shadow
		},
		-- firing-range targets only move while a player is this close to the Range (they replicated every frame)
		rangeActiveRadius = 80, -- the Fort spawn is ~120 studs away, so idle players at the Fort do not wake it
	},
}
