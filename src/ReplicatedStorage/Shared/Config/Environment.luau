--!strict
-- Phase E7 regional hazards, run by EnvironmentService (rules in Logic/Environment).
-- cold (Frostbite): "Warmth" 0-100 drains outdoors (faster at night and in bad weather) and recovers near a burning
--   barrel (tag HeatSource), indoors, in a secured safe house or in a vehicle. At 0 you are Freezing: damage over time
--   and slower movement. HAND_WARMER items restore warmth.
-- toxic water (Deadwater): parts tagged "HazardWater" slow anyone wading in them and burn health.
return {
	schema = { cold = "table", water = "table", surfaces = "table", dressing = "table", look = "table" },
	data = {
		-- E15b realism: procedural ground dressing (WorldChunks/Dressing). counts are per refSize x refSize of zone
		-- area; styleMult scales a kind for a style. Only placed on open ground / asphalt with `clearance` studs free.
		dressing = {
			enabled = true,
			seed = 1517,
			refSize = 700,
			rayTop = 400,
			triesPerItem = 4,
			counts = {
				grass = 480,
				rock = 45,
				patch = 100,
				puddle = 24,
				litter = 45,
				road = 160,
				wreck = 12,
				prop = 40,
				scene = 7, -- E47: buses, tankers, camps, sandbag posts, barricades
				tree = 26, -- E47
			},
			clearance = {
				grass = 1.5,
				rock = 4,
				patch = 6,
				puddle = 4,
				litter = 2,
				wreck = 4.5,
				prop = 3,
				scene = 13,
				tree = 6,
			},
			solidHeight = 1, -- non-colliding parts thinner than this (road paint) never block placement
			-- where each kind may go: soft ground and/or paved street-level surfaces
			surfaces = {
				grass = { "soft" },
				rock = { "soft" },
				patch = { "soft" },
				puddle = { "soft", "paved" },
				litter = { "soft", "paved" },
				road = { "paved" },
				wreck = { "paved" },
				prop = { "paved", "soft" },
				scene = { "soft" }, -- never on a road or a runway
				tree = { "soft" },
			},
			-- E47 set pieces: art = ArtLibrary/Props mesh, length = longest side in studs; colliders are fractions of the
			-- mesh box (x, z centre; w, h, d size); burns = may smoulder
			scenes = {
				{
					art = "Bus",
					length = 19,
					mat = "Metal",
					burns = true,
					colliders = { { x = 0, z = 0, w = 0.9, h = 0.95, d = 0.97 } },
				},
				{
					art = "Tanker",
					length = 23,
					mat = "Metal",
					burns = true,
					colliders = { { x = 0, z = 0, w = 0.85, h = 0.92, d = 0.97 } },
				},
				{
					art = "ArmyTent",
					length = 19,
					mat = "Fabric",
					colliders = { { x = 0, z = 0, w = 0.72, h = 0.8, d = 0.8 } },
				},
				{
					art = "Bunker",
					length = 13,
					mat = "Fabric",
					colliders = { { x = 0, z = 0, w = 0.9, h = 0.55, d = 0.85 } },
				},
				{
					art = "Barricade",
					length = 17,
					mat = "Metal",
					colliders = { { x = 0, z = 0, w = 0.92, h = 0.6, d = 0.8 } },
				},
			},
			treeScale = { 0.8, 1.5 },
			smokeChance = 0.22,
			fireShare = 0.4,
			smokeRate = 5,
			smokeColor = { 38, 36, 34 },
			fireColor = { 255, 140, 60 },
			wreckTipChance = 0.15,
			wreckColors = {
				{ 120, 60, 40 },
				{ 70, 78, 90 },
				{ 150, 146, 138 },
				{ 60, 70, 56 },
				{ 110, 28, 26 },
			},
			props = { "barrel", "crate", "dumpster", "barrier", "sandbags", "barrel" },
			softMats = {
				"Grass",
				"LeafyGrass",
				"Ground",
				"Mud",
				"Sand",
				"Snow",
				"Glacier",
				"Salt",
				"Sandstone",
				"Basalt",
				"CrackedLava",
			},
			pavedMats = { "Asphalt", "Concrete", "Pavement", "Cobblestone", "Slate" },
			minNormalY = 0.95,
			maxY = 2, -- street level only (sidewalks and roads sit below this; roofs and upper floors are above)
			zoneStyle = {
				H = "snow",
				I = "quarry",
				C = "industrial",
				J = "industrial",
				K = "quarry",
				L = "industrial",
				N = "industrial", -- Phase E26 (M and O use the default countryside style)
				P = "industrial", -- Phase E28
				Q = "industrial",
			},
			styleMult = {
				snow = { tree = 0.5, grass = 0.35, puddle = 0.6, litter = 0.5, wreck = 0.5 },
				quarry = { tree = 0.2, grass = 0.4, rock = 2.5, puddle = 0.5 },
				industrial = { tree = 0.35, scene = 1.3, litter = 1.6, puddle = 1.4, grass = 0.7 },
			},
			grassBlades = 2,
			grassHeight = { 1.2, 2.6 },
			rockScale = { 0.5, 1.8 },
			patchSize = { 14, 48 },
			patchDiscs = 4,
			puddleDiscs = 2,
			puddleSize = { 4, 11 },
			stainSize = { 3, 8 },
			thickness = 0.04,
			patchLift = 0.01,
			puddleLift = 0.03,
			layers = 8,
			layerStep = 0.004, -- distinct heights so overlapping patches never z-fight
			puddleReflectance = 0.12,
			puddleTransparency = 0, -- opaque: overlapping see-through discs would sort-flicker
			stainReflectance = 0.12,
			tyreChance = 0.2,
			tyreColor = { 32, 32, 34 },
			stainColor = { 28, 28, 30 },
			crackColor = { 34, 34, 36 },
			rubbleColor = { 118, 114, 108 },
			styles = {
				default = {
					grass = { { 74, 96, 46 }, { 96, 108, 54 }, { 128, 122, 70 }, { 62, 84, 40 } },
					patch = {
						{ mat = "Mud", color = { 92, 74, 54 } },
						{ mat = "Ground", color = { 104, 92, 70 } },
						{ mat = "LeafyGrass", color = { 70, 88, 44 } },
						{ mat = "LeafyGrass", color = { 112, 108, 62 } },
					},
					rock = { 120, 118, 112 },
					puddleMat = "SmoothPlastic",
					puddleColor = { 36, 40, 44 },
					litter = { { 168, 150, 118 }, { 196, 190, 176 }, { 120, 96, 70 } },
				},
				industrial = {
					grass = { { 104, 104, 64 }, { 128, 120, 74 }, { 86, 92, 52 } },
					patch = {
						{ mat = "Mud", color = { 70, 60, 50 } },
						{ mat = "Ground", color = { 88, 82, 74 } },
						{ mat = "Asphalt", color = { 60, 58, 56 } },
					},
					rock = { 108, 104, 98 },
					puddleMat = "SmoothPlastic",
					puddleColor = { 34, 38, 36 },
					litter = { { 150, 120, 80 }, { 110, 70, 50 }, { 180, 176, 164 } },
				},
				snow = {
					grass = { { 70, 82, 66 }, { 96, 100, 84 } },
					patch = {
						{ mat = "Snow", color = { 236, 240, 246 } },
						{ mat = "Snow", color = { 214, 222, 232 } },
						{ mat = "Ground", color = { 110, 104, 96 } },
					},
					rock = { 104, 108, 114 },
					puddleMat = "Ice",
					puddleColor = { 170, 196, 214 },
					litter = { { 120, 110, 96 }, { 90, 84, 78 } },
				},
				quarry = {
					grass = { { 120, 116, 76 }, { 96, 100, 60 } },
					patch = {
						{ mat = "Sand", color = { 176, 160, 128 } },
						{ mat = "Ground", color = { 140, 124, 100 } },
						{ mat = "Slate", color = { 120, 116, 110 } },
					},
					rock = { 150, 140, 126 },
					puddleMat = "SmoothPlastic",
					puddleColor = { 70, 66, 58 },
					litter = { { 150, 130, 100 }, { 100, 90, 80 } },
				},
			},
		},
		-- E15b realism: lighting (client LightingController). Day values; night is lerped towards the night colours.
		look = {
			environmentDiffuse = 1,
			environmentSpecular = 1,
			shadowSoftness = 0.25,
			sunColor = { 255, 236, 205 }, -- ColorShift_Top: warm sunlight
			bounceColor = { 40, 38, 30 }, -- ColorShift_Bottom
			ambientDay = { 70, 74, 82 },
			ambientNight = { 92, 108, 144 }, -- E59: moonlight, outlines can be read (E42: 40, 46, 62)
			outdoorDay = { 120, 120, 118 },
			outdoorNight = { 106, 122, 160 }, -- E59 (E42: 50, 56, 74)
			brightnessDay = 3,
			brightnessNightDrop = 1.4, -- E42 (was 2.3)
			atmosphereOffset = 0.15,
			atmosphereGlare = 0.4,
			atmosphereDecay = { 106, 112, 125 },
			clouds = { cover = 0.55, density = 0.65, color = { 236, 236, 240 } },
			sunRays = { intensity = 0.05, spread = 0.7 },
			bloom = { intensity = 0.3, size = 24, threshold = 1.5 },
		},
		-- E15b: flat surfaces at the same height flicker between their colours (z-fighting). After the world is
		-- built, WorldService lifts the smaller of any two overlapping coplanar flat parts by `lift` studs.
		surfaces = { minArea = 150, tolerance = 0.02, lift = 0.05 },
		cold = {
			zones = { "H" },
			max = 100,
			drain = 0.6, -- per second outdoors in daylight, clear weather (~2.8 min from full to freezing)
			nightMult = 1.6,
			weatherMult = { Clear = 1, Rain = 1.3, Fog = 1.1, Storm = 1.6 },
			regen = 8, -- per second while warm
			heatRange = 16, -- studs from a HeatSource
			damage = 3, -- per second while freezing
			freezeSpeed = 0.75, -- walk speed multiplier while freezing
			warn = 30, -- HUD turns urgent below this
			tick = 0.5,
		},
		water = {
			tag = "HazardWater",
			slow = 0.6, -- walk speed multiplier while wading
			damage = 2, -- per second
			tick = 0.5,
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		local c = d.cold
		if c.drain <= 0 or c.regen <= 0 or c.max <= 0 then
			table.insert(errs, "cold drain/regen/max must be positive")
		end
		if c.freezeSpeed <= 0 or c.freezeSpeed > 1 or d.water.slow <= 0 or d.water.slow > 1 then
			table.insert(errs, "speed multipliers must be in (0, 1]")
		end
		return errs
	end,
}
