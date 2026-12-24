--!strict
-- Phase E14: first-person hold. Positions are camera space (studs): +X right, +Y up, -Z forward.
-- Low-ready "hip" pose like most modern shooters: the gun is shrunk to a fixed first-person length per class, its
-- rear end leaves the screen at the lower-right corner and the muzzle angles in toward (just under/right of) the
-- crosshair; the left hand holds the handguard from below, the right hand the grip; both arms enter from the bottom
-- edge in uniform sleeves and gloves.
-- E14b (owner feedback "the gun is not good"): guns were drawn at world size (an SMG was 2.8 studs long, 2.2 tall)
-- 1.8 studs from the eye, so it covered half the screen. Each class now has a first-person length and anchor.
return {
	schema = {
		hold = "table",
		classes = "table",
		melee = "table",
		arms = "table",
		look = "table",
	},
	data = {
		hold = {
			-- the gun is canted this many degrees (negative = top toward the right shoulder); yaw/pitch come from the
			-- grip and muzzle screen points in `classes`
			hipRoll = -6,
			-- aim-down-sights: the top-centre of the gun's rear end sits this far below the eye and in front of it
			adsDrop = 0.03,
			-- E53: behind the eye, as with a gun at the shoulder: the stock no longer fills the lower half of the view
			adsRear = 0.1,
		},
		-- per weapon category, solved per gun when it is equipped (E14b, owner feedback "the gun is not good"):
		--   length    visible length in first person (studs); guns were drawn at world size before (an SMG was
		--             2.8 studs long and 2.2 tall, 1.8 studs from the eye) and covered half the screen
		--   bore      where the barrel line, right above the grip, lands on screen (0..1 of the viewport from the
		--             top-left); the grip and right hand show just under it at the bottom edge
		--   muzzle    where the muzzle lands on screen: just right of and under the crosshair, pointing in
		--   gripDepth how far in front of the eye the grip is (studs); smaller = the gun looks bigger
		classes = {
			assault = { length = 2.0, bore = { 0.79, 0.73 }, muzzle = { 0.6, 0.6 }, gripDepth = 1.25 },
			smg = { length = 1.6, bore = { 0.78, 0.72 }, muzzle = { 0.6, 0.6 }, gripDepth = 1.15 },
			pistol = {
				length = 0.8,
				bore = { 0.65, 0.71 },
				muzzle = { 0.57, 0.62 },
				gripDepth = 1.05,
				adsRear = -0.62,
			},
			shotgun = { length = 2.1, bore = { 0.79, 0.73 }, muzzle = { 0.6, 0.6 }, gripDepth = 1.25 },
			sniper = { length = 2.3, bore = { 0.79, 0.72 }, muzzle = { 0.595, 0.595 }, gripDepth = 1.3 },
			lmg = { length = 2.2, bore = { 0.8, 0.74 }, muzzle = { 0.6, 0.605 }, gripDepth = 1.25 },
			special = { length = 2.0, bore = { 0.79, 0.73 }, muzzle = { 0.6, 0.6 }, gripDepth = 1.25 },
			default = { length = 2.0, bore = { 0.79, 0.73 }, muzzle = { 0.6, 0.6 }, gripDepth = 1.25 },
		},
		-- knives, machetes, axes, batons: one hand, held low-right with the blade/head raised and angled inward
		melee = {
			scale = 0.3, -- world-size melee models shrunk for the first-person view (a combat knife ~0.7 studs)
			pos = { 0.46, -0.42, -0.95 }, -- the handle (weapon root) in camera space
			pitch = 32, -- blade raised
			yaw = 18, -- blade pointing in toward the centre
			roll = -28, -- edge canted
		},
		arms = {
			-- shoulders are off screen, so the sleeves enter from the bottom edge like a real first-person view
			rightShoulder = { 0.78, -1.3, 0.3 },
			leftShoulder = { -1.25, -1.35, -1.25 }, -- the support arm crosses in from the lower left, side-on
			-- E53: the 3D gloved forearm (ArtLibrary/Props/ArmGlove): its length in first person, and where its closed
			-- fingers hold a bar, as shares of that length from the middle of the mesh (y toward the fingers, z = back)
			mesh = {
				length = 1.12,
				grip = { 0, 0.3, -0.05 },
				overlap = 0.12, -- share of the length the two sleeve pieces overlap
			},
			reach = 2.4, -- length of the sleeve behind the forearm, on past the edge of the screen
			-- elbows bend down and outward by this much (studs) from the shoulder-hand midpoint
			elbowDrop = 0.22,
			elbowOut = 0.12,
			upperArm = 0.34, -- sleeve diameters
			forearm = 0.28,
			cuff = 0.29, -- glove cuff ring (thinner than the hand, so it never hides the glove)
			hand = 0.78, -- glove size multiplier
			-- the support hand holds the handguard this far below the barrel line (fraction of the gun's visible
			-- height) at least, and between these fractions of its length in front of the centre
			foreDrop = 0.2,
			foreFrom = 0.12,
			foreTo = 0.24,
			-- hand placement on the gun, as fractions of its visible bounding box when no named part exists
			-- (z: 0 = centre, +0.5 = rear end; y: -0.5 = bottom)
			gripZ = 0.2,
			gripY = -0.3,
			foreZ = -0.22,
			foreY = -0.38,
			-- named procedural parts preferred for each hand, first match wins
			gripParts = { "Grip", "PistolGrip", "Handle" },
			foreParts = { "Foregrip", "Handguard", "Pump", "Shroud", "Barrel" },
		},
		look = {
			sleeve = { 108, 114, 74 }, -- olive drab uniform (Fabric darkens it)
			sleeveShade = { 84, 90, 56 }, -- rolled cuff band
			-- coyote-tan gloves: black gloves vanished against the dark gun
			glove = { 122, 102, 72 },
			gloveKnuckle = { 98, 82, 58 },
			-- first-person finish for the gun meshes. "texture" (E47) = the detailed texture, darkened to gunmetal or
			-- tinted by the weapon's finish (Shared/Util/MeshTint); "metal" = one flat colour, no texture (E14b look).
			gunFinish = "texture",
			gunTint = { 46, 48, 52 },
		},
	},
}
