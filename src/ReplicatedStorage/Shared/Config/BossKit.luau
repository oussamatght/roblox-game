--!strict
-- Phase E25 "every boss unique": each boss's weak points and how to beat it (the hint shown when it appears).
--   weak  : glowing nodes on the body. at = offset from the boss's root in studs at scale 1 (x right, y up, -z forward;
--           multiplied by the boss's scale), radius = hit radius at scale 1, share = the node's hit points as a share
--           of the boss's max HP, effect = what breaking it does:
--             stagger (stunned for staggerSeconds), silence (no abilities for silenceSeconds), expose (the E20 weak
--             window), strip (armour x stripArmor), slow (walk speed x slowSpeed for the rest of the fight)
--   mult  : damage multiplier of a hit on a weak point (hitscan weapons: the server knows where the shot landed)
--   shield: damage taken anywhere else while any weak point is unbroken (the final boss's cores)
--   phaseLines: radio taunts on each phase change (loc keys boss.phase.<id>.<n>)
-- All numbers are fictional game balance.
local DEFAULT_MULT = 2

local kits: { [string]: any } = {
	Abomination = {
		weak = {
			{
				name = "sac",
				at = { 0, 0.5, 1 },
				radius = 0.9,
				share = 0.08,
				effect = "expose",
				color = { 255, 140, 60 },
			},
			{
				name = "belly",
				at = { 0, -0.3, -0.9 },
				radius = 0.7,
				share = 0.06,
				effect = "stagger",
				color = { 255, 90, 60 },
			},
		},
	},
	IronJuggernaut = {
		weak = {
			{
				name = "ventL",
				at = { -0.6, 1, 0.9 },
				radius = 0.6,
				share = 0.06,
				effect = "strip",
				color = { 255, 120, 40 },
			},
			{
				name = "ventR",
				at = { 0.6, 1, 0.9 },
				radius = 0.6,
				share = 0.06,
				effect = "strip",
				color = { 255, 120, 40 },
			},
		},
	},
	TheStalker = {
		weak = {
			{
				name = "eyes",
				at = { 0, 2.3, -0.5 },
				radius = 0.6,
				share = 0.07,
				effect = "stagger",
				color = { 255, 230, 120 },
			},
		},
	},
	TheScreamer = {
		weak = {
			{
				name = "throat",
				at = { 0, 1.7, -0.6 },
				radius = 0.6,
				share = 0.08,
				effect = "silence",
				color = { 240, 80, 200 },
			},
		},
	},
	FrozenBeast = {
		weak = {
			{
				name = "iceHeart",
				at = { 0, 0.5, -0.9 },
				radius = 0.8,
				share = 0.08,
				effect = "strip",
				color = { 120, 220, 255 },
			},
		},
	},
	Leviathan = {
		weak = {
			{
				name = "gillL",
				at = { -1, 0.6, 0 },
				radius = 0.7,
				share = 0.06,
				effect = "stagger",
				color = { 90, 255, 200 },
			},
			{
				name = "gillR",
				at = { 1, 0.6, 0 },
				radius = 0.7,
				share = 0.06,
				effect = "stagger",
				color = { 90, 255, 200 },
			},
		},
	},
	Prototype = {
		weak = {
			{
				name = "core",
				at = { 0, 0.6, 0.7 },
				radius = 0.6,
				share = 0.08,
				effect = "expose",
				color = { 120, 200, 255 },
			},
		},
	},
	Tidecaller = {
		weak = {
			{
				name = "crest",
				at = { 0, 2.4, 0 },
				radius = 0.7,
				share = 0.08,
				effect = "stagger",
				color = { 80, 200, 255 },
			},
		},
	},
	GeneralIronclad = {
		weak = {
			{
				name = "radio",
				at = { 0, 0.9, 0.9 },
				radius = 0.7,
				share = 0.07,
				effect = "silence",
				color = { 255, 60, 60 },
			},
			{
				name = "plateLock",
				at = { 0, 0.4, -0.85 },
				radius = 0.6,
				share = 0.06,
				effect = "strip",
				color = { 255, 170, 60 },
			},
		},
	},
	Meltdown = {
		weak = {
			{
				name = "coolantL",
				at = { -0.8, 0.8, 0.8 },
				radius = 0.6,
				share = 0.06,
				effect = "slow",
				color = { 140, 255, 90 },
			},
			{
				name = "coolantR",
				at = { 0.8, 0.8, 0.8 },
				radius = 0.6,
				share = 0.06,
				effect = "slow",
				color = { 140, 255, 90 },
			},
		},
	},
	TunnelMaw = {
		weak = {
			{
				name = "maw",
				at = { 0, 0.5, -1.3 },
				radius = 1,
				share = 0.08,
				effect = "expose",
				color = { 255, 80, 80 },
			},
		},
	},
	QuarryColossus = {
		weak = {
			{
				name = "kneeL",
				at = { -0.6, -1.6, -0.3 },
				radius = 0.6,
				share = 0.06,
				effect = "slow",
				color = { 255, 150, 60 },
			},
			{
				name = "kneeR",
				at = { 0.6, -1.6, -0.3 },
				radius = 0.6,
				share = 0.06,
				effect = "slow",
				color = { 255, 150, 60 },
			},
		},
	},
	HollowReaper = {
		weak = {
			{
				name = "lantern",
				at = { 0.9, 0.6, -0.5 },
				radius = 0.6,
				share = 0.07,
				effect = "silence",
				color = { 120, 255, 160 },
			},
		},
	},
	PatientGenesis = {
		weak = {
			{
				name = "podL",
				at = { -0.7, 0.2, 0.8 },
				radius = 0.6,
				share = 0.05,
				effect = "strip",
				color = { 170, 255, 80 },
			},
			{
				name = "podR",
				at = { 0.7, 0.2, 0.8 },
				radius = 0.6,
				share = 0.05,
				effect = "strip",
				color = { 170, 255, 80 },
			},
			{
				name = "podTop",
				at = { 0, 1.4, 0.9 },
				radius = 0.6,
				share = 0.05,
				effect = "expose",
				color = { 170, 255, 80 },
			},
		},
	},
	StormTyrant = {
		weak = {
			{
				name = "wingL",
				at = { -1.1, 1.2, 0.6 },
				radius = 0.7,
				share = 0.06,
				effect = "slow",
				color = { 200, 220, 255 },
			},
			{
				name = "wingR",
				at = { 1.1, 1.2, 0.6 },
				radius = 0.7,
				share = 0.06,
				effect = "slow",
				color = { 200, 220, 255 },
			},
		},
	},
	TheDynamo = {
		weak = {
			{
				name = "coilL",
				at = { -0.9, 1.5, 0.2 },
				radius = 0.6,
				share = 0.06,
				effect = "silence",
				color = { 255, 240, 120 },
			},
			{
				name = "coilR",
				at = { 0.9, 1.5, 0.2 },
				radius = 0.6,
				share = 0.06,
				effect = "silence",
				color = { 255, 240, 120 },
			},
		},
	},
	WardenZero = {
		weak = {
			{
				name = "keys",
				at = { 0.7, -0.2, -0.4 },
				radius = 0.6,
				share = 0.07,
				effect = "strip",
				color = { 255, 210, 90 },
			},
			{
				name = "badge",
				at = { -0.4, 0.9, -0.75 },
				radius = 0.5,
				share = 0.06,
				effect = "stagger",
				color = { 255, 210, 90 },
			},
		},
	},
	AbyssalKing = {
		weak = {
			{
				name = "pearl",
				at = { 0, 2.6, 0 },
				radius = 0.7,
				share = 0.08,
				effect = "expose",
				color = { 120, 255, 255 },
			},
		},
	},
	Eclipse = {
		weak = {
			{
				name = "shadowCore",
				at = { 0, 0.6, -0.8 },
				radius = 0.7,
				share = 0.08,
				effect = "expose",
				color = { 190, 90, 255 },
			},
		},
	},
	TheOverseer = {
		weak = {
			{
				name = "sensor",
				at = { 0, 2.2, -0.7 },
				radius = 0.6,
				share = 0.07,
				effect = "silence",
				color = { 255, 60, 60 },
			},
			{
				name = "reactor",
				at = { 0, 0.7, 0.85 },
				radius = 0.6,
				share = 0.06,
				effect = "strip",
				color = { 255, 140, 40 },
			},
		},
	},
	-- the final boss: three cores shield it; break them to hurt it properly
	TheOrigin = {
		shield = 0.35,
		weak = {
			{
				name = "crown",
				at = { 0, 2.7, 0 },
				radius = 0.7,
				share = 0.07,
				effect = "stagger",
				color = { 255, 80, 60 },
			},
			{
				name = "heart",
				at = { 0, 0.6, -0.9 },
				radius = 0.8,
				share = 0.08,
				effect = "expose",
				color = { 255, 40, 80 },
			},
			{
				name = "spine",
				at = { 0, 0.9, 0.9 },
				radius = 0.7,
				share = 0.07,
				effect = "strip",
				color = { 255, 120, 40 },
			},
		},
		phaseLines = 5,
	},
}

for id, k in kits do
	k.mult = k.mult or DEFAULT_MULT
	k.hint = "boss.hint." .. id
end

local function validate(d: any): { string }
	local errs = {}
	local effects = { stagger = true, silence = true, expose = true, strip = true, slow = true }
	for id, k in d.kits do
		if #k.weak == 0 then
			table.insert(errs, "BossKit: " .. id .. " has no weak point")
		end
		for _, w in k.weak do
			if not effects[w.effect] then
				table.insert(errs, "BossKit: " .. id .. " unknown effect " .. tostring(w.effect))
			end
			if w.share <= 0 or w.share > 0.2 or w.radius <= 0 then
				table.insert(errs, "BossKit: " .. id .. " bad weak point " .. tostring(w.name))
			end
		end
	end
	return errs
end

return {
	schema = {
		kits = "table",
		staggerSeconds = "number",
		silenceSeconds = "number",
		stripArmor = "number",
		slowSpeed = "number",
		hitPad = "number",
		fallGuard = "table",
		nodeSize = "number",
		hintDelay = "number",
	},
	validate = validate,
	data = {
		kits = kits,
		staggerSeconds = 2.5,
		silenceSeconds = 6,
		stripArmor = 0.5, -- armour multiplier per strip break
		slowSpeed = 0.8,
		fallGuard = { minY = -40, maxY = 400, lift = 4 }, -- a boss outside this height band is put back where it last stood
		hitPad = 1.4, -- node hit radius multiplier against the shot's line (forgiving at range)
		nodeSize = 1.3, -- node diameter = radius x scale x this
		hintDelay = 1, -- s after the entrance scene before the "how to beat it" hint
	},
}
