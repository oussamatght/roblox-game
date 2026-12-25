--!strict
-- H6: the over-the-shoulder camera and the way a body holds its gun (seen in third person and by friends).
return {
	schema = { camera = "table", hold = "table" },
	data = {
		camera = {
			side = 2.3, -- studs to the right of the head
			up = 0.85,
			back = 7.4,
			aimSide = 2.05,
			aimUp = 0.55,
			aimBack = 4.4,
			fovAim = 0.8, -- the zoom of aiming, as a share of the setting (scopes keep their own first-person view)
			radius = 0.35, -- the camera is a ball of this size against walls
			keep = 0.15, -- studs left between the ball and the wall
			out = 7, -- how fast it goes back out after a wall (per second); going in is instant
			hideAt = 1.9, -- closer to the head than this: the body is not drawn in front of the camera
			aimRange = 900, -- how far the point under the crosshair is looked for
			aimMin = 3, -- a point closer to the eyes than this is ignored (straight ahead instead)
		},
		hold = {
			range = 110, -- bodies farther than this from the camera keep their plain arms
			relax = 1.6, -- seconds the gun stays up after a shot
			blend = 9, -- per second
			-- where the firing hand is, seen from the right shoulder, in arm lengths: right, up, forward
			ready = { -0.18, -0.34, 0.5 },
			aim = { -0.24, 0.06, 0.62 },
			pistol = { -0.36, 0.02, 0.86 },
			melee = { 0.12, -0.36, 0.55 },
			readyPitch = -24, -- degrees the barrel looks down when nobody is aiming
			readyYaw = 14, -- and across the chest
			lamp = { 0.05, -0.18, 0.7 }, -- the lantern hand, seen from the left shoulder
			maxPitch = 62, -- the chest cannot follow the eyes further than this
			reach = 0.985, -- share of the arm's full length (never quite straight)
			palm = 0.3, -- studs from the middle of the hand to the grip
			size = 0.82, -- guns are modelled for the first-person view; in a hand they are this much smaller
			gripUp = 0.16, -- the hand closes around the grip this much above its middle
			elbow = { 0.75, -1, -0.25 }, -- which way elbows point: outwards, down, back
		},
	},
}
