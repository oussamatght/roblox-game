--!strict
-- Phase E48: Roblox built-in speech (AudioTextToSpeech) for every spoken line whose recording is missing, not uploaded
-- or still waiting for moderation (Config/Voices). No assets are uploaded. Voice ids are the engine's artificial
-- voices per language (create.roblox.com/docs/audio/objects, "List of artificial voices").
--   m / f    : { male id, female id } per language
--   cast     : speaker -> { sex, pitch (semitones), speed, radioFx }
--   keep     : generated lines kept in memory; ahead = film lines prepared before the film
-- The engine allows 1 + 6 x players lines a minute per server, so recordings are used first.
return {
	schema = {
		enabled = "boolean",
		languages = "table",
		cast = "table",
		narrator = "string",
		volume = "number",
		keep = "number",
		ahead = "number",
		charsPerSecond = "number",
		giveUp = "number",
	},
	data = {
		enabled = true,
		languages = {
			en = { m = "1", f = "2" },
			fr = { m = "401", f = "402" },
			ar = { m = "801", f = "802" },
		},
		narrator = "voss",
		cast = {
			voss = { sex = "f", pitch = -2.5, speed = 0.98 },
			kessler = { sex = "f", pitch = 0, speed = 1 },
			okafor = { sex = "f", pitch = -1.5, speed = 1.02 },
			tanaka = { sex = "f", pitch = 1.5, speed = 1.08 },
			signal = { sex = "f", pitch = -4, speed = 0.85 },
			anvil = { sex = "m", pitch = -4, speed = 1.1 },
			wrench = { sex = "m", pitch = -1, speed = 1.12 },
			halvorsen = { sex = "m", pitch = -3, speed = 0.92 },
			lena = { sex = "f", pitch = 2, speed = 0.9 },
			survivor = { sex = "m", pitch = 1, speed = 1.1 },
			ines = { sex = "f", pitch = -0.5, speed = 0.92 }, -- H2: the dispatcher of Greywood
			tomas = { sex = "m", pitch = -2, speed = 0.86 }, -- H8: the night porter
			jonas = { sex = "m", pitch = -0.5, speed = 0.94 }, -- H9: Echo Six
			cantor = { sex = "m", pitch = -7, speed = 0.8 }, -- H9: a voice from every horn
			medic = { sex = "f", pitch = 0.5, speed = 1.05 },
			-- the thing that talks at every horror gate
			devil = { sex = "m", pitch = -11, speed = 0.78 },
			queen = { sex = "f", pitch = -7, speed = 0.75 },
		},
		volume = 1.1,
		keep = 24,
		ahead = 6,
		charsPerSecond = 14,
		giveUp = 5, -- seconds to wait for a line before it stays subtitle-only
	},
}
