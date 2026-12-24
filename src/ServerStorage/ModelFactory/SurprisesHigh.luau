--!strict
-- Phase E63: the surprises of worlds 10 to 18. Rules and piece names: SurprisesLow.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes = require(ReplicatedStorage.Shared.Models.Shapes)
local part, pole, log, bar, v, rgb = Shapes.part, Shapes.pole, Shapes.log, Shapes.bar, Shapes.v, Shapes.rgb
local Kit = require(script.Parent.SurpriseKit)
local mover, ring, ball, chain, lever, slot = Kit.mover, Kit.ring, Kit.ball, Kit.chain, Kit.lever, Kit.slot

local M = Enum.Material
local DARK, STEEL, RUST, BLACK, WHITE =
	rgb(44, 46, 50), rgb(104, 110, 116), rgb(122, 68, 42), rgb(18, 18, 20), rgb(222, 218, 208)
local WOOD, PLANK, _, GOLD, RED =
	rgb(84, 60, 40), rgb(128, 98, 66), rgb(112, 110, 104), rgb(214, 168, 62), rgb(166, 36, 34)
local BONE, AMBER, _, MOSS, BRASS =
	rgb(214, 204, 178), rgb(255, 176, 60), rgb(56, 44, 34), rgb(74, 92, 48), rgb(176, 132, 62)

local build: { [string]: (Model) -> () } = {}

---------------------------------------------------------------------------------- 10 Underline: the 00:13 train

build.ghosttrain = function(m)
	for i = 0, 12 do
		part(m, v(6.4, 0.35, 0.8), v(-2, 0.18, -18 + i * 3), WOOD, M.Wood)
	end
	for _, x in { -4, 0 } do
		part(m, v(0.35, 0.5, 38), v(x, 0.55, 0), STEEL, M.Metal)
	end
	-- platform with tactile strip, clock and bench
	part(m, v(8, 2, 36), v(7, 1, 0), rgb(96, 96, 98), M.Concrete)
	part(m, v(0.9, 0.08, 36), v(3.6, 2.04, 0), rgb(210, 170, 50), M.Pebble, { solid = false })
	for _, z in { -11, 11 } do
		pole(m, 0.35, 10, v(9.6, 2, z), DARK, M.Metal)
		part(m, v(7, 0.35, 5), v(7.6, 12, z), rgb(58, 74, 78), M.Metal)
		part(
			m,
			v(4, 0.25, 0.5),
			v(6.6, 11.7, z),
			rgb(200, 230, 255),
			M.Neon,
			{ solid = false, light = { 20, 0.9 }, name = "Glow" }
		)
	end
	bar(m, v(9.6, 11, -2), v(6.4, 11, -2), 0.25, DARK, M.Metal)
	log(m, 1.5, 0.6, v(5.4, 10.6, -2), "Z", DARK, M.Metal, { solid = false })
	log(m, 1.3, 0.7, v(5.4, 10.6, -2), "Z", WHITE, M.SmoothPlastic, { solid = false })
	part(m, v(0.14, 0.9, 0.08), v(5.4, 11, -2.4), BLACK, M.SmoothPlastic, { solid = false })
	part(
		m,
		v(0.14, 1.1, 0.08),
		v(5.8, 10.9, -2.4),
		BLACK,
		M.SmoothPlastic,
		{ solid = false, rot = v(0, 0, -78) }
	)
	pole(m, 0.35, 8.6, v(9.6, 2, -2), DARK, M.Metal)
	part(m, v(1.8, 0.3, 6), v(9.4, 3.4, 3), PLANK, M.WoodPlanks)
	for i = 0, 3 do
		local s = part(
			m,
			v(1.8, 0.5, 1.2),
			v(7 + i % 2 * 0.2, 0.25 + i * 0.5, -21.6 + i * 1.1),
			rgb(96, 96, 98),
			M.Concrete
		)
		s.Size = v(6, 0.5, 1.2)
	end
	-- the train itself (alive only when it runs: the client fades it in)
	local t = mover(m, "Train", "train", v(-2, 0, 0))
	local BODY, BAND = rgb(52, 66, 74), rgb(150, 40, 36)
	part(t, v(5, 0.6, 27), v(-2, 1.5, 0), DARK, M.Metal, { solid = false })
	for i = 0, 3 do
		for _, x in { -4, 0 } do
			log(t, 0.9, 0.5, v(x, 1, -10 + i * 6.6), "X", BLACK, M.Metal, { solid = false })
		end
	end
	part(t, v(5.2, 2.8, 27), v(-2, 3.2, 0), BODY, M.Metal, { solid = false })
	part(t, v(5.3, 0.4, 27.1), v(-2, 4.4, 0), BAND, M.Metal, { solid = false })
	part(t, v(5.2, 1, 27), v(-2, 7.7, 0), BODY, M.Metal, { solid = false })
	part(t, v(4.4, 0.5, 26), v(-2, 8.4, 0), DARK, M.Metal, { solid = false })
	for i = 0, 6 do
		for _, x in { -4.4, 0.4 } do
			part(t, v(0.4, 2.8, 0.6), v(x, 5.9, -13 + i * 4.33), BODY, M.Metal, { solid = false })
		end
	end
	part(
		t,
		v(4.4, 2.6, 25),
		v(-2, 5.9, 0),
		rgb(150, 210, 230),
		M.Neon,
		{ solid = false, name = "Ghost", alpha = 0.75 }
	)
	part(t, v(4.8, 6.4, 0.5), v(-2, 5, -13.6), BODY, M.Metal, { solid = false })
	part(t, v(3.6, 2, 0.2), v(-2, 6.2, -13.9), rgb(20, 28, 34), M.Glass, { solid = false })
	for _, x in { -3.6, -0.4 } do
		log(
			t,
			0.45,
			0.3,
			v(x, 3.2, -13.9),
			"Z",
			rgb(200, 240, 255),
			M.Neon,
			{ solid = false, name = "Glow", light = { 30, 1.6 } }
		)
	end
	for i = 0, 1 do
		local door = mover(t, "Door", "door", v(0.7, 5, -5 + i * 10), i + 1)
		part(door, v(0.25, 5, 1.8), v(0.75, 4.8, -5.9 + i * 10), rgb(70, 88, 96), M.Metal, { solid = false })
		part(
			door,
			v(0.28, 1.8, 1.1),
			v(0.76, 6, -5.9 + i * 10),
			rgb(160, 220, 240),
			M.Glass,
			{ solid = false }
		)
	end
	for i = 0, 6 do -- passengers
		local z = -11 + i * 3.6
		pole(t, 0.55, 2.4, v(-3 + i % 2 * 1.6, 4.6, z), BLACK, M.SmoothPlastic, { solid = false })
		ball(t, v(0.95, 0.95, 0.95), v(-3 + i % 2 * 1.6, 7.3, z), BLACK, M.SmoothPlastic, { solid = false })
	end
	-- signal lever on the platform
	local l = lever(m, v(7.4, 2, -9), 0)
	l:SetAttribute("High", true)
	pole(m, 0.2, 7, v(3.2, 0, -19.4), DARK, M.Metal)
	for i = 1, 3 do
		slot(m, i, v(0.7, 0.7, 0.4), v(3.2, 7.6 - i * 0.9, -19.7))
	end
end

---------------------------------------------------------------------------------- 11 Ashfall Quarry: the giant geode

build.geode = function(m)
	local CRUST = rgb(70, 62, 58)
	local HUES =
		{ rgb(170, 90, 240), rgb(110, 120, 255), rgb(220, 90, 210), rgb(120, 200, 255), rgb(190, 120, 255) }
	-- the broken shell: a bowl of slabs, open to the front
	ring(12, 8.6, function(i, x, z, yaw)
		if i >= 5 and i <= 7 then
			return -- the gap you walk in through
		end
		local h = 7 + (i * 5) % 4
		part(m, v(5.2, h, 2.8), v(x, h / 2 - 0.6, z), CRUST, M.Slate, { rot = v(-12, yaw, (i * 7) % 9 - 4) })
		part(
			m,
			v(4.4, h * 0.8, 0.5),
			v(x * 0.83, h / 2 - 0.3, z * 0.83),
			rgb(60, 44, 84),
			M.Basalt,
			{ rot = v(-12, yaw, 0), solid = false }
		)
		for k = 0, 2 do
			local s = 0.6 + (i + k) % 3 * 0.35
			local p = part(
				m,
				v(s, s * 3, s),
				v(x * 0.76, 1.4 + k * 2, z * 0.76) + v((k - 1) * z * 0.12, 0, (1 - k) * x * 0.12),
				HUES[(i + k) % 5 + 1],
				M.Glass,
				{
					alpha = 0.2,
					solid = false,
				}
			)
			p.CFrame *= CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(
				math.rad(-58),
				0,
				math.rad(k * 20 - 20)
			)
		end
	end)
	pole(m, 8.8, 0.3, v(0, 0, 0), rgb(58, 44, 74), M.Basalt)
	-- five singing crystals and the heart
	for i, q in
		{ { -4.4, 2.4, 5.4 }, { 4.6, 2, 6 }, { -3.4, -3.6, 4.4 }, { 3.6, -3.2, 4.8 }, { 0, 5.2, 7.4 } }
	do
		local at = v(q[1], q[3] / 2, q[2])
		local t = mover(m, "Target", "crystal", v(q[1], 0, q[2]), i)
		local core = part(
			t,
			v(1.7, q[3], 1.7),
			at,
			HUES[i],
			M.Neon,
			{ solid = true, name = "Core", rot = v(8, i * 40, -6), alpha = 0.1, light = { 15, 1.1 } }
		)
		t.PrimaryPart = core
		for k = 0, 4 do
			local a = k * 1.256 + i
			local s = q[3] * (0.35 + k % 3 * 0.14)
			part(
				t,
				v(0.8, s, 0.8),
				v(q[1] + math.sin(a) * 1.4, s * 0.42, q[2] + math.cos(a) * 1.4),
				HUES[i],
				M.Glass,
				{
					solid = false,
					alpha = 0.15,
					rot = v(math.cos(a) * 24, 45, -math.sin(a) * 24),
				}
			)
		end
	end
	local heart = mover(m, "Heart", "heart", v(0, 3.4, 0))
	for k = 0, 2 do
		part(
			heart,
			v(1.7, 1.7, 1.7),
			v(0, 3.4, 0),
			rgb(255, 220, 140),
			M.Glass,
			{ solid = false, alpha = 0.3, rot = v(k * 45, k * 30, 45) }
		)
	end
	ball(heart, v(1.1, 1.1, 1.1), v(0, 3.4, 0), AMBER, M.Neon, { solid = false, light = { 16, 1 } })
	-- the crew's drill, left in a hurry
	part(m, v(3, 1.4, 4), v(9, 1.6, -12), AMBER, M.Metal, { rot = v(0, 24, 0) })
	for _, x in { -1, 1 } do
		log(m, 0.7, 4.2, v(9 + x, 0.7, -12), "Z", BLACK, M.Rubber)
	end
	bar(m, v(8.4, 2.2, -13.6), v(5.4, 4, -9.4), 0.5, STEEL, M.Metal)
	bar(m, v(5.4, 4, -9.4), v(4.6, 4.4, -8.2), 0.25, DARK, M.Metal)
	lever(m, v(0, 0, -13.5))
end

---------------------------------------------------------------------------------- 12 Hollow Creek: the wishing well

build.well = function(m)
	for row = 0, 2 do
		ring(12, 3.6, function(i, _, _, yaw)
			local a = math.rad(yaw + row * 15)
			part(
				m,
				v(2, 1.1, 1.2),
				v(math.sin(a) * 3.6, 0.5 + row * 1.05, math.cos(a) * 3.6),
				rgb(100 + (i * 7 + row * 5) % 22, 100, 94),
				M.Cobblestone,
				{
					rot = v(0, yaw + row * 15, 0),
				}
			)
		end)
	end
	pole(m, 3, 0.15, v(0, 0.35, 0), rgb(10, 22, 20), M.Glass, { name = "Water", solid = false })
	for _, x in { -3.9, 3.9 } do
		part(m, v(0.7, 9, 0.7), v(x, 4.5, 0), WOOD, M.Wood)
		bar(m, v(x, 7.4, 0), v(x * 0.62, 9.4, 0), 0.4, WOOD, M.Wood)
	end
	for i = 0, 3 do
		for _, s in { -1, 1 } do
			part(
				m,
				v(10, 0.25, 1.35),
				v(0, 11.2 - i * 0.72, s * (0.55 + i * 1.05)),
				if i % 2 == 0 then rgb(74, 58, 44) else rgb(92, 72, 52),
				M.WoodPlanks,
				{
					rot = v(s * 35, 0, i % 2 * 0.8),
				}
			)
		end
	end
	local drum = mover(m, "Drum", "reel", v(0, 7.8, 0))
	drum:SetAttribute("Axis", "X")
	log(drum, 0.45, 7.4, v(0, 7.8, 0), "X", PLANK, M.Wood, { solid = false })
	log(drum, 0.75, 1.6, v(0, 7.8, 0), "X", rgb(170, 150, 110), M.Fabric, { solid = false })
	bar(drum, v(4.5, 7.8, 0), v(4.5, 6.6, 0), 0.25, DARK, M.Metal)
	log(drum, 0.16, 0.9, v(4.9, 6.6, 0), "X", WOOD, M.Wood, { solid = false })
	bar(m, v(0.4, 7.8, -0.7), v(0.4, 4.6, -0.7), 0.12, rgb(170, 150, 110), M.Fabric)
	pole(m, 0.75, 1.4, v(0.4, 3.3, -0.7), PLANK, M.WoodPlanks, { solid = false })
	log(m, 0.08, 1.4, v(0.4, 4.6, -0.7), "X", DARK, M.Metal, { solid = false })
	-- what lives in it: a pale hand that rises
	local h = mover(m, "Hand", "hand", v(0, -10, 0))
	local SKIN, SKIN2 = rgb(172, 176, 160), rgb(134, 138, 124)
	chain(h, { v(0, -16, 0.4), v(0.2, -13, 0), v(0, -10.4, 0) }, 0.95, 0.75, SKIN, M.SmoothPlastic)
	ball(h, v(2.8, 3, 1.2), v(0, -9, 0), SKIN, M.SmoothPlastic, { solid = false })
	for i = 0, 3 do
		local x = -1.05 + i * 0.7
		local f = mover(h, "Finger", "finger", v(x, -7.9, 0), i + 1)
		local len = 1.5 - math.abs(i - 1.5) * 0.16
		chain(f, { v(x, -8, 0), v(x * 1.15, -8 + len, -0.1) }, 0.34, 0.3, SKIN, M.SmoothPlastic)
		ball(f, v(0.72, 0.72, 0.72), v(x * 1.15, -8 + len, -0.1), SKIN2, M.SmoothPlastic, { solid = false })
		chain(
			f,
			{ v(x * 1.15, -8 + len, -0.1), v(x * 1.22, -8 + len * 1.9, -0.5) },
			0.28,
			0.22,
			SKIN,
			M.SmoothPlastic
		)
		part(
			f,
			v(0.3, 0.7, 0.16),
			v(x * 1.22, -7.8 + len * 1.95, -0.72),
			BLACK,
			M.SmoothPlastic,
			{ solid = false, rot = v(14, 0, 0) }
		)
	end
	local th = mover(h, "Finger", "finger", v(1.3, -9.4, 0), 5)
	chain(th, { v(1.2, -9.6, 0), v(2.2, -8.7, -0.3), v(2.5, -7.6, -0.7) }, 0.4, 0.28, SKIN, M.SmoothPlastic)
	part(h, v(1, 0.18, 1), v(0, -8.4, -0.8), GOLD, M.Metal, { solid = false, name = "Coin" })
	-- pumpkins, coins, a warning nobody read
	for i, q in { { -5, -3.6, 1.7 }, { -6, -1.8, 1.2 }, { 5.4, 3, 1.5 } } do
		ball(
			m,
			v(q[3], q[3] * 0.8, q[3]),
			v(q[1], q[3] * 0.38, q[2]),
			rgb(206, 106, 30),
			M.SmoothPlastic,
			{ solid = false }
		)
		pole(m, 0.1, 0.4, v(q[1], q[3] * 0.74, q[2]), MOSS, M.Wood, { solid = false })
		if i == 1 then
			part(
				m,
				v(0.9, 0.2, 0.1),
				v(q[1], 0.5, q[2] - 0.82),
				AMBER,
				M.Neon,
				{ solid = false, light = { 8, 0.8 } }
			)
		end
	end
	for i = 0, 5 do
		pole(m, 0.22, 0.07, v(-1.8 + i * 0.75, 3.18, -3.6 + i % 2 * 0.3), GOLD, M.Metal, { solid = false })
	end
	part(m, v(0.35, 4, 0.35), v(6.6, 2, -4), WOOD, M.Wood, { rot = v(0, 0, 6) })
	part(m, v(3, 1.3, 0.2), v(6.4, 3.6, -4.2), PLANK, M.Wood, { solid = false, rot = v(0, 0, -7) })
	part(m, v(8, 4.4, 8), v(0, 2.2, 0), RED, M.SmoothPlastic, { name = "Lever", alpha = 1, solid = false })
end

---------------------------------------------------------------------------------- 13 Genesis Biolabs: subject 13

build.plant = function(m)
	local LEAF, LEAF2, FLESH = rgb(62, 112, 44), rgb(44, 82, 40), rgb(168, 44, 72)
	pole(m, 8, 0.5, v(0, 0, 0), rgb(190, 194, 196), M.Metal)
	pole(m, 6.4, 0.6, v(0, 0.3, 0), rgb(52, 40, 30), M.Ground)
	ring(16, 7.6, function(i, x, z, yaw) -- the dome it broke
		if i % 5 ~= 2 then
			local h = 2 + (i * 3) % 5 * 1.4
			part(
				m,
				v(2.6, h, 0.15),
				v(x, h / 2 + 0.4, z),
				rgb(160, 214, 200),
				M.Glass,
				{ alpha = 0.55, rot = v(-5, yaw, 0) }
			)
		end
		if i % 4 == 0 then
			part(m, v(0.35, 9, 0.35), v(x, 4.8, z), STEEL, M.Metal, { rot = v(-5, yaw, 0) })
		end
	end)
	ring(8, 4, function(i, x, z, yaw) -- leaves on the ground
		part(
			m,
			v(2, 0.2, 5.4),
			v(x, 1.2 + i % 2 * 0.3, z),
			if i % 2 == 0 then LEAF else LEAF2,
			M.Grass,
			{ rot = v(16, yaw, i % 3 * 6 - 6), solid = false }
		)
	end)
	ring(6, 7.6, function(i, x, z)
		local s = 1.5 + i % 2 * 0.4
		chain(
			m,
			{ v(x * 0.4, 0.8, z * 0.4), v(x, 0.9, z), v(x * s + z * 0.2, 0.3, z * s) },
			0.45,
			0.18,
			LEAF2,
			M.Grass
		)
	end)
	-- stem, then the head on it
	chain(m, { v(0, 0.4, 2.4), v(0, 4, 3.4), v(0, 7.4, 2.4), v(0, 9.2, 0.2) }, 1.15, 0.8, LEAF, M.Grass)
	for i = 0, 5 do
		part(
			m,
			v(0.2, 0.9, 0.2),
			v((i % 2 * 2 - 1) * 0.9, 2 + i * 1.1, 3 - math.abs(i - 2) * 0.25),
			BONE,
			M.SmoothPlastic,
			{ solid = false, rot = v(0, 0, (i % 2 * 2 - 1) * -60) }
		)
	end
	local head = mover(m, "Head", "trap", v(0, 9.2, 0.2))
	for _, s in { 1, -1 } do
		local jaw = mover(head, "Jaw", if s > 0 then "jawUp" else "jawDown", v(0, 9.2, 0.2))
		ball(jaw, v(6.2, 1.9, 6.4), v(0, 9.2 + s * 0.8, -3), LEAF, M.Grass, { solid = false })
		ball(jaw, v(5.4, 1.2, 5.6), v(0, 9.2 + s * 0.35, -3.1), FLESH, M.SmoothPlastic, { solid = false })
		for i = 0, 8 do
			local a = -1.25 + i * 0.3125
			part(
				jaw,
				v(0.35, 1.7, 0.35),
				v(math.sin(a) * 3, 9.2 - s * 0.2, -3 - math.cos(a) * 3.1),
				BONE,
				M.SmoothPlastic,
				{
					solid = false,
					rot = v(-s * 16, -math.deg(a), 0),
				}
			)
		end
	end
	chain(
		head,
		{ v(0, 9.1, -1), v(0, 8.9, -4), v(0.4, 7.8, -6.6), v(0.2, 6.6, -7.2) },
		0.45,
		0.25,
		rgb(200, 70, 100),
		M.SmoothPlastic
	)
	for i = 0, 6 do
		ball(
			head,
			v(0.5, 0.5, 0.5),
			v(-2 + i * 0.66, 11 - math.abs(i - 3) * 0.12, -2 + i % 3),
			rgb(190, 240, 90),
			M.Neon,
			{ solid = false, name = "Glow" }
		)
	end
	-- feeding console and warning lamps
	part(m, v(3, 3, 1.4), v(0, 1.5, -13.4), rgb(200, 204, 206), M.Metal)
	part(
		m,
		v(2.6, 1.4, 0.2),
		v(0, 3.6, -13.6),
		rgb(60, 170, 90),
		M.Neon,
		{ rot = v(-12, 0, 0), solid = false }
	)
	for i = 1, 4 do
		slot(m, i, v(0.45, 0.45, 0.2), v(-1.5 + i * 0.6, 2.4, -14.15))
	end
	part(m, v(3.4, 4, 2), v(0, 2, -13.6), RED, M.SmoothPlastic, { name = "Lever", alpha = 1, solid = false })
	pole(m, 0.9, 2.2, v(5, 0, -12.6), rgb(90, 170, 70), M.Metal)
	pole(m, 0.9, 2.2, v(6.4, 0, -11.4), rgb(90, 170, 70), M.Metal)
end

---------------------------------------------------------------------------------- 14 Stormcrest Isle: the storm organ

build.organ = function(m)
	part(m, v(18, 0.8, 7), v(0, 0.4, 5), rgb(120, 122, 124), M.Marble)
	part(m, v(20, 0.5, 9), v(0, 0.2, 4.6), rgb(96, 98, 102), M.Slate)
	for i = 0, 10 do
		local x = -7.5 + i * 1.5
		local h = 18 - math.abs(i - 5) * 1.9
		pole(m, 0.62, h, v(x, 1, 6.4), BRASS, M.Metal)
		pole(m, 0.75, 0.4, v(x, 1 + h - 0.4, 6.4), GOLD, M.Metal, { solid = false })
		part(m, v(0.75, 0.5, 0.2), v(x, 3.4, 5.76), BLACK, M.SmoothPlastic, { solid = false })
	end
	part(m, v(17, 0.8, 1), v(0, 6.6, 5.6), WOOD, M.Wood)
	part(m, v(17, 2.4, 2), v(0, 2, 4.6), rgb(70, 48, 36), M.Wood)
	part(m, v(8, 0.4, 1.8), v(0, 3.2, 3.4), rgb(70, 48, 36), M.Wood)
	for i = 0, 13 do
		part(
			m,
			v(0.5, 0.15, 1.2),
			v(-3.6 + i * 0.55, 3.45, 3.2),
			if i % 3 == 1 then BLACK else WHITE,
			M.SmoothPlastic,
			{ solid = false }
		)
	end
	for _, x in { -9.2, 9.2 } do -- wind vanes that feed it
		pole(m, 0.35, 12, v(x, 0, 8), DARK, M.Metal)
		local r = mover(m, "Vane", "spin", v(x, 12.4, 7.4), 1)
		r:SetAttribute("Axis", "Z")
		r:SetAttribute("Speed", x / 5)
		for k = 0, 3 do
			local a = k * math.pi / 2
			part(
				r,
				v(0.9, 3.4, 0.12),
				v(x + math.sin(a) * 2, 12.4 + math.cos(a) * 2, 7.4),
				rgb(214, 208, 190),
				M.Fabric,
				{ solid = false, rot = v(0, 25, -math.deg(a)) }
			)
		end
	end
	-- four storm stones to play it with
	for i, q in
		{
			{ -8, -4, rgb(230, 70, 60) },
			{ -2.8, -7.6, rgb(240, 190, 60) },
			{ 2.8, -7.6, rgb(80, 200, 110) },
			{ 8, -4, rgb(80, 150, 255) },
		} :: { any }
	do
		pole(m, 1.7, 0.6, v(q[1], 0, q[2]), rgb(120, 122, 124), M.Marble)
		pole(m, 1.1, 2.2, v(q[1], 0.6, q[2]), rgb(96, 98, 102), M.Slate)
		local stone = mover(m, "Stone", "stone", v(q[1], 4.3, q[2]), i)
		part(
			stone,
			v(1.3, 1.3, 1.3),
			v(q[1], 4.3, q[2]),
			q[3],
			M.Glass,
			{ solid = false, alpha = 0.15, rot = v(45, 0, 35), name = "Gem" }
		)
		part(
			m,
			v(2.6, 4.6, 2.6),
			v(q[1], 2.8, q[2]),
			q[3],
			M.SmoothPlastic,
			{ name = "Pad", alpha = 1, solid = false }
		):SetAttribute("N", i)
	end
	lever(m, v(0, 0, -1.6))
end

---------------------------------------------------------------------------------- 15 Ironvale: the lightning tower

build.tesla = function(m)
	part(m, v(14, 0.8, 14), v(0, 0.4, 0), rgb(110, 108, 102), M.Concrete)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			bar(m, v(x * 5, 0.8, z * 5), v(x * 1.8, 19, z * 1.8), 0.7, STEEL, M.Metal, true)
		end
	end
	for i = 0, 3 do
		local y = 4 + i * 4.4
		local r = 5 - (y - 0.8) * 0.176
		for _, s in { -1, 1 } do
			bar(m, v(-r, y, s * r), v(r, y, s * r), 0.35, RUST, M.CorrodedMetal)
			bar(m, v(s * r, y, -r), v(s * r, y, r), 0.35, RUST, M.CorrodedMetal)
			bar(m, v(-r, y, s * r), v(r * 0.85, y + 4.2, s * r * 0.85), 0.22, RUST, M.CorrodedMetal)
		end
	end
	pole(m, 1.6, 17, v(0, 1, 0), rgb(70, 60, 54), M.Metal)
	for i = 0, 12 do
		pole(m, 1.85, 0.5, v(0, 3 + i * 1.15, 0), rgb(186, 108, 60), M.Metal, { solid = false })
	end
	pole(m, 2.6, 0.5, v(0, 18.6, 0), DARK, M.Metal)
	-- the crown: a ring of balls that turns and hums
	local c = mover(m, "Crown", "spin", v(0, 22, 0), 1)
	c:SetAttribute("Axis", "Y")
	c:SetAttribute("Speed", 1.4)
	ring(14, 4, function(_, x, z, yaw)
		log(c, 1.05, 2, v(x, 22, z), "X", rgb(200, 206, 212), M.Metal, { solid = false }).CFrame = CFrame.new(
			x,
			22,
			z
		) * CFrame.Angles(0, math.rad(yaw), 0)
	end)
	for i = 0, 2 do
		part(c, v(8, 0.3, 0.3), v(0, 22, 0), STEEL, M.Metal, { solid = false, rot = v(0, i * 60, 0) })
	end
	pole(m, 0.4, 5.4, v(0, 19, 0), STEEL, M.Metal, { solid = false })
	ball(
		m,
		v(1.9, 1.9, 1.9),
		v(0, 25, 0),
		rgb(120, 190, 255),
		M.Neon,
		{ solid = false, name = "Coil", light = { 34, 1.6 } }
	)
	-- four small coils around it
	for i, q in { { -10, -8 }, { 10, -8 }, { -10, 9 }, { 10, 9 } } do
		pole(m, 1.2, 0.6, v(q[1], 0, q[2]), rgb(110, 108, 102), M.Concrete)
		for k = 0, 4 do
			pole(
				m,
				0.75 - k * 0.07,
				0.55,
				v(q[1], 0.7 + k * 0.7, q[2]),
				if k % 2 == 0 then rgb(186, 108, 60) else DARK,
				M.Metal,
				{ solid = k < 2 }
			)
		end
		ball(m, v(1, 1, 1), v(q[1], 4.6, q[2]), rgb(120, 190, 255), M.Neon, { solid = false, name = "Node" }):SetAttribute(
			"N",
			i
		)
		chain(
			m,
			{ v(q[1] * 0.9, 0.5, q[2] * 0.9), v(q[1] * 0.6, 0.35, q[2] * 0.7), v(q[1] * 0.4, 1, q[2] * 0.4) },
			0.22,
			0.22,
			BLACK,
			M.Rubber
		)
	end
	-- the big switch, far from the ring
	lever(m, v(0, 0, -15))
	part(m, v(3.4, 1.1, 0.3), v(0, 5.4, -14.6), AMBER, M.Metal, { solid = false })
	for i = 1, 4 do
		slot(m, i, v(0.5, 0.5, 0.2), v(-1.5 + i * 0.6, 5.4, -14.85))
	end
	for _, x in { -1.5, 1.5 } do
		part(m, v(0.2, 5, 0.2), v(x, 2.8, -14.5), DARK, M.Metal, { solid = false })
	end
end

---------------------------------------------------------------------------------- 16 Blackgate: the warden's vault

build.vault = function(m)
	local CONC, IRON = rgb(108, 108, 106), rgb(92, 98, 104)
	-- a bunker room with the door in front
	part(m, v(18, 0.6, 15), v(0, 0.3, 6), CONC, M.Concrete)
	part(m, v(18, 12, 1.4), v(0, 6.3, 13), CONC, M.Concrete)
	for _, x in { -8.3, 8.3 } do
		part(m, v(1.4, 12, 14), v(x, 6.3, 6), CONC, M.Concrete)
		part(m, v(4.2, 12, 1.6), v(x * 0.82, 6.3, -1), CONC, M.Concrete)
	end
	part(m, v(18, 1, 15.6), v(0, 12.7, 6), rgb(88, 88, 86), M.Concrete)
	part(m, v(10, 1.6, 1.6), v(0, 11.5, -1), CONC, M.Concrete)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		part(
			m,
			v(1.1, 1.1, 0.5),
			v(math.cos(a) * 5.2, 5.9 + math.sin(a) * 5.2, -1.9),
			IRON,
			M.Metal,
			{ solid = false, rot = v(0, 0, math.deg(a)) }
		)
	end
	-- the round door: hinge at its left edge
	local d = mover(m, "Door", "vaultdoor", v(-5, 6, -1.6))
	log(d, 4.9, 1.8, v(0, 6, -1.6), "Z", IRON, M.Metal, { solid = false })
	log(d, 4.2, 0.4, v(0, 6, -2.6), "Z", rgb(120, 126, 132), M.DiamondPlate, { solid = false })
	log(d, 1.5, 0.6, v(0, 6, -2.9), "Z", DARK, M.Metal, { solid = false })
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2 + 0.2
		log(
			d,
			0.42,
			1,
			v(math.cos(a) * 3.5, 6 + math.sin(a) * 3.5, -2.8),
			"Z",
			BRASS,
			M.Metal,
			{ solid = false }
		)
	end
	local w = mover(d, "Wheel", "wheel", v(0, 6, -3.6))
	for i = 0, 2 do
		log(w, 0.16, 4.2, v(0, 6, -3.6), "X", STEEL, M.Metal, { solid = false }).CFrame = CFrame.new(
			0,
			6,
			-3.6
		) * CFrame.Angles(0, 0, i * math.pi / 3)
	end
	ring(12, 1, function(_, x, z)
		part(
			w,
			v(1.1, 0.28, 0.28),
			v(x * 2.05, 6 + z * 2.05, -3.6),
			STEEL,
			M.Metal,
			{ solid = false, rot = v(0, 0, math.deg(math.atan2(-x, z))) }
		)
	end)
	local wall =
		part(m, v(10, 11, 1), v(0, 6, -0.9), IRON, M.Metal, { alpha = 1, solid = true, name = "Seal" })
	wall.CanQuery = false
	-- what the warden kept
	for i = 0, 14 do
		part(
			m,
			v(1.5, 0.55, 0.8),
			v(-4.6 + i % 5 * 1.65, 0.9 + math.floor(i / 5) * 0.6, 9.4),
			GOLD,
			M.Metal,
			{ solid = false, rot = v(0, i * 11 % 9 - 4, 0) }
		)
	end
	Shapes.crate(m, v(5.6, 0.6, 9), 2.6, rgb(75, 83, 50), 12)
	Shapes.crate(m, v(5.4, 3.2, 9.2), 1.8, rgb(110, 90, 60), -14)
	part(m, v(4, 0.3, 0.3), v(0, 11.9, 6), rgb(255, 226, 170), M.Neon, { solid = false, light = { 18, 1 } })
	-- the drill in front of it
	local at = v(0, 0, -7.4)
	for _, o in { v(-2.4, 0, -1.8), v(2.4, 0, -1.8), v(0, 0, 1.6) } do
		bar(m, at + o, at + v(0, 5.4, 0), 0.35, AMBER, M.Metal, true)
	end
	part(m, v(2, 1.9, 3.2), at + v(0, 6, 0), rgb(150, 110, 40), M.Metal)
	part(m, v(1.4, 0.5, 1.2), at + v(0, 7.2, -0.4), DARK, M.Metal)
	local bit = mover(m, "Bit", "spin", at + v(0, 6, 2.6), 1)
	bit:SetAttribute("Axis", "Z")
	bit:SetAttribute("Speed", 16)
	bit:SetAttribute("OnlyOn", true)
	log(bit, 0.4, 3, at + v(0, 6, 2.6), "Z", STEEL, M.Metal, { solid = false })
	for i = 0, 4 do
		part(
			bit,
			v(1.1, 0.18, 0.3),
			at + v(0, 6, 1.6 + i * 0.5),
			DARK,
			M.Metal,
			{ solid = false, rot = v(0, 0, i * 48) }
		)
	end
	part(m, v(0.4, 0.4, 0.4), at + v(0, 6, 4.2), AMBER, M.Neon, { solid = false, alpha = 1, name = "Sparks" })
	part(
		m,
		v(4, 5, 4.4),
		at + v(0, 4.4, -0.6),
		RED,
		M.SmoothPlastic,
		{ name = "Lever", alpha = 1, solid = false }
	)
	for i = 1, 4 do
		slot(m, i, v(0.3, 0.3, 0.15), at + v(-0.75 + i * 0.3, 6.3, -1.65))
	end
	-- the crew that tried before
	for i, x in { -5.4, 5 } do
		part(
			m,
			v(1.1, 0.7, 2.6),
			v(x, 0.4, -10 + i),
			rgb(200, 110, 40),
			M.Fabric,
			{ solid = false, rot = v(0, 30 * i, 0) }
		)
		ball(m, v(0.8, 0.8, 0.8), v(x + 0.6, 0.5, -11.8 + i), BONE, M.SmoothPlastic, { solid = false })
	end
end

---------------------------------------------------------------------------------- 17 Saltmere: the arms in the pool

build.kraken = function(m)
	pole(m, 13, 0.4, v(0, 0, 0), rgb(120, 110, 86), M.Sand)
	pole(m, 11, 0.2, v(0, 0.35, 0), rgb(10, 34, 44), M.Glass, { solid = false, name = "Water" })
	ring(14, 12.4, function(i, x, z, yaw)
		part(
			m,
			v(5, 1.2 + i % 4 * 0.6, 2.4),
			v(x, 0.4, z),
			rgb(70, 78 + i % 3 * 6, 76),
			M.Slate,
			{ rot = v(i * 17 % 16 - 8, yaw, i % 2 * 9) }
		)
	end)
	-- half a fishing boat
	for i = 0, 4 do
		for _, s in { -1, 1 } do
			local w = 3 - i * 0.55
			bar(
				m,
				v(s * (w + 0.4), 1 + i * 0.6, 11 - i * 2.4),
				v(s * w, 3.8 + i * 0.8, 9 - i * 2.4),
				0.4,
				WOOD,
				M.Wood,
				true
			)
			part(
				m,
				v(0.4, 2.6, 2.7),
				v(s * (w + 0.1), 2.4 + i * 0.7, 10 - i * 2.4),
				if i % 2 == 0 then rgb(110, 50, 44) else rgb(134, 124, 106),
				M.WoodPlanks,
				{ rot = v(14, s * 12, s * -14) }
			)
		end
	end
	bar(m, v(0, 2, 9), v(2.6, 14, 7), 0.6, WOOD, M.Wood)
	bar(m, v(-1.2, 10, 7.6), v(5, 11, 7.4), 0.3, WOOD, M.Wood)
	part(
		m,
		v(4.2, 4.6, 0.12),
		v(1.8, 8, 7.2),
		rgb(190, 184, 166),
		M.Fabric,
		{ solid = false, rot = v(6, 0, -9) }
	)
	-- five arms, eight joints each (the client bends them)
	local SKIN, SKIN2 = rgb(112, 58, 84), rgb(214, 150, 160)
	for i = 1, 5 do
		local a = math.rad(-120 + (i - 1) * 60)
		local at = v(math.sin(a) * 7.4, 0, -math.cos(a) * 7.4)
		local t = mover(m, "Target", "tentacle", at, i)
		for k = 0, 7 do
			local r = 1.35 - k * 0.145
			local seg = mover(t, "Joint", "joint", at + v(0, k * 1.9, 0), k)
			pole(
				seg,
				r,
				2.1,
				at + v(0, k * 1.9, 0),
				SKIN,
				M.SmoothPlastic,
				{ solid = false, name = if k == 2 then "Core" else "Skin" }
			)
			for q = 0, 1 do
				ball(
					seg,
					v(r * 0.8, r * 0.8, 0.35),
					at + v(0, k * 1.9 + 0.5 + q * 0.95, -r * 0.95),
					SKIN2,
					M.SmoothPlastic,
					{ solid = false }
				)
			end
		end
	end
	-- and what they belong to
	local e = mover(m, "Eye", "kraken", v(0, -3.4, 0))
	ball(e, v(8, 4.6, 8), v(0, -3.8, 0), SKIN, M.SmoothPlastic, { solid = false })
	ball(e, v(3.4, 2.2, 3.4), v(0, -2, 0), rgb(236, 214, 110), M.Neon, { solid = false })
	part(e, v(0.6, 0.5, 2.6), v(0, -0.95, 0), BLACK, M.SmoothPlastic, { solid = false })
	-- the bell that calls it
	for _, x in { -1.5, 1.5 } do
		part(m, v(0.45, 5.4, 0.45), v(x, 2.7, -17), WOOD, M.Wood)
	end
	part(m, v(4, 0.5, 0.6), v(0, 5.5, -17), WOOD, M.Wood)
	local b = mover(m, "Bell", "bell", v(0, 5.2, -17))
	for i, q in { { 0.5, 0.5, 4.7 }, { 0.8, 0.6, 4.1 }, { 1, 0.6, 3.5 }, { 1.25, 0.25, 3.3 } } do
		pole(b, q[1], q[2], v(0, q[3], -17), if i == 4 then GOLD else BRASS, M.Metal, { solid = false })
	end
	ball(b, v(0.5, 0.5, 0.5), v(0, 3.1, -17), DARK, M.Metal, { solid = false })
	part(m, v(3, 5, 2), v(0, 2.6, -17), RED, M.SmoothPlastic, { name = "Lever", alpha = 1, solid = false })
end

---------------------------------------------------------------------------------- 18 Umbra: the mirrors that lie

build.mirrors = function(m)
	pole(m, 13, 0.4, v(0, 0, 0), rgb(26, 24, 34), M.Marble)
	pole(m, 6.4, 0.15, v(0, 0.35, 0), rgb(70, 50, 110), M.Marble, { solid = false })
	ring(6, 10, function(i, x, z, yaw)
		local cf = CFrame.new(x, 0.4, z) * CFrame.Angles(0, math.rad(yaw), 0) -- its +Z looks outwards
		local n = i + 1
		local function p(
			parent: Instance,
			size: Vector3,
			off: Vector3,
			c: Color3,
			mat: Enum.Material,
			o: any?,
			rz: number?
		): BasePart
			local d = part(parent, size, off, c, mat, o)
			d.CFrame = cf * CFrame.new(off) * CFrame.Angles(0, 0, math.rad(rz or 0))
			return d
		end
		for _, s in { -1, 1 } do
			p(m, v(0.7, 10, 0.9), v(s * 2.7, 5, 0), rgb(60, 46, 34), M.Wood)
			p(m, v(0.35, 9, 0.2), v(s * 2.3, 5, -0.5), GOLD, M.Metal, { solid = false })
		end
		p(m, v(6.1, 0.8, 1.1), v(0, 0.4, 0), rgb(60, 46, 34), M.Wood)
		p(m, v(6.1, 1, 1), v(0, 10, 0), rgb(60, 46, 34), M.Wood)
		p(m, v(1.8, 1.8, 0.7), v(0, 10.9, 0), GOLD, M.Metal, { solid = false }, 45)
		p(m, v(4.8, 9, 0.25), v(0, 5.2, 0.35), rgb(20, 20, 30), M.SmoothPlastic, { solid = true })
		p(
			m,
			v(4.8, 9, 0.1),
			v(0, 5.2, -0.62),
			rgb(150, 150, 190),
			M.Glass,
			{ solid = false, alpha = 0.72, name = "Glass" }
		)
		-- the figure in it
		local f = mover(m, "Figure", "figure", cf * CFrame.new(0, 0.8, -0.1), n)
		local BODY = rgb(120, 116, 150)
		p(f, v(1.5, 2.1, 0.45), v(0, 3.9, -0.1), BODY, M.SmoothPlastic, { solid = false, name = "Body" })
		for _, s in { -1, 1 } do
			p(
				f,
				v(0.6, 2.4, 0.45),
				v(s * 0.42, 1.7, -0.1),
				BODY,
				M.SmoothPlastic,
				{ solid = false, name = "Body" }
			)
			local arm =
				mover(f, "Arm", if s > 0 then "armR" else "armL", cf * CFrame.new(s * 1.05, 4.8, -0.1), n)
			p(
				arm,
				v(0.5, 2.2, 0.42),
				v(s * 1.05, 3.8, -0.1),
				BODY,
				M.SmoothPlastic,
				{ solid = false, name = "Body" }
			)
		end
		local hd = mover(f, "Skull", "skull", cf * CFrame.new(0, 5, -0.1), n)
		local skull =
			p(hd, v(1.1, 1.2, 0.5), v(0, 5.65, -0.1), BODY, M.SmoothPlastic, { solid = false, name = "Body" })
		for _, s in { -1, 1 } do
			p(hd, v(0.2, 0.2, 0.15), v(s * 0.24, 5.75, -0.4), WHITE, M.Neon, { solid = false, name = "Look" })
		end
		p(m, v(5, 9, 3), v(0, 5, -1.4), RED, M.SmoothPlastic, { name = "Pad", alpha = 1, solid = false }):SetAttribute(
			"N",
			n
		)
	end)
	-- the lantern in the middle
	pole(m, 1.5, 0.6, v(0, 0.4, 0), rgb(60, 56, 80), M.Marble)
	pole(m, 0.5, 2.6, v(0, 1, 0), rgb(60, 56, 80), M.Marble)
	part(m, v(1.6, 0.25, 1.6), v(0, 3.7, 0), GOLD, M.Metal, { solid = false })
	part(
		m,
		v(1, 1.5, 1),
		v(0, 4.6, 0),
		rgb(180, 130, 255),
		M.Neon,
		{ solid = false, name = "Lantern", light = { 26, 1.3 } }
	)
	part(m, v(1.6, 0.3, 1.6), v(0, 5.5, 0), GOLD, M.Metal, { solid = false })
	for i = 1, 4 do
		local a = i * math.pi / 2
		slot(m, i, v(0.4, 0.4, 0.4), v(math.sin(a) * 1.2, 1.3, math.cos(a) * 1.2))
	end
	part(m, v(3.4, 5.4, 3.4), v(0, 3, 0), RED, M.SmoothPlastic, { name = "Lever", alpha = 1, solid = false })
end

return build
