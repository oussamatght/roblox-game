--!strict
-- Phase E19: upper-body poses for characters sitting in vehicles (SeatPoseController), layered on the engine's sit
-- animation by offsetting R15 joint transforms on each client (no animation assets). Angles in degrees per joint:
-- { x, y, z } where +x swings a limb forward. Pose per seat role and vehicle class (Config/Vehicles class).
return {
	schema = { poses = "table", riding = "table", byRole = "table", pilotClasses = "table", blend = "number" },
	data = {
		poses = {
			-- hands on the steering wheel / handlebars
			drive = {
				RightShoulder = { 68, 0, 8 },
				LeftShoulder = { 68, 0, -8 },
				RightElbow = { 30, 0, 0 },
				LeftElbow = { 30, 0, 0 },
				Neck = { -4, 0, 0 },
			},
			-- right hand low on the cyclic stick, left hand on the collective by the hip
			pilot = {
				RightShoulder = { 38, 0, 4 },
				RightElbow = { 48, 0, 0 },
				LeftShoulder = { 22, 0, -14 },
				LeftElbow = { 50, 0, 0 },
			},
			-- both hands up on the gun / hatch handles
			gunner = {
				RightShoulder = { 88, 0, 14 },
				LeftShoulder = { 88, 0, -14 },
				RightElbow = { 22, 0, 0 },
				LeftElbow = { 22, 0, 0 },
			},
			-- hands resting on the knees
			ride = {
				RightShoulder = { 24, 0, 4 },
				LeftShoulder = { 24, 0, -4 },
				RightElbow = { 52, 0, 0 },
				LeftElbow = { 52, 0, 0 },
			},
		},
		-- E71: on an animal. These joints are set, not added: the engine still plays its walk under a rider
		riding = {
			RightHip = { 78, 0, 26 },
			LeftHip = { 78, 0, -26 },
			RightKnee = { -72, 0, 0 },
			LeftKnee = { -72, 0, 0 },
			RightShoulder = { 48, 0, -4 },
			LeftShoulder = { 48, 0, 4 },
			RightElbow = { 34, 0, 0 },
			LeftElbow = { 34, 0, 0 },
			Root = { 0, 0, 0 },
			Waist = { 0, 0, 0 },
		},
		byRole = {
			Driver = "drive",
			Gunner = "gunner",
			Commander = "gunner",
			Loader = "gunner",
			Winch = "gunner",
			Passenger = "ride",
		},
		pilotClasses = { heli = true, plane = true }, -- drivers of these classes use the pilot pose
		blend = 6, -- pose fade in / out per second
	},
}
