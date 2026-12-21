--!strict
return {
	schema = {
		minSeconds = "number",
		maxSeconds = "number",
		states = { _each = { weight = "number", noiseMask = "number", fog = "number", rain = "number" } },
	},
	data = {
		minSeconds = 240,
		maxSeconds = 540,
		states = {
			Clear = { weight = 5, noiseMask = 0, fog = 0.1, rain = 0 },
			Rain = { weight = 2, noiseMask = 0.25, fog = 0.3, rain = 1 },
			Fog = { weight = 2, noiseMask = 0, fog = 0.75, rain = 0 },
			Storm = { weight = 1, noiseMask = 0.4, fog = 0.5, rain = 2 },
			ToxicFog = { weight = 0, noiseMask = 0.1, fog = 0.85, rain = 0 }, -- event-only (EventService)
		},
	},
}
