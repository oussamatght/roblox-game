--!strict
-- slot: optic | muzzle | under | mag | light. mods multiply the weapon's stat of the same name (1 = unchanged).
return {
	schema = {
		_each = { nameKey = "string", slot = "string", price = "number", level = "number", mods = "table" },
	},
	data = {
		RED_DOT = {
			nameKey = "att.reddot",
			slot = "optic",
			price = 150,
			level = 3,
			mods = { adsFov = 0.9, adsTime = 1.0 },
		},
		HOLO = {
			nameKey = "att.holo",
			slot = "optic",
			price = 320,
			level = 8,
			mods = { adsFov = 0.85, adsTime = 1.05 },
		},
		SCOPE4 = {
			nameKey = "att.scope4",
			slot = "optic",
			price = 700,
			level = 14,
			mods = { adsFov = 0.4, adsTime = 1.25, moveSpeed = 0.97 },
		},
		THERMAL = {
			nameKey = "att.thermal",
			slot = "optic",
			price = 2400,
			level = 30,
			mods = { adsFov = 0.45, adsTime = 1.3, thermal = 1 },
		},
		SUPPRESSOR = {
			nameKey = "att.suppressor",
			slot = "muzzle",
			price = 450,
			level = 6,
			mods = { noise = 0.25, damage = 0.92, range = 0.95, flash = 0.1 },
		},
		COMPENSATOR = {
			nameKey = "att.compensator",
			slot = "muzzle",
			price = 380,
			level = 6,
			mods = { recoilPitch = 0.8, recoilYaw = 0.85, noise = 1.1 },
		},
		GRIP = {
			nameKey = "att.grip",
			slot = "under",
			price = 260,
			level = 5,
			mods = { recoilYaw = 0.8, adsTime = 1.08 },
		},
		LASER = {
			nameKey = "att.laser",
			slot = "under",
			price = 220,
			level = 5,
			mods = { spread = 0.8, noise = 1.0 },
		},
		EXT_MAG = {
			nameKey = "att.extmag",
			slot = "mag",
			price = 340,
			level = 7,
			mods = { mag = 1.4, reload = 1.15, moveSpeed = 0.98 },
		},
		FLASHLIGHT = {
			nameKey = "att.flashlight",
			slot = "light",
			price = 120,
			level = 2,
			mods = { light = 1, noise = 1 },
		},
	},
}
