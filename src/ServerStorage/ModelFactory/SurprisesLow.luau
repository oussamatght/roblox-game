--!strict
-- Phase E63: the surprises of worlds 1 to 9 (Config/Surprises), one model each, at most 190 parts, inside a circle of 23
-- studs. A model stands on the ground at its pivot, front = local -Z.
-- Named pieces the service and the client look for:
--   Lever    part that carries the main prompt          Pad      parts with attribute N (organ keys, mirrors)
--   Target   models that can be shot (attribute N)      Slot     lamps that show how far a job is (attribute N)
--   any model with attribute Anim is moved by SurpriseController (pivot = attribute At)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes = require(ReplicatedStorage.Shared.Models.Shapes)
local part, pole, log, bar, v, rgb = Shapes.part, Shapes.pole, Shapes.log, Shapes.bar, Shapes.v, Shapes.rgb
local Kit = require(script.Parent.SurpriseKit)
local mover, ring, ball, chain, lever, slot = Kit.mover, Kit.ring, Kit.ball, Kit.chain, Kit.lever, Kit.slot

local M = Enum.Material
local DARK, STEEL, RUST, BLACK, WHITE =
	rgb(44, 46, 50), rgb(104, 110, 116), rgb(122, 68, 42), rgb(18, 18, 20), rgb(222, 218, 208)
local WOOD, PLANK, STONE, GOLD, RED =
	rgb(84, 60, 40), rgb(128, 98, 66), rgb(112, 110, 104), rgb(214, 168, 62), rgb(166, 36, 34)
local BONE, AMBER, BARK, MOSS, BRASS =
	rgb(214, 204, 178), rgb(255, 176, 60), rgb(56, 44, 34), rgb(74, 92, 48), rgb(176, 132, 62)

local build: { [string]: (Model) -> () } = {}

---------------------------------------------------------------------------------- 1 Greywood: the midnight carousel

local COATS = {
	rgb(224, 220, 210),
	rgb(60, 48, 44),
	rgb(150, 98, 62),
	rgb(196, 196, 200),
	rgb(120, 34, 40),
	rgb(70, 84, 104),
}

local function horse(ride: Instance, i: number, at: Vector3, yaw: number)
	local coat = COATS[i]
	local h = mover(ride, "Horse", "horse", CFrame.new(at) * CFrame.Angles(0, math.rad(yaw), 0), i)
	local function p(
		size: Vector3,
		off: Vector3,
		c: Color3,
		mat: Enum.Material,
		rx: number?,
		round: boolean?
	): BasePart
		local x = if round
			then ball(h, size, at, c, mat, { solid = false })
			else part(h, size, at, c, mat, { solid = false })
		x.CFrame = CFrame.new(at)
			* CFrame.Angles(0, math.rad(yaw), 0)
			* CFrame.new(off)
			* CFrame.Angles(math.rad(rx or 0), 0, 0)
		return x
	end
	pole(h, 0.12, 8.4, at + v(0, -2.6, 0), GOLD, M.Metal, { solid = false })
	p(v(1.5, 1.7, 3.6), v(0, 0, 0), coat, M.SmoothPlastic, 0, true)
	p(v(0.85, 2.1, 1.1), v(0, 1, -1.6), coat, M.SmoothPlastic, 28, true) -- neck
	p(v(0.75, 0.85, 1.7), v(0, 1.75, -2.35), coat, M.SmoothPlastic, 22, true) -- head
	p(v(0.2, 1.9, 0.7), v(0, 1.35, -1.25), BLACK, M.Fabric, 28) -- mane
	p(v(0.25, 0.35, 1.7), v(0, -0.1, 2.2), BLACK, M.Fabric, 48) -- tail
	p(v(1.6, 0.3, 1.2), v(0, 0.85, 0.1), RED, M.Fabric) -- saddle
	for k, o in { v(0.45, -1.2, -1.2), v(-0.45, -1.1, -1.35), v(0.45, -1.15, 1.2), v(-0.45, -1.25, 1.35) } do
		p(v(0.34, 1.7, 0.34), o, coat, M.SmoothPlastic, if k % 2 == 0 then 38 else -34)
	end
	for _, x in { 0.36, -0.36 } do
		local eye = p(v(0.2, 0.2, 0.2), v(x, 1.98, -2.6), BLACK, M.SmoothPlastic, 0, true)
		eye.Name = "Glow"
	end
end

build.carousel = function(m)
	pole(m, 11, 0.5, v(0, 0, 0), rgb(92, 72, 56), M.WoodPlanks)
	pole(m, 10.4, 0.5, v(0, 0.5, 0), rgb(120, 40, 38), M.WoodPlanks)
	local ride = mover(m, "Ride", "ride", v(0, 0, 0))
	pole(ride, 1.7, 9, v(0, 1, 0), rgb(196, 176, 134), M.Wood, { solid = true })
	ring(6, 1.72, function(_, x, z, yaw)
		part(
			ride,
			v(1.2, 4.6, 0.1),
			v(x, 5, z),
			rgb(150, 170, 176),
			M.Glass,
			{ rot = v(0, yaw, 0), solid = false }
		)
	end)
	-- striped roof, gold rim with bulbs
	ring(12, 5.4, function(i, x, z, yaw)
		part(
			ride,
			v(5.6, 0.25, 11.2),
			v(x, 11.2, z),
			if i % 2 == 0 then rgb(150, 34, 34) else rgb(226, 214, 184),
			M.Fabric,
			{
				rot = v(18, yaw, 0),
				solid = false,
			}
		)
	end)
	ring(12, 10.7, function(i, x, z, yaw)
		part(
			ride,
			v(5.7, 1.1, 0.25),
			v(x, 9.2, z),
			if i % 2 == 0 then GOLD else rgb(120, 34, 34),
			M.Metal,
			{ rot = v(0, yaw, 0), solid = false }
		)
		ball(
			ride,
			v(0.5, 0.5, 0.5),
			v(x * 1.03, 8.5, z * 1.03),
			rgb(90, 74, 50),
			M.Glass,
			{ solid = false, name = "Bulb" }
		)
	end)
	pole(ride, 0.6, 2.4, v(0, 12.6, 0), GOLD, M.Metal, { solid = false })
	ball(ride, v(1.5, 1.5, 1.5), v(0, 15.4, 0), GOLD, M.Metal, { solid = false })
	ring(6, 7.6, function(i, x, z, yaw)
		horse(ride, i + 1, v(x, 4.1, z), yaw + 90)
	end)
	lever(m, v(0, 0, -13.6))
	-- ticket booth nobody has opened for eleven years
	part(m, v(4, 0.4, 4), v(12.6, 0.2, -11), STONE, M.Concrete)
	part(m, v(3.6, 3.2, 3.6), v(12.6, 2, -11), rgb(120, 40, 38), M.WoodPlanks)
	for _, o in { v(1.6, 0, 1.6), v(-1.6, 0, 1.6), v(1.6, 0, -1.6), v(-1.6, 0, -1.6) } do
		part(m, v(0.35, 3.4, 0.35), v(12.6, 5.3, -11) + o, GOLD, M.Wood)
	end
	part(m, v(4.8, 0.4, 4.8), v(12.6, 7.2, -11), rgb(226, 214, 184), M.Fabric)
	part(m, v(3, 1.2, 0.2), v(12.6, 8, -13.2), rgb(120, 34, 34), M.Wood, { solid = false })
end

---------------------------------------------------------------------------------- 2 Ironworks: the drop hammer

build.hammer = function(m)
	part(m, v(20, 0.6, 16), v(0, 0.3, 0), rgb(88, 86, 82), M.Concrete)
	part(m, v(13, 1, 11), v(0, 0.9, 0), rgb(64, 62, 62), M.DiamondPlate)
	ring(6, 3.6, function(_, x, z, yaw)
		part(
			m,
			v(2, 0.06, 2.8),
			v(x, 1.44, z),
			rgb(84, 18, 16),
			M.Slate,
			{ rot = v(0, yaw + 20, 0), solid = false }
		)
	end)
	for _, x in { -7.6, 7.6 } do
		for _, z in { -2.4, 2.4 } do
			part(m, v(1.2, 23, 1.2), v(x, 12, z), rgb(118, 62, 40), M.CorrodedMetal)
		end
		for i = 0, 5 do
			local s = if i % 2 == 0 then 1 else -1
			bar(m, v(x, 1.4 + i * 3.6, -2.4 * s), v(x, 5 + i * 3.6, 2.4 * s), 0.45, RUST, M.CorrodedMetal)
		end
		part(m, v(0.5, 21, 2.2), v(x - math.sign(x) * 0.9, 12, 0), STEEL, M.Metal) -- guide rail
	end
	part(m, v(18, 2, 7), v(0, 24, 0), rgb(118, 62, 40), M.CorrodedMetal)
	part(m, v(18.2, 0.5, 7.2), v(0, 25.2, 0), DARK, M.DiamondPlate)
	for i = 0, 7 do
		part(
			m,
			v(1.3, 1, 0.1),
			v(-7.9 + i * 2.25, 24, -3.56),
			if i % 2 == 0 then AMBER else BLACK,
			M.SmoothPlastic,
			{ solid = false, rot = v(0, 0, 25) }
		)
	end
	-- gears and motor on top
	for i, x in { -3.4, 2.2 } do
		local r = if i == 1 then 2.6 else 1.7
		local g = mover(m, "Gear", "spin", v(x, 28, -1.4), i)
		g:SetAttribute("Axis", "Z")
		g:SetAttribute("Speed", if i == 1 then 1.6 else -2.45)
		log(g, r, 0.9, v(x, 28, -1.4), "Z", STEEL, M.Metal, { solid = false })
		ring(10, r + 0.2, function(_, a, b, yaw)
			part(
				g,
				v(0.7, 0.7, 0.9),
				v(x + a, 28 + b, -1.4),
				STEEL,
				M.Metal,
				{ rot = v(0, 0, -yaw), solid = false }
			)
		end)
	end
	part(m, v(4, 3.4, 3), v(6, 27, 1), rgb(64, 78, 70), M.Metal)
	pole(m, 0.5, 6, v(7.2, 28, 1.2), RUST, M.CorrodedMetal)
	-- the hammer: hangs at 15, falls to the plate
	local h = mover(m, "Hammer", "hammer", v(0, 15, 0))
	part(h, v(11.5, 5, 7), v(0, 17.5, 0), rgb(72, 74, 78), M.Metal, { solid = false })
	part(h, v(9.5, 1.6, 6.4), v(0, 14.4, 0), rgb(50, 50, 54), M.Metal, { solid = false })
	for i = 0, 5 do
		part(
			h,
			v(1, 1.6, 0.1),
			v(-4.6 + i * 1.85, 16.2, -3.54),
			if i % 2 == 0 then AMBER else BLACK,
			M.SmoothPlastic,
			{ solid = false, rot = v(0, 0, 25) }
		)
	end
	part(h, v(6, 1.4, 0.12), v(0, 18.5, -3.55), rgb(150, 24, 20), M.Metal, { solid = false })
	for _, x in { -2, 2 } do
		pole(h, 0.35, 6, v(x, 20, 0), STEEL, M.Metal, { solid = false })
		log(h, 0.9, 0.8, v(x, 20.4, 0), "Z", DARK, M.Metal, { solid = false })
	end
	-- control post, off the plate
	lever(m, v(0, 0, -13.5))
	for i = 1, 4 do
		slot(m, i, v(0.5, 0.5, 0.2), v(-1.5 + i * 0.6, 5.2, -13.3))
	end
	part(m, v(3, 0.9, 0.3), v(0, 5.2, -13.1), DARK, M.Metal, { solid = false })
	part(m, v(0.25, 3, 0.25), v(-1.3, 4, -13), DARK, M.Metal, { solid = false })
	part(m, v(0.25, 3, 0.25), v(1.3, 4, -13), DARK, M.Metal, { solid = false })
	Shapes.crate(m, v(12, 0, -8), 2.6, RUST, 20)
	Shapes.crate(m, v(12.6, 0, -4), 2, rgb(80, 84, 70), 50)
end

---------------------------------------------------------------------------------- 3 Blackpine: the tree that watches

build.eyetree = function(m)
	-- trunk: rings that lean and narrow
	local pts = { v(0, -0.5, 0), v(0.3, 4, 0.2), v(-0.4, 8.5, 0.5), v(0.5, 13, 0), v(0, 17, 0.6) }
	chain(m, pts, 3.9, 2.2, BARK, M.Wood, true)
	ring(9, 3.4, function(i, x, z)
		local out, bend = 2.4 + i % 3 * 0.5, (i % 2) * 2 - 1
		chain(
			m,
			{ v(x * 0.7, 2.6, z * 0.7), v(x * 1.5 + bend, 1, z * 1.5), v(x * out, -0.4, z * out + bend) },
			1,
			0.4,
			BARK,
			M.Wood,
			true
		)
	end)
	for i, d in { { 9, 21, 2 }, { -10, 20, -1 }, { 3, 24, 8 }, { -4, 23, -8 }, { 7, 18, -7 }, { -8, 17, 7 } } do
		local tip = v(d[1], d[2], d[3])
		local mid = v(d[1] * 0.45, d[2] - 3.6, d[3] * 0.45)
		chain(m, { v(0, 14 + i % 3, 0.4), mid, tip }, 1, 0.4, BARK, M.Wood)
		bar(m, mid, mid + v(d[1] * 0.25, 4, -d[3] * 0.3), 0.35, BARK, M.Wood)
		bar(m, tip, tip + v(d[3] * 0.25, 2.6, d[1] * 0.2), 0.22, BARK, M.Wood)
		bar(m, tip, tip + v(d[1] * 0.3, 1, -d[1] * 0.2), 0.22, BARK, M.Wood)
		-- what hangs there
		bar(m, tip, tip - v(0, 3.4, 0), 0.08, rgb(110, 96, 70), M.Fabric)
		if i % 2 == 0 then
			ball(m, v(0.95, 1.15, 1), tip - v(0, 3.9, 0), BONE, M.SmoothPlastic, { solid = false })
			for _, x in { -0.2, 0.2 } do
				ball(
					m,
					v(0.24, 0.24, 0.24),
					tip + v(x, -3.85, -0.42),
					BLACK,
					M.SmoothPlastic,
					{ solid = false }
				)
			end
		else
			part(
				m,
				v(0.7, 0.9, 0.7),
				tip - v(0, 3.8, 0),
				rgb(255, 150, 60),
				M.Neon,
				{ solid = false, light = { 13, 1 } }
			)
			part(m, v(0.9, 0.15, 0.9), tip - v(0, 3.3, 0), DARK, M.Metal, { solid = false })
		end
	end
	-- mouth
	ball(m, v(4.6, 2.6, 1.4), v(0, 4.2, -3.5), BLACK, M.SmoothPlastic, { solid = false })
	ball(m, v(3.4, 1.3, 1.2), v(0, 3.9, -3.7), rgb(110, 14, 12), M.Neon, { solid = false, name = "Glow" })
	for i = 0, 6 do
		local x = -1.8 + i * 0.6
		part(
			m,
			v(0.4, 0.9, 0.3),
			v(x, 5.05 - math.abs(x) * 0.18, -4.1),
			BONE,
			M.SmoothPlastic,
			{ solid = false, rot = v(0, 0, x * 5) }
		)
		part(
			m,
			v(0.35, 0.7, 0.3),
			v(x, 3.2 + math.abs(x) * 0.18, -4.1),
			BONE,
			M.SmoothPlastic,
			{ solid = false, rot = v(0, 0, -x * 5) }
		)
	end
	-- six eyes around the trunk, each behind bark lids
	for i, e in
		{
			{ 0.6, 8.2, -30 },
			{ -0.9, 11, 22 },
			{ 0, 7.4, 100 },
			{ 0.4, 11.6, 150 },
			{ 0, 8, -145 },
			{ 0, 12, -95 },
		}
	do
		local yaw = math.rad(e[3])
		local at = v(-math.sin(yaw) * 3.2, e[2], -math.cos(yaw) * 3.2)
		local cf = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
		local t = mover(m, "Target", "eye", cf, i)
		local w = ball(
			t,
			v(2.3, 2.3, 2.3),
			at,
			rgb(226, 214, 190),
			M.SmoothPlastic,
			{ solid = false, name = "White" }
		)
		t.PrimaryPart = w
		local iris = mover(t, "Iris", "iris", cf)
		for k, q in { { 1.3, 0.8, AMBER, M.Neon }, { 0.62, 1.12, BLACK, M.SmoothPlastic } } :: { any } do
			local d = ball(iris, v(q[1], q[1], 0.5), at, q[3], q[4], { solid = false })
			d.CFrame = cf * CFrame.new(0, 0, -q[2] - k * 0.05)
		end
		for _, side in { 1, -1 } do
			local lid = mover(t, "Lid", if side > 0 then "lidUp" else "lidDown", cf)
			local d = ball(lid, v(2.75, 1.5, 2.75), at, BARK, M.Wood, { solid = false })
			d.CFrame = cf * CFrame.new(0, side * 0.72, -0.05)
		end
		w.CanQuery = true
	end
	-- offering stone
	part(m, v(4, 1.3, 2.4), v(0, 0.65, -10), STONE, M.Slate)
	part(m, v(4.6, 0.4, 3), v(0, 1.5, -10), rgb(92, 92, 88), M.Slate)
	for i = 0, 3 do
		pole(
			m,
			0.16,
			0.6 + i % 2 * 0.3,
			v(-1.8 + i * 1.2, 1.7, -9.6),
			BONE,
			M.SmoothPlastic,
			{ solid = false }
		)
		part(
			m,
			v(0.14, 0.24, 0.14),
			v(-1.8 + i * 1.2, 2.5 + i % 2 * 0.3, -9.6),
			AMBER,
			M.Neon,
			{ solid = false, light = if i == 1 then { 10, 0.9 } else nil }
		)
	end
	part(
		m,
		v(4.4, 3, 2.8),
		v(0, 1.9, -10),
		RED,
		M.SmoothPlastic,
		{ name = "Lever", alpha = 1, solid = false }
	)
end

---------------------------------------------------------------------------------- 4 Raven Airfield: the last rocket

build.rocket = function(m)
	pole(m, 8, 0.8, v(0, 0, 0), rgb(120, 118, 112), M.Concrete)
	pole(m, 4.4, 0.3, v(0, 0.8, 0), rgb(48, 46, 44), M.DiamondPlate)
	ring(4, 3.3, function(_, x, z, yaw)
		part(m, v(1, 2.2, 1.6), v(x, 2, z), AMBER, M.Metal, { rot = v(0, yaw, 0) })
	end)
	-- service tower
	for _, x in { 6, 9 } do
		for _, z in { -1.5, 1.5 } do
			part(m, v(0.45, 25, 0.45), v(x, 13, z), RED, M.Metal)
		end
	end
	for i = 0, 5 do
		local y, s = 1.4 + i * 4, if i % 2 == 0 then 1 else -1
		part(m, v(3.4, 0.25, 3.4), v(7.5, y + 3.6, 0), STEEL, M.DiamondPlate)
		bar(m, v(6, y, -1.5 * s), v(9, y + 3.6, -1.5 * s), 0.25, RED, M.Metal)
		bar(m, v(9, y, 1.5 * s), v(6, y + 3.6, 1.5 * s), 0.25, RED, M.Metal)
	end
	part(m, v(4.6, 0.3, 1.4), v(4, 17.4, 0), STEEL, M.DiamondPlate)
	ball(m, v(0.9, 0.9, 0.9), v(7.5, 26.3, 0), RED, M.Neon, { solid = false, light = { 22, 1.2 } })
	-- the rocket
	local r = mover(m, "Rocket", "rocket", v(0, 3, 0))
	local function tube(rad: number, h: number, y: number, c: Color3, mat: Enum.Material?)
		pole(r, rad, h, v(0, y, 0), c, mat or M.SmoothPlastic, { solid = true })
	end
	tube(1.5, 1, 1.9, DARK, M.Metal)
	tube(1.9, 0.9, 2.9, STEEL, M.Metal)
	tube(2.2, 7.4, 3.8, WHITE)
	tube(2.25, 0.8, 8, RED)
	tube(2.2, 4.4, 11.2, WHITE)
	tube(2.25, 0.5, 13.4, RED)
	for i, q in { { 2, 1.4 }, { 1.7, 1.4 }, { 1.3, 1.3 }, { 0.8, 1.2 }, { 0.35, 1.2 } } do
		tube(q[1], q[2], 15.6 + (i - 1) * 1.3, RED)
	end
	ring(4, 2.9, function(_, x, z, yaw)
		local f = part(
			r,
			v(0.35, 5.2, 2.8),
			v(x, 5.2, z),
			RED,
			M.Metal,
			{ rot = v(0, yaw, 0), wedge = true, solid = false }
		)
		f.CFrame *= CFrame.Angles(0, math.pi, 0)
	end)
	log(r, 0.8, 0.3, v(0, 13, -2.15), "Z", rgb(130, 190, 210), M.Glass, { solid = false })
	log(r, 1, 0.2, v(0, 13, -2.1), "Z", BRASS, M.Metal, { solid = false })
	-- a crew painted teeth on it
	for i = 0, 5 do
		part(
			r,
			v(0.42, 0.6, 0.1),
			v(-1.1 + i * 0.44, 10.3, -2.12 + math.abs(i - 2.5) * 0.1),
			BLACK,
			M.SmoothPlastic,
			{ solid = false, rot = v(0, 0, 45) }
		)
	end
	part(r, v(1.6, 0.4, 1.6), v(0, 1.9, 0), AMBER, M.Neon, { solid = false, alpha = 1, name = "Flame" })
	-- launch desk behind sandbags
	Shapes.sandbags(m, v(-5, 0, -14.4), v(5, 0, -14.4), 3)
	part(m, v(4.6, 2.4, 1.6), v(0, 1.2, -16.4), rgb(76, 84, 60), M.Metal)
	part(m, v(4.6, 0.2, 1.8), v(0, 2.7, -16.3), DARK, M.Metal, { rot = v(-16, 0, 0) })
	for i = 1, 3 do
		slot(m, i, v(0.8, 0.3, 0.8), v(-2.4 + i * 1.2, 2.95, -16.3))
	end
	log(m, 0.35, 0.5, v(1.9, 3, -16.3), "Z", RED, M.SmoothPlastic, { solid = false })
	part(
		m,
		v(4.8, 3.4, 2.4),
		v(0, 1.8, -16.6),
		RED,
		M.SmoothPlastic,
		{ name = "Lever", alpha = 1, solid = false }
	)
	for i = 0, 2 do
		pole(m, 0.9, 2.6, v(-10 + i * 2, 0, 7 + i % 2), if i == 1 then RED else rgb(70, 90, 110), M.Metal)
	end
	chain(m, { v(-9, 1.4, 6), v(-5, 0.6, 3), v(-2, 2.4, 1.2) }, 0.25, 0.25, BLACK, M.Rubber)
end

---------------------------------------------------------------------------------- 5 Frostbite: the mammoth in the ice

build.mammoth = function(m)
	local FUR, FUR2 = rgb(92, 62, 42), rgb(70, 46, 32)
	local b = mover(m, "Mammoth", "mammoth", v(0, 0, 0))
	local function f(size: Vector3, at: Vector3, c: Color3?, o: any?): BasePart
		local opt = o or {}
		opt.solid = false
		return ball(b, size, at, c or FUR, M.Fabric, opt)
	end
	f(v(6.8, 7, 9.6), v(0, 7.8, 0.6))
	f(v(6, 5.6, 5), v(0, 9.4, -2.4)) -- shoulders
	f(v(5.4, 5, 4.6), v(0, 7.4, 4), FUR2)
	for i = 0, 5 do -- skirt of hair
		for _, x in { -2.7, 2.7 } do
			part(
				b,
				v(0.8, 2.6 + i % 2 * 0.7, 1.5),
				v(x, 4.7, -3.2 + i * 1.5),
				if i % 2 == 0 then FUR else FUR2,
				M.Fabric,
				{ solid = false, rot = v(0, 0, x * 3) }
			)
		end
	end
	for i, o in { v(-2, 0, -2.6), v(2, 0, -2.6), v(-1.9, 0, 3.4), v(1.9, 0, 3.4) } do
		local leg = mover(b, "Leg", "leg", v(o.X, 5.6, o.Z), i)
		ball(leg, v(2.5, 6, 2.6), o + v(0, 3.4, 0), FUR2, M.Fabric, { solid = false })
		pole(leg, 1.15, 1.2, o + v(0, 0, 0), rgb(60, 44, 34), M.Fabric, { solid = false })
		for k = -1, 1 do
			ball(
				leg,
				v(0.6, 0.6, 0.4),
				o + v(k * 0.65, 0.35, -1.05),
				BONE,
				M.SmoothPlastic,
				{ solid = false }
			)
		end
	end
	local h = mover(b, "Head", "head", v(0, 9.6, -4.4))
	ball(h, v(4.4, 5, 4.2), v(0, 10.2, -5.6), FUR, M.Fabric, { solid = false })
	ball(h, v(2.6, 2.4, 2.6), v(0, 12.6, -5.2), FUR2, M.Fabric, { solid = false })
	for _, x in { -1, 1 } do
		ball(
			h,
			v(0.5, 2.6, 2),
			v(x * 2.5, 10.6, -4.6),
			FUR2,
			M.Fabric,
			{ solid = false, rot = v(0, 0, x * 16) }
		)
		ball(h, v(0.4, 0.4, 0.4), v(x * 1.55, 10.8, -7.1), AMBER, M.Neon, { solid = false, name = "Glow" })
		chain(h, {
			v(x * 1.2, 8.7, -6.8),
			v(x * 2.4, 6.6, -9),
			v(x * 2.9, 5.7, -11.4),
			v(x * 2.2, 6.6, -13.6),
			v(x * 1.1, 8.4, -14.6),
		}, 0.62, 0.22, BONE, M.SmoothPlastic)
	end
	chain(
		h,
		{ v(0, 9, -7.2), v(0, 7, -8.4), v(0, 4.8, -8.7), v(0, 2.8, -8.2), v(0, 1.5, -9) },
		0.95,
		0.4,
		FUR2,
		M.Fabric
	)
	-- the ice: four blocks that break away, frozen floor and spikes that stay
	local ICE = rgb(168, 212, 232)
	pole(m, 11, 0.5, v(0, 0, 0), ICE, M.Ice)
	ring(10, 10.4, function(i, x, z, yaw)
		part(m, v(1.6, 3 + i * 7 % 4, 1.6), v(x, 1.2, z), ICE, M.Ice, { rot = v(18, yaw, 12), alpha = 0.25 })
	end)
	for i, q in { { 0, -8.6, 12, 9 }, { 0, 6.4, 12, 7 }, { -5.6, -0.6, 5, 9 }, { 5.6, -0.6, 5, 9 } } do
		local at = v(q[1], 7, q[2])
		local t = mover(m, "Target", "ice", at, i)
		local main =
			part(t, v(q[3], 13.5, q[4]), at, ICE, M.Glass, { alpha = 0.45, solid = true, name = "Block" })
		t.PrimaryPart = main
		part(
			t,
			v(q[3] * 0.8, 1.6, q[4] * 0.8),
			at + v(0, 7.3, 0),
			rgb(230, 242, 250),
			M.Snow,
			{ solid = false, rot = v(3, 12, -4) }
		)
		for k = 0, 4 do
			local s = 1.8 + k % 3
			part(
				t,
				v(s, s * 1.4, s),
				at + v((k % 2 * 2 - 1) * q[3] * 0.42, -5 + k * 2.4, (k % 3 - 1) * q[4] * 0.4),
				ICE,
				M.Ice,
				{ alpha = 0.3, solid = false, rot = v(k * 31, k * 57, 20) }
			)
		end
	end
	part(m, v(5, 3, 2), v(0, 1.5, -16.5), ICE, M.Ice, { name = "Lever", alpha = 1, solid = false })
	-- the expedition that found it
	part(m, v(3.2, 0.2, 1.8), v(0, 2.4, -16.5), PLANK, M.WoodPlanks)
	for _, x in { -1.4, 1.4 } do
		part(m, v(0.2, 2.3, 1.6), v(x, 1.2, -16.5), WOOD, M.Wood)
	end
	part(
		m,
		v(1.2, 0.08, 1),
		v(-0.6, 2.55, -16.5),
		WHITE,
		M.SmoothPlastic,
		{ solid = false, rot = v(0, 14, 0) }
	)
	Shapes.lamp(m, v(1, 2.7, -16.5))
	bar(m, v(3.4, 0.1, -16), v(4.4, 4.2, -15.6), 0.2, WOOD, M.Wood)
	part(m, v(2, 0.3, 0.3), v(4.4, 4.2, -15.6), STEEL, M.Metal, { solid = false, rot = v(0, 0, 14) })
end

---------------------------------------------------------------------------------- 6 Lakeside Dam: what is on the hook

build.hook = function(m)
	pole(m, 11, 0.4, v(0, 0, 2), rgb(40, 34, 28), M.Mud)
	pole(m, 9.4, 0.25, v(0, 0.3, 2), rgb(14, 30, 34), M.Glass, { solid = false, name = "Water" })
	ring(16, 10.4, function(i, x, z, yaw)
		part(
			m,
			v(4, 1.4 + i % 3 * 0.5, 2.2),
			v(x, 0.5, z + 2),
			rgb(92 + i % 3 * 9, 94, 90),
			M.Slate,
			{ rot = v(i * 13 % 14 - 7, yaw, i % 2 * 8) }
		)
	end)
	-- jetty and crane
	for i = 0, 6 do
		part(
			m,
			v(6, 0.35, 1.25),
			v(0, 1.7, -15 + i * 1.4),
			if i % 2 == 0 then PLANK else WOOD,
			M.WoodPlanks,
			{ rot = v(0, i * 7 % 5 - 2, 0) }
		)
	end
	for _, z in { -14.6, -10.6, -6.8 } do
		for _, x in { -2.7, 2.7 } do
			pole(m, 0.3, 3, v(x, -0.3, z), WOOD, M.Wood)
		end
	end
	part(m, v(2.6, 1.2, 2.6), v(0, 2.4, -7.6), STEEL, M.DiamondPlate)
	part(m, v(1.1, 11, 1.1), v(0, 8, -7.6), rgb(120, 96, 40), M.CorrodedMetal)
	bar(m, v(0, 13, -7.8), v(0, 17.5, 2), 0.9, rgb(120, 96, 40), M.CorrodedMetal)
	bar(m, v(0, 8.5, -7.4), v(0, 15.4, -2.4), 0.45, RUST, M.CorrodedMetal)
	log(m, 0.9, 0.7, v(0, 17.4, 2.2), "X", STEEL, M.Metal, { solid = false })
	bar(m, v(0, 17.6, 2), v(0, 6.2, -8.9), 0.12, BLACK, M.Metal)
	local drum = mover(m, "Drum", "reel", v(0, 5.6, -9))
	drum:SetAttribute("Axis", "X")
	log(drum, 1, 2, v(0, 5.6, -9), "X", STEEL, M.Metal, { solid = false })
	for _, x in { -1.2, 1.2 } do
		log(drum, 1.5, 0.25, v(x, 5.6, -9), "X", DARK, M.Metal, { solid = false })
	end
	part(drum, v(0.3, 2.6, 0.35), v(1.6, 5.6, -9), RED, M.Metal, { solid = false })
	log(drum, 0.22, 1, v(2, 6.7, -9), "X", WOOD, M.Wood, { solid = false })
	part(
		m,
		v(3.4, 3.2, 0.8),
		v(0, 4.2, -9),
		rgb(1, 1, 1),
		M.Metal,
		{ name = "Lever", alpha = 1, solid = false }
	)
	-- the line, the hook and the three things down there
	local line = mover(m, "Line", "line", v(0, 0, 2))
	pole(line, 0.07, 17, v(0, 0.4, 2), rgb(180, 174, 160), M.Fabric, { solid = false })
	chain(
		line,
		{ v(0, 0.6, 2), v(0, -0.6, 2), v(0.5, -1.4, 2), v(1.1, -0.9, 2), v(1, -0.2, 2) },
		0.2,
		0.12,
		STEEL,
		M.Metal
	)
	local boot = mover(line, "Catch", "catch", v(0, 0, 2), 1)
	part(boot, v(1, 2, 1.1), v(0.6, -2, 2), rgb(62, 48, 34), M.Leather, { solid = false })
	part(boot, v(1, 0.9, 2.3), v(0.6, -3.2, 1.5), rgb(62, 48, 34), M.Leather, { solid = false })
	part(boot, v(1.1, 0.25, 2.5), v(0.6, -3.7, 1.5), BLACK, M.Rubber, { solid = false })
	local safe = mover(line, "Catch", "catch", v(0, 0, 2), 2)
	part(safe, v(3, 3, 3), v(0.6, -3, 2), rgb(66, 84, 74), M.Metal, { solid = false })
	log(safe, 0.6, 0.3, v(0.6, -3, 0.4), "Z", BRASS, M.Metal, { solid = false })
	chain(safe, { v(-1, -1.6, 0.6), v(0.6, -3.6, 0.3), v(2.2, -2, 0.6) }, 0.25, 0.2, MOSS, M.Grass)
	local thing = mover(line, "Catch", "catch", v(0, 0, 2), 3)
	ball(thing, v(4.4, 4, 4.4), v(0.4, -3.2, 2), rgb(56, 74, 70), M.SmoothPlastic, { solid = false })
	for i = 0, 5 do
		part(
			thing,
			v(0.35, 1, 0.35),
			v(-1 + i * 0.55, -3.8, 0),
			BONE,
			M.SmoothPlastic,
			{ solid = false, rot = v(12, 0, i * 7 - 18) }
		)
	end
	for _, x in { -0.8, 1.6 } do
		ball(thing, v(0.9, 0.9, 0.9), v(x, -2.2, 0.2), rgb(210, 240, 120), M.Neon, { solid = false })
	end
	for i = 1, 3 do
		slot(m, i, v(0.6, 0.6, 0.6), v(-2 + i, 3.6, -14.8))
	end
	part(m, v(3.8, 0.2, 0.4), v(0, 3.2, -14.8), WOOD, M.Wood, { solid = false })
	for _, x in { -1.6, 1.6 } do
		part(m, v(0.2, 1.6, 0.2), v(x, 2.5, -14.8), WOOD, M.Wood, { solid = false })
	end
	Shapes.lamp(m, v(2.4, 5, -14.4))
	part(m, v(0.25, 3.2, 0.25), v(2.7, 3.4, -14.4), WOOD, M.Wood)
end

---------------------------------------------------------------------------------- 7 AEGIS: the sleeping walker

build.walker = function(m)
	local PAINT, PAINT2 = rgb(150, 154, 150), rgb(200, 122, 40)
	part(m, v(16, 0.7, 14), v(0, 0.35, 1), rgb(100, 102, 104), M.Concrete)
	for i = 0, 7 do
		part(
			m,
			v(1.4, 0.06, 0.7),
			v(-7 + i * 2, 0.74, -5.6),
			if i % 2 == 0 then AMBER else BLACK,
			M.SmoothPlastic,
			{ solid = false, rot = v(0, 30, 0) }
		)
	end
	local w = mover(m, "Walker", "walker", v(0, 0.7, 1))
	for i, x in { -2.6, 2.6 } do
		local leg = mover(w, "Leg", "leg", v(x, 8, 1), i)
		log(leg, 0.9, 1.6, v(x, 8, 1), "X", DARK, M.Metal, { solid = false })
		bar(leg, v(x, 8, 1), v(x, 4.8, 3), 1.2, PAINT, M.Metal)
		log(leg, 0.7, 1.5, v(x, 4.8, 3), "X", DARK, M.Metal, { solid = false })
		bar(leg, v(x, 4.8, 3), v(x, 1.6, 1), 0.9, PAINT, M.Metal)
		bar(leg, v(x + 0.4, 6.6, 2.8), v(x + 0.4, 2.6, 2.2), 0.25, STEEL, M.Metal)
		part(leg, v(2.2, 0.7, 3.6), v(x, 1.1, 0.4), PAINT2, M.Metal, { solid = false })
		for k = -1, 1 do
			part(leg, v(0.5, 0.45, 1.2), v(x + k * 0.7, 0.95, -1.7), DARK, M.Metal, { solid = false })
		end
	end
	part(w, v(4.2, 1.6, 2.6), v(0, 8.4, 1), DARK, M.Metal, { solid = false }) -- hips
	local t = mover(w, "Torso", "torso", v(0, 9.2, 1))
	part(t, v(5.8, 4, 5), v(0, 11.4, 1), PAINT, M.Metal, { solid = false })
	part(t, v(5, 1.2, 5.6), v(0, 13.6, 1), PAINT2, M.Metal, { solid = false })
	part(t, v(3.8, 2, 0.6), v(0, 12, -1.7), rgb(30, 60, 70), M.Glass, { solid = false })
	part(
		t,
		v(3, 0.35, 0.2),
		v(0, 12.2, -2.05),
		rgb(90, 200, 255),
		M.Neon,
		{ solid = false, name = "Glow", light = { 16, 1 } }
	)
	part(t, v(4, 0.6, 1), v(0, 10.2, -1.8), DARK, M.Metal, { solid = false })
	for i, x in { -4.1, 4.1 } do
		log(t, 1.1, 1.6, v(x * 0.88, 12, 1), "X", DARK, M.Metal, { solid = false })
		part(t, v(1.8, 2.2, 4.4), v(x * 1.08, 11.4, 0), PAINT, M.Metal, { solid = false })
		local guns = mover(t, "Gun", "gun", v(x * 1.08, 11.2, -3.6), i)
		for k = 0, 3 do
			local a = k * math.pi / 2
			log(
				guns,
				0.24,
				4,
				v(x * 1.08 + math.cos(a) * 0.45, 11.2 + math.sin(a) * 0.45, -3.8),
				"Z",
				BLACK,
				M.Metal,
				{ solid = false }
			)
		end
		log(guns, 0.8, 0.4, v(x * 1.08, 11.2, -4.8), "Z", STEEL, M.Metal, { solid = false })
		part(
			t,
			v(0.3, 0.3, 0.3),
			v(x * 1.08, 11.2, -6),
			BLACK,
			M.Metal,
			{ solid = false, name = "Muzzle", alpha = 1 }
		)
		pole(t, 0.35, 2.6, v(x * 0.45, 13.4, 3.4), RUST, M.CorrodedMetal, { solid = false })
	end
	bar(t, v(2, 14, 2.4), v(2.8, 18.4, 3), 0.12, DARK, M.Metal)
	for i = 0, 5 do -- the years it slept
		ball(
			t,
			v(1.4 + i % 3 * 0.5, 0.5, 1.4),
			v(-2.4 + i, 14.2 - i % 2 * 0.1, 0.2 + i % 3),
			MOSS,
			M.Grass,
			{ solid = false }
		)
	end
	-- charging post
	part(m, v(3.2, 3, 1.4), v(0, 1.5, -10), DARK, M.Metal)
	part(m, v(3.2, 0.2, 1.8), v(0, 3.1, -10), STEEL, M.Metal, { rot = v(-14, 0, 0) })
	for i = 1, 3 do
		slot(m, i, v(0.6, 1.2, 0.3), v(-1.8 + i * 0.9, 1.7, -10.75))
	end
	part(
		m,
		v(3.6, 3.6, 2),
		v(0, 1.9, -10),
		RED,
		M.SmoothPlastic,
		{ name = "Lever", alpha = 1, solid = false }
	)
	chain(m, { v(1, 0.4, -9.4), v(3, 0.3, -7), v(2, 0.9, -4) }, 0.25, 0.25, BLACK, M.Rubber)
	chain(m, { v(-1, 0.4, -9.4), v(-3.4, 0.3, -7.4), v(-2, 0.9, -4) }, 0.25, 0.25, RED, M.Rubber)
end

---------------------------------------------------------------------------------- 8 Iron Bastion: the railway gun

build.railgun = function(m)
	local GREY = rgb(86, 92, 88)
	for i = 0, 12 do
		part(m, v(7, 0.4, 0.9), v(0, 0.2, -18 + i * 3), WOOD, M.Wood)
	end
	for _, x in { -2.2, 2.2 } do
		part(m, v(0.4, 0.5, 39), v(x, 0.6, 0), RUST, M.CorrodedMetal)
	end
	part(m, v(5.4, 1.4, 25), v(0, 3.1, 1), DARK, M.Metal)
	part(m, v(6.6, 0.3, 26), v(0, 3.9, 1), rgb(70, 72, 72), M.DiamondPlate)
	for i = 0, 7 do
		for _, x in { -2.2, 2.2 } do
			log(m, 1.1, 0.6, v(x, 1.8, -9.4 + i * 3), "X", RUST, M.CorrodedMetal)
		end
	end
	for _, z in { -11.8, 13.8 } do
		for _, x in { -1.8, 1.8 } do
			log(m, 0.5, 1.4, v(x, 3, z), "Z", STEEL, M.Metal)
		end
	end
	-- cradle
	for _, x in { -2.4, 2.4 } do
		part(m, v(0.9, 6, 7), v(x, 7, 4), GREY, M.Metal)
		part(m, v(0.9, 3, 3), v(x, 5.5, -0.6), GREY, M.Metal, { wedge = true })
		log(m, 1.3, 1.3, v(x * 1.05, 9, 4), "X", STEEL, M.Metal)
	end
	local g = mover(m, "Barrel", "barrel", v(0, 9, 4))
	log(g, 1.9, 6, v(0, 9, 6), "Z", GREY, M.Metal, { solid = false })
	log(g, 1.5, 8, v(0, 9, -0.6), "Z", GREY, M.Metal, { solid = false })
	log(g, 1.1, 16, v(0, 9, -12), "Z", GREY, M.Metal, { solid = false })
	log(g, 1.45, 1.6, v(0, 9, -19.4), "Z", DARK, M.Metal, { solid = false })
	log(g, 0.8, 0.2, v(0, 9, -20.25), "Z", BLACK, M.SmoothPlastic, { solid = false, name = "Muzzle" })
	for _, x in { -1.5, 1.5 } do
		log(g, 0.45, 8, v(x, 10.6, 2), "Z", STEEL, M.Metal, { solid = false })
	end
	for i = 0, 2 do -- one ring for every city it was built to erase
		log(g, 1.17, 0.4, v(0, 9, -8 - i * 1.4), "Z", RED, M.Metal, { solid = false })
	end
	log(g, 1.5, 0.8, v(0, 9, 9.3), "Z", BRASS, M.Metal, { solid = false })
	-- loader platform with the crane and the rack
	part(m, v(5, 0.3, 6), v(6.4, 3.9, 9), STEEL, M.DiamondPlate)
	for _, z in { 6.4, 11.6 } do
		part(m, v(0.4, 3.8, 0.4), v(8.6, 2, z), DARK, M.Metal)
	end
	for i = 0, 3 do
		part(m, v(2.6, 0.3, 1), v(6.4, 0.9 + i * 0.85, 15.6 - i * 0.95), STEEL, M.DiamondPlate)
	end
	for i = 1, 3 do
		local at = v(5 + i * 0.95, 4, 11)
		pole(m, 0.4, 2, at, rgb(70, 30, 26), M.Metal, { name = "Slot", solid = false }):SetAttribute("N", i)
	end
	bar(m, v(4.2, 4, 12.6), v(4.2, 13, 12.6), 0.5, RUST, M.CorrodedMetal)
	bar(m, v(4.2, 13, 12.6), v(1.4, 13.6, 9.6), 0.35, RUST, M.CorrodedMetal)
	bar(m, v(1.4, 13.6, 9.6), v(1.4, 11.4, 9.6), 0.1, BLACK, M.Metal)
	lever(m, v(7.6, 0, -6), 90)
	Shapes.sandbags(m, v(9.6, 0, -9), v(9.6, 0, -2), 3)
	Shapes.sandbags(m, v(-6, 0, -8), v(-6, 0, 2), 3)
end

---------------------------------------------------------------------------------- 9 Ashen Reach: the sand worm

build.worm = function(m)
	local ASH = rgb(104, 92, 78)
	pole(m, 15, 0.25, v(0, 0, 0), ASH, M.Sand)
	-- ribs of the one that lies here already
	for i = 0, 5 do
		for _, s in { -1, 1 } do
			local z, h = -9 + i * 3.8, 9 - math.abs(i - 2.5) * 0.9
			chain(m, {
				v(s * 12.6, -0.6, z),
				v(s * 14.6, h * 0.45, z + 0.3),
				v(s * 14, h * 0.85, z + 0.5),
				v(s * 11, h * 1.08, z + 0.4),
				v(s * 8, h, z + 0.2),
			}, 0.55, 0.25, BONE, M.SmoothPlastic, true)
		end
	end
	-- the thumper that calls them
	ring(3, 2.4, function(_, x, z)
		bar(m, v(x, 0, z), v(x * 0.25, 7.4, z * 0.25), 0.4, STEEL, M.Metal, true)
	end)
	pole(m, 0.9, 1.4, v(0, 6.6, 0), DARK, M.Metal)
	pole(m, 1.7, 0.6, v(0, 0.1, 0), STEEL, M.DiamondPlate)
	local p = mover(m, "Piston", "piston", v(0, 3, 0))
	pole(p, 0.35, 4.4, v(0, 2.6, 0), STEEL, M.Metal, { solid = false })
	pole(p, 1.1, 1.3, v(0, 1.6, 0), RUST, M.CorrodedMetal, { solid = false })
	part(m, v(1.6, 1.8, 0.7), v(0, 4, -2.2), RED, M.Metal)
	part(m, v(3, 4, 2.4), v(0, 2.4, -2.4), RED, M.SmoothPlastic, { name = "Lever", alpha = 1, solid = false })
	ball(m, v(0.5, 0.5, 0.5), v(0, 8.3, 0), AMBER, M.Neon, { solid = false, light = { 14, 1 } })
	-- the worm: waits under the sand, comes up where the service sends it
	local w = mover(m, "Worm", "worm", v(0, -26, 0))
	local SKIN, SKIN2 = rgb(142, 104, 82), rgb(116, 78, 62)
	for i = 0, 7 do
		local r = 2.1 + i * 0.16
		local seg = mover(w, "Seg", "seg", v(0, -26 + i * 2.2, 0), i)
		pole(
			seg,
			r,
			2,
			v(0, -26 + i * 2.2, 0),
			if i % 2 == 0 then SKIN else SKIN2,
			M.Slate,
			{ solid = false }
		)
		pole(seg, r + 0.25, 0.6, v(0, -25.2 + i * 2.2, 0), SKIN2, M.Slate, { solid = false })
	end
	local jaw = mover(w, "Maw", "maw", v(0, -8.4, 0))
	pole(jaw, 3, 0.5, v(0, -8.6, 0), rgb(120, 26, 28), M.SmoothPlastic, { solid = false })
	ring(12, 2.4, function(_, x, z, yaw)
		part(
			jaw,
			v(0.45, 1.9, 0.45),
			v(x, -7.2, z),
			BONE,
			M.SmoothPlastic,
			{ solid = false, rot = v(-24, yaw, 0) }
		)
	end)
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.4
		local x, z = math.sin(a), math.cos(a)
		local petal =
			mover(jaw, "Petal", "petal", CFrame.new(x * 2.8, -8.4, z * 2.8) * CFrame.Angles(0, a, 0), i)
		part(
			petal,
			v(3.2, 4, 0.7),
			v(x * 3.2, -6.4, z * 3.2),
			SKIN,
			M.Slate,
			{ solid = false, rot = v(12, math.deg(a), 0) }
		)
		part(
			petal,
			v(2.6, 3.4, 0.2),
			v(x * 2.8, -6.4, z * 2.8),
			rgb(150, 40, 40),
			M.SmoothPlastic,
			{ solid = false, rot = v(12, math.deg(a), 0) }
		)
		part(
			petal,
			v(0.6, 1.8, 0.6),
			v(x * 3.6, -3.8, z * 3.6),
			BONE,
			M.SmoothPlastic,
			{ solid = false, rot = v(4, math.deg(a), 0) }
		)
	end
	part(
		jaw,
		v(1.6, 0.5, 1.6),
		v(0, -8.2, 0),
		rgb(255, 90, 40),
		M.Neon,
		{ solid = false, light = { 18, 1.4 } }
	)
end

return build
