--!strict
-- Phase E57: knees, ankles, elbows and wrists. LimbController gives the limb meshes of 3D bodies two bones on each
-- player's own machine (nothing is uploaded); Logic/Limbs works out the angles. Lengths are shares of the leg.
return {
	schema = {
		enabled = "boolean",
		stiff = "table",
		fit = "table",
		load = "table",
		near = "number",
		ground = "table",
		walkAt = "number",
		runAt = "number",
		maxRate = "number",
		styles = "table",
		crouch = "table",
		arms = "table",
		dead = "table",
		still = "number",
		boss = "table",
	},
	data = {
		enabled = true,
		-- bodies that must not bend (ArtLibrary/Creatures names): "all" = robes and statues without legs, "arms" = the
		-- arm mesh holds a long tool that would kink with the elbow
		stiff = { DrownedBride = "all", FallenSeraph = "all", NightShade = "all", HollowReaper = "arms" },
		-- where a limb bends: share of the way from shoulder / hip to the tip, half width of the soft zone, share of the
		-- limb (from the far end) that counts as the tip, thickness of the slice whose middle is the joint
		fit = {
			arm = { mid = 0.5, tip = 0.84 },
			leg = { mid = 0.5, tip = 0.9 },
			soft = 0.085,
			softTip = 0.05,
			far = 0.12,
			slice = 0.07,
		},
		-- meshes are prepared in the background: how many at once, pause between two (s), tries, pause before
		-- another try, how many may be kept
		load = { workers = 3, gap = 0.05, tries = 6, again = 0.6, max = 340 },
		near = 60, -- studs (scaled up for bosses): limbs bend up to here, beyond they are straight
		-- feet find the real ground: studs (the closest bodies only), how many per frame, step height, easing
		ground = { range = 38, perFrame = 5, step = 1.3, ease = 14 },
		walkAt = 7, -- ground speeds (studs/s at scale 1) of a full walk and a full run
		runAt = 17,
		maxRate = 20,
		-- bend = hip height, duty = share of a cycle a foot stands on the ground, each { walk, run }; high = how far a
		-- foot is lifted, toe = heel lift before the step, bob = rise and fall of the hips
		styles = {
			civil = { bend = { 0.95, 0.88 }, duty = { 0.62, 0.42 }, high = 0.12, toe = 0.1, bob = 0.018 },
			soldier = { bend = { 0.93, 0.86 }, duty = { 0.62, 0.42 }, high = 0.13, toe = 0.1, bob = 0.014 },
			shamble = {
				bend = { 0.94, 0.87 },
				duty = { 0.66, 0.5 },
				high = 0.1,
				toe = 0.07,
				bob = 0.02,
				limp = 0.8, -- how much of the lift the bad leg loses: it drags
			},
			sprint = { bend = { 0.93, 0.82 }, duty = { 0.58, 0.32 }, high = 0.3, toe = 0.16, bob = 0.03 },
			hulk = { bend = { 0.92, 0.84 }, duty = { 0.66, 0.5 }, high = 0.14, toe = 0.05, bob = 0.03 },
			beast = { bend = { 0.78, 0.7 }, duty = { 0.6, 0.34 }, high = 0.24, toe = 0.14, bob = 0.03 },
		},
		-- warnings that crouch: the body keeps the height of its pose, the knees fold. kneel = how far back a knee goes
		crouch = { pounce = 0, charge = 0, crouch = 0.42 },
		-- elbows in radians: rest, more while running, while reaching for prey, in a wind-up; spread = differs per body
		-- and side; carry = share of the bend the upper arm gives back (1 = the hand keeps pointing the same way)
		arms = {
			shamble = {
				rest = 0.3,
				run = 0.25,
				reach = 0.35,
				wind = 0.9,
				spread = 0.7,
				carry = 0.55,
				wrist = 0.55,
			},
			civil = { rest = 0.3, run = 1.1, reach = 0.2, wind = 0.6, spread = 0.1, carry = 0.3, wrist = 0 },
			soldier = { rest = 0.95, run = 0, reach = 0, wind = 0.95, spread = 0, carry = 1, wrist = 0 },
			sprint = {
				rest = 0.35,
				run = 1.15,
				reach = 0.1,
				wind = 1,
				spread = 0.2,
				carry = 0.4,
				wrist = 0.1,
			},
			hulk = {
				rest = 0.4,
				run = 0.25,
				reach = 0.15,
				wind = 0.75,
				spread = 0.1,
				carry = 0.4,
				wrist = 0.1,
			},
			beast = { rest = 0.6, run = 0.35, reach = 0.1, wind = 1, spread = 0.1, carry = 0.5, wrist = 0.3 },
			crawl = {
				rest = 0.55,
				run = 0.5,
				reach = 0.1,
				wind = 0.5,
				spread = 0.1,
				carry = 0.5,
				wrist = -0.4,
			},
			drift = { rest = 0.35, run = 0, reach = 0.2, wind = 0.5, spread = 0.3, carry = 0.4, wrist = 0.7 },
			flyer = { rest = 0.5, run = 0.2, reach = 0.1, wind = 0.8, spread = 0.1, carry = 0.4, wrist = 0.4 },
			boss = {
				rest = 0.42,
				run = 0.25,
				reach = 0.1,
				wind = 0.55,
				spread = 0.08,
				carry = 0.4,
				wrist = 0.12,
			},
		},
		-- a dead body: seconds to go limp, bends { least, most } of knees and elbows
		-- (flat = share of the knee bend left when it lies on its face: no shins in the air)
		dead = { time = 0.5, flat = 0.3, knee = { 0.15, 1.15 }, elbow = { 0.2, 1.3 }, foot = -0.5 },
		still = 4, -- seconds after which an ordinary dead body lies still and is not posed any more
		-- bosses keep the poses of Config/BossMotion: hip height, lift of a stepping foot
		boss = { bend = 0.95, high = 0.13 },
	},
}
