--!strict
-- H6: graphics presets. They change only what this machine draws; the authored look of the game is "high".
return {
	schema = { order = "table", presets = "table", auto = "table" },
	data = {
		order = { "auto", "low", "medium", "high", "ultra" },
		-- shadowLights = how many lamps near the camera throw shadows; particles = share of rain, smoke, sparks
		presets = {
			low = {
				sunShadows = true, -- without it the moon would shine through roofs into dark rooms
				shadowLights = 1,
				particles = 0.3,
				bloom = 0,
				rays = false,
				clouds = false,
				depth = 0,
				specular = 0.4,
			},
			medium = {
				sunShadows = true,
				shadowLights = 4,
				particles = 0.6,
				bloom = 0.7,
				rays = false,
				clouds = true,
				depth = 0,
				specular = 0.8,
			},
			high = {
				sunShadows = true,
				shadowLights = 12,
				particles = 1,
				bloom = 1,
				rays = true,
				clouds = true,
				depth = 0,
				specular = 1,
			},
			ultra = {
				sunShadows = true,
				shadowLights = 24,
				particles = 1.35,
				bloom = 1.1,
				rays = true,
				clouds = true,
				depth = 0.12, -- far blur
				specular = 1,
			},
		},
		auto = {
			-- Roblox's own quality slider (1-10) picks the preset; "Automatic" starts from the device
			mediumFrom = 4,
			highFrom = 8,
			desktop = "high",
			phone = "medium",
			-- and steps down when the picture stays slow
			slowFps = 32,
			seconds = 10,
			settle = 25, -- the first seconds after joining do not count
		},
		lights = { every = 0.5, range = 160 }, -- seconds between two looks at the lamps, studs
		depth = { focus = 45, radius = 60 },
	},
}
