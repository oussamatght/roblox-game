--!strict
-- Phase E19: first-person animation clips (Logic/VMAnim evaluates them, ViewmodelController plays them).
-- A clip is a list of keys; t runs 0..1 over the clip (reloads are stretched to the weapon's reload / reloadEmpty
-- time, other clips use `seconds`). Values ease between keys; a field missing from a key counts as zero.
--   pos  = gun offset in its own frame (studs): +x right, +y up, +z back toward the eye
--   rot  = gun rotation (degrees): pitch (+ muzzle up), yaw (+ muzzle left), roll (+ top to the left)
--   arm  = support (left) arm swing at the shoulder (degrees): down (+ hand drops toward the belt), in, roll
--   apos = support arm slide (studs, gun frame): a pump stroke pulls it back (+z)
--   mag  = 1 while a fresh magazine (or shell) shows in the support hand
-- Melee weapons have one hand, so arm / apos / mag do nothing for them.
local rifleReload = {
	{ t = 0 },
	{ t = 0.12, pos = { 0.05, -0.12, 0.05 }, rot = { -8, 12, -28 } },
	{ t = 0.26, pos = { 0.05, -0.14, 0.05 }, rot = { -10, 14, -30 }, arm = { 62, 0, 0 } },
	{ t = 0.42, pos = { 0.05, -0.14, 0.05 }, rot = { -10, 14, -30 }, arm = { 64, 0, 0 }, mag = 1 },
	{ t = 0.58, pos = { 0.04, -0.1, 0.04 }, rot = { -6, 10, -26 }, arm = { 10, 0, 0 }, mag = 1 },
	{ t = 0.66, pos = { 0.04, -0.05, 0.04 }, rot = { -4, 10, -24 }, arm = { 6, 0, 0 } },
	{ t = 0.82, pos = { 0.02, -0.04, 0.02 }, rot = { -3, 5, -12 } },
	{ t = 1 },
}

-- empty: the same, then a pull on the charging handle
local rifleEmpty = {
	{ t = 0 },
	{ t = 0.1, pos = { 0.05, -0.12, 0.05 }, rot = { -8, 12, -28 } },
	{ t = 0.22, pos = { 0.05, -0.14, 0.05 }, rot = { -10, 14, -30 }, arm = { 62, 0, 0 } },
	{ t = 0.36, pos = { 0.05, -0.14, 0.05 }, rot = { -10, 14, -30 }, arm = { 64, 0, 0 }, mag = 1 },
	{ t = 0.5, pos = { 0.04, -0.1, 0.04 }, rot = { -6, 10, -26 }, arm = { 10, 0, 0 }, mag = 1 },
	{ t = 0.57, pos = { 0.04, -0.05, 0.04 }, rot = { -4, 10, -24 }, arm = { 6, 0, 0 } },
	{ t = 0.7, pos = { 0.06, 0, 0.02 }, rot = { 4, 24, -12 }, arm = { -8, 18, 0 } },
	{ t = 0.78, pos = { 0.06, 0, 0.1 }, rot = { 4, 26, -12 }, arm = { -8, 18, 0 }, apos = { 0, 0, 0.18 } },
	{ t = 0.84, pos = { 0.05, 0.01, -0.02 }, rot = { 2, 20, -10 }, arm = { -6, 14, 0 } },
	{ t = 1 },
}

local pistolReload = {
	{ t = 0 },
	{ t = 0.12, pos = { -0.05, -0.08, 0.05 }, rot = { 12, -10, 25 } },
	{ t = 0.3, pos = { -0.05, -0.1, 0.05 }, rot = { 14, -10, 28 }, arm = { 50, 0, 0 } },
	{ t = 0.46, pos = { -0.05, -0.1, 0.05 }, rot = { 14, -10, 28 }, arm = { 52, 0, 0 }, mag = 1 },
	{ t = 0.62, pos = { -0.04, -0.07, 0.04 }, rot = { 10, -8, 22 }, arm = { 6, 0, 0 }, mag = 1 },
	{ t = 0.7, pos = { -0.04, -0.02, 0.04 }, rot = { 8, -6, 18 }, arm = { 4, 0, 0 } },
	{ t = 1 },
}

local pistolEmpty = {
	{ t = 0 },
	{ t = 0.1, pos = { -0.05, -0.08, 0.05 }, rot = { 12, -10, 25 } },
	{ t = 0.26, pos = { -0.05, -0.1, 0.05 }, rot = { 14, -10, 28 }, arm = { 50, 0, 0 } },
	{ t = 0.4, pos = { -0.05, -0.1, 0.05 }, rot = { 14, -10, 28 }, arm = { 52, 0, 0 }, mag = 1 },
	{ t = 0.54, pos = { -0.04, -0.07, 0.04 }, rot = { 10, -8, 22 }, arm = { 6, 0, 0 }, mag = 1 },
	{ t = 0.6, pos = { -0.04, -0.02, 0.04 }, rot = { 8, -6, 18 }, arm = { 4, 0, 0 } },
	-- slide racked: the gun pushed forward against the support hand
	{ t = 0.74, pos = { 0, 0.04, 0.02 }, rot = { 18, 0, 8 }, arm = { -6, 6, 0 } },
	{ t = 0.8, pos = { 0, 0.04, -0.06 }, rot = { 14, 0, 6 }, arm = { -6, 6, 0 }, apos = { 0, 0, 0.12 } },
	{ t = 1 },
}

-- shell by shell into the loading port (gun rolled to show it), four shells; the empty version ends on a pump
local function shellLoop(pumpAtEnd: boolean): { any }
	local keys: { any } = { { t = 0 }, { t = 0.08, pos = { 0, -0.1, 0.05 }, rot = { 6, 8, 38 } } }
	local span = if pumpAtEnd then 0.72 else 0.84
	for i = 0, 3 do
		local s = 0.1 + i * span / 4
		local w = span / 4
		table.insert(
			keys,
			{ t = s + w * 0.35, pos = { 0, -0.1, 0.05 }, rot = { 6, 8, 38 }, arm = { 34, 0, 0 }, mag = 1 }
		)
		table.insert(
			keys,
			{ t = s + w * 0.7, pos = { 0, -0.12, 0.05 }, rot = { 6, 8, 40 }, arm = { 4, 0, 0 }, mag = 1 }
		)
		table.insert(
			keys,
			{ t = s + w * 0.85, pos = { 0, -0.09, 0.05 }, rot = { 6, 8, 37 }, arm = { 6, 0, 0 } }
		)
	end
	if pumpAtEnd then
		table.insert(keys, { t = 0.88, pos = { 0, -0.02, 0.03 }, rot = { 4, 2, 6 } })
		table.insert(keys, { t = 0.93, pos = { 0, -0.02, 0.06 }, rot = { 5, 2, 6 }, apos = { 0, 0, 0.22 } })
	end
	table.insert(keys, { t = 1 })
	return keys
end

-- bolt open, magazine swap, bolt closed
local sniperReload = {
	{ t = 0 },
	{ t = 0.1, pos = { 0.04, 0, 0.04 }, rot = { 4, 10, -34 } },
	{ t = 0.18, pos = { 0.04, 0, 0.1 }, rot = { 4, 10, -34 } },
	{ t = 0.32, pos = { 0.05, -0.12, 0.08 }, rot = { -8, 12, -30 }, arm = { 62, 0, 0 } },
	{ t = 0.46, pos = { 0.05, -0.12, 0.08 }, rot = { -8, 12, -30 }, arm = { 64, 0, 0 }, mag = 1 },
	{ t = 0.62, pos = { 0.04, -0.08, 0.06 }, rot = { -6, 10, -28 }, arm = { 10, 0, 0 }, mag = 1 },
	{ t = 0.7, pos = { 0.04, -0.03, 0.06 }, rot = { -4, 10, -26 }, arm = { 6, 0, 0 } },
	{ t = 0.82, pos = { 0.04, 0, 0.1 }, rot = { 4, 10, -34 } },
	{ t = 0.9, pos = { 0.03, 0, 0.02 }, rot = { 2, 6, -14 } },
	{ t = 1 },
}

local data = {
	-- per weapon category: which clip set to use (categories not listed use "rifle")
	sets = { pistol = "pistol", shotgun = "shotgun", sniper = "sniper", melee = "melee" },
	clips = {
		rifle = {
			equip = {
				seconds = 0.55,
				keys = {
					{ t = 0, pos = { 0.25, -0.9, 0.3 }, rot = { -55, -20, 35 } },
					{ t = 0.62, pos = { 0, 0.03, 0 }, rot = { 4, 0, -3 } },
					{ t = 1 },
				},
			},
			reload = { keys = rifleReload, beats = { { 0.6, 1 } }, drop = true },
			reloadEmpty = { keys = rifleEmpty, beats = { { 0.52, 1 }, { 0.82, 0.8 } }, drop = true },
			inspect = {
				seconds = 2.6,
				keys = {
					{ t = 0 },
					{ t = 0.25, pos = { -0.2, 0.1, 0.2 }, rot = { 10, 70, 30 } },
					{ t = 0.45, pos = { -0.2, 0.1, 0.2 }, rot = { 12, 72, 32 } },
					{ t = 0.7, pos = { 0, 0.05, 0.1 }, rot = { -20, -25, -60 } },
					{ t = 0.85, pos = { 0, 0.05, 0.1 }, rot = { -18, -24, -58 } },
					{ t = 1 },
				},
			},
		},
		pistol = {
			equip = {
				seconds = 0.4,
				keys = {
					{ t = 0, pos = { 0.1, -0.7, 0.2 }, rot = { -70, 0, -40 } },
					{ t = 0.65, pos = { 0, 0.02, 0 }, rot = { 5, 0, 2 } },
					{ t = 1 },
				},
			},
			reload = { keys = pistolReload, beats = { { 0.64, 0.8 } }, drop = true },
			reloadEmpty = { keys = pistolEmpty, beats = { { 0.56, 0.8 }, { 0.82, 0.7 } }, drop = true },
			inspect = {
				seconds = 2.2,
				keys = {
					{ t = 0 },
					{ t = 0.3, pos = { -0.1, 0.05, 0.1 }, rot = { 10, 60, 40 } },
					{ t = 0.5, pos = { -0.1, 0.05, 0.1 }, rot = { 10, 62, 42 } },
					{ t = 0.75, pos = { 0, 0, 0.05 }, rot = { -10, -30, -50 } },
					{ t = 1 },
				},
			},
		},
		shotgun = {
			equip = {
				seconds = 0.7,
				keys = {
					{ t = 0, pos = { 0.25, -0.9, 0.3 }, rot = { -55, -20, 35 } },
					{ t = 0.5, pos = { 0, 0.03, 0 }, rot = { 4, 0, -3 } },
					{ t = 0.7, pos = { 0, 0, 0.05 }, apos = { 0, 0, 0.2 } },
					{ t = 0.82, pos = { 0, 0, -0.02 } },
					{ t = 1 },
				},
			},
			reload = {
				keys = shellLoop(false),
				beats = { { 0.25, 0.4 }, { 0.46, 0.4 }, { 0.67, 0.4 }, { 0.88, 0.4 } },
			},
			reloadEmpty = {
				keys = shellLoop(true),
				beats = { { 0.23, 0.4 }, { 0.41, 0.4 }, { 0.59, 0.4 }, { 0.77, 0.4 }, { 0.94, 0.9 } },
			},
			inspect = {
				seconds = 2.6,
				keys = {
					{ t = 0 },
					{ t = 0.25, pos = { -0.2, 0.1, 0.2 }, rot = { 10, 70, 30 } },
					{ t = 0.5, pos = { -0.2, 0.1, 0.2 }, rot = { 12, 72, 32 } },
					{ t = 0.75, pos = { 0, 0.05, 0.1 }, rot = { -20, -25, -60 } },
					{ t = 1 },
				},
			},
			-- pump-action shotguns rack after every shot
			fire = {
				seconds = 0.5,
				delay = 0.1,
				beats = { { 0.42, 0.5 }, { 0.75, 0.6 } },
				keys = {
					{ t = 0 },
					{ t = 0.4, pos = { 0, 0, 0.04 }, rot = { 4, 0, 2 }, apos = { 0, 0, 0.22 } },
					{ t = 0.75, pos = { 0, 0, -0.01 } },
					{ t = 1 },
				},
			},
		},
		sniper = {
			equip = {
				seconds = 0.65,
				keys = {
					{ t = 0, pos = { 0.25, -0.9, 0.3 }, rot = { -55, -20, 35 } },
					{ t = 0.62, pos = { 0, 0.03, 0 }, rot = { 4, 0, -3 } },
					{ t = 1 },
				},
			},
			reload = {
				keys = sniperReload,
				beats = { { 0.18, 0.5 }, { 0.64, 1 }, { 0.88, 0.8 } },
				drop = true,
			},
			reloadEmpty = {
				keys = sniperReload,
				beats = { { 0.18, 0.5 }, { 0.64, 1 }, { 0.88, 0.8 } },
				drop = true,
			},
			inspect = {
				seconds = 2.6,
				keys = {
					{ t = 0 },
					{ t = 0.25, pos = { -0.2, 0.1, 0.2 }, rot = { 10, 60, 25 } },
					{ t = 0.5, pos = { -0.2, 0.1, 0.2 }, rot = { 12, 62, 27 } },
					{ t = 0.75, pos = { 0, 0.05, 0.1 }, rot = { -15, -20, -45 } },
					{ t = 1 },
				},
			},
			-- bolt-action rifles work the bolt after every shot
			fire = {
				seconds = 0.75,
				delay = 0.15,
				beats = { { 0.45, 0.4 }, { 0.72, 0.6 } },
				keys = {
					{ t = 0 },
					{ t = 0.2, pos = { 0.04, 0, 0.04 }, rot = { 4, 8, -25 } },
					{ t = 0.45, pos = { 0.04, 0, 0.1 }, rot = { 4, 8, -26 } },
					{ t = 0.7, pos = { 0.02, 0, 0.01 }, rot = { 2, 4, -12 } },
					{ t = 1 },
				},
			},
		},
		melee = {
			-- the knife flips once in the hand
			equip = {
				seconds = 0.6,
				keys = {
					{ t = 0, pos = { 0.1, -0.8, 0.1 }, rot = { -40, 0, -360 } },
					{ t = 0.7, pos = { 0, 0.02, 0 }, rot = { 5, 0, 10 } },
					{ t = 1 },
				},
			},
			inspect = {
				seconds = 2.0,
				keys = {
					{ t = 0 },
					{ t = 0.3, pos = { -0.1, 0.15, 0 }, rot = { 20, 40, 0 } },
					{ t = 0.6, pos = { -0.1, 0.15, 0 }, rot = { 20, 40, -360 } },
					{ t = 0.8, pos = { -0.1, 0.15, 0 }, rot = { 20, 40, -360 } },
					{ t = 1, rot = { 0, 0, -360 } },
				},
			},
			-- attacks cycle: slash right-to-left, slash left-to-right, stab
			attacks = {
				{
					keys = {
						{ t = 0 },
						{ t = 0.25, pos = { 0.25, 0.15, 0.1 }, rot = { 10, -35, 50 } },
						{ t = 0.5, pos = { -0.45, -0.15, -0.3 }, rot = { -20, 40, -60 } },
						{ t = 1 },
					},
				},
				{
					keys = {
						{ t = 0 },
						{ t = 0.25, pos = { -0.15, 0.15, 0 }, rot = { 10, 30, -40 } },
						{ t = 0.5, pos = { 0.35, -0.1, -0.3 }, rot = { -15, -40, 50 } },
						{ t = 1 },
					},
				},
				{
					keys = {
						{ t = 0 },
						{ t = 0.3, pos = { 0, 0.05, 0.25 }, rot = { -5, 0, 0 } },
						{ t = 0.5, pos = { -0.05, 0.02, -0.7 }, rot = { 0, 5, 0 } },
						{ t = 1 },
					},
				},
			},
		},
	},
	-- sprint carry per set: rifles angled down and across the chest, pistols tucked low, the knife raised
	sprint = {
		rifle = { pos = { -0.05, -0.15, 0.08 }, rot = { -22, 40, -18 } },
		pistol = { pos = { 0, -0.32, 0.12 }, rot = { -38, 12, 4 } },
		shotgun = { pos = { -0.05, -0.15, 0.08 }, rot = { -22, 40, -18 } },
		sniper = { pos = { -0.05, -0.18, 0.1 }, rot = { -25, 42, -20 } },
		melee = { pos = { 0, 0.04, 0.05 }, rot = { 22, 0, 0 } },
	},
	sprintBlend = 8, -- how fast the sprint carry blends in / out (per second)
	sprintBob = 1.8, -- walk bob multiplier while sprinting
	-- which guns use the `fire` clip: pump shotguns and bolt-action snipers, by fire rate
	actions = { pumpRpm = 110, boltRpm = 75, minGap = 0.05 },
	-- melee attack timing: a clip lasts this fraction of the swing interval, within limits; the combo resets after
	melee = { fraction = 0.9, min = 0.35, max = 0.7, comboReset = 1.2 },
	-- fire actions play weaker while aiming down sights
	adsWeight = 0.45,
	-- E53: shell-by-shell loading (Logic/VMAnim.shells builds the clip for the number of shells missing)
	shells = {
		pos = { -0.02, -0.06, 0.05 },
		rot = { 9, 10, 40 },
		push = { -0.02, -0.04, 0.04 },
		pushRot = { 11, 10, 42 },
		down = { 38, 0, 0 },
		up = { 7, 6, 0 },
		rack = { 0, -0.02, 0.05 },
		rackRot = { 5, 2, 6 },
		stroke = { 0, 0, 0.22 },
		beat = 0.4,
	},
	-- E53: small motions of the held gun (Logic/GunFeel). Studs and degrees; `aimed` = share left behind the sights
	feel = {
		raise = { dip = 0.05, back = 0.04, roll = -7 },
		breath = { rate = 1.5, rise = 0.006, side = 0.004, pitch = 0.45, aimed = 0.18 },
		walk = { side = 0.026, rise = 0.016, pitch = 0.5, yaw = 0.7, roll = 1.6, aimed = 0.14 },
		drag = {
			side = 0.035,
			back = 0.03,
			roll = 4.5,
			fall = 0.0032,
			fallMax = 0.1,
			fallPitch = 0.12,
			aimed = 0.25,
		},
		runSpeed = 22, -- studs/s that count as a full run
		follow = 8, -- how fast the gun follows the body
		land = 0.012, -- push down per stud/s of a landing
		beat = 0.55, -- push of a seated magazine or a closing bolt
		viewRoll = 0.05, -- share of the gun's roll in a clip that the head follows
		drop = { at = 0.24, speed = 3, seconds = 3 }, -- the empty magazine falls out of the gun
	},
	-- the fresh magazine / shell shown in the support hand
	props = {
		magColor = { 40, 42, 46 },
		-- world-size studs, scaled with the gun to its first-person size
		magFallback = { 0.3, 1.0, 0.42 }, -- when the gun has no procedural Magazine part
		shell = { 0.3, 0.3, 0.7 },
		shellColor = { 170, 30, 30 },
		handDrop = 0.25, -- how far under the hand the magazine hangs (world studs, scaled with the gun)
	},
}

return {
	schema = {
		sets = "table",
		clips = "table",
		sprint = "table",
		sprintBlend = "number",
		sprintBob = "number",
		actions = "table",
		melee = "table",
		adsWeight = "number",
		props = "table",
		feel = "table",
		shells = "table",
	},
	data = data,
}
