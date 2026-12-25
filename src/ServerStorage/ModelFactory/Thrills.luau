--!strict
-- Phase E69: models of Config/Thrills: the watchtower with its zip line, the landing target, the race board, and the two
-- things a player carries: the parachute and the zip handle (welded, massless, no collisions; origin = the player's
-- root, front = -Z).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes = require(ReplicatedStorage.Shared.Models.Shapes)
local Logic = require(ReplicatedStorage.Shared.Logic.Thrills)
local part, pole, bar, v, rgb = Shapes.part, Shapes.pole, Shapes.bar, Shapes.v, Shapes.rgb

local T = {}
local M = Enum.Material
local WOOD, DARKWOOD, IRON = rgb(118, 84, 54), rgb(84, 58, 38), rgb(52, 55, 60)
local WHITE, RED, GOLD = rgb(236, 232, 222), rgb(186, 44, 38), rgb(240, 190, 70)

local function call(m: Instance, size: Vector3, at: Vector3, name: string)
	local p = part(m, size, at, GOLD, M.SmoothPlastic, { name = name, alpha = 1, solid = false })
	p.CanQuery = false
end

-- the whole line in the land's frame (the giant stands at 0, 0, 0)
function T.zip(c: any, tint: Color3): Model
	local m = Instance.new("Model")
	m.Name = "ZipLine"
	local x, z, h = c.tower[1], c.tower[2], c.height
	local at = v(x, 0, z)
	-- four leaning legs with crosses between them
	local function leg(sx: number, sz: number, y: number): Vector3
		local w = 7 - 2.4 * (y / h)
		return at + v(sx * w, y, sz * w)
	end
	local corners = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
	for i, k in corners do
		bar(m, leg(k[1], k[2], -1), leg(k[1], k[2], h), 1.1, WOOD, M.Wood, true)
		local q = corners[i % 4 + 1]
		for s = 0, 2 do
			local y0, y1 = 3 + s * 13, 14 + s * 13
			bar(m, leg(k[1], k[2], y0), leg(q[1], q[2], y1), 0.45, DARKWOOD, M.Wood, false)
			bar(m, leg(q[1], q[2], y0), leg(k[1], k[2], y1), 0.45, DARKWOOD, M.Wood, false)
		end
	end
	part(m, v(13, 0.8, 13), at + v(0, h - 0.4, 0), WOOD, M.WoodPlanks, { solid = true, name = "Floor" })
	-- which side the line leaves: that one stays open
	local top, low = Logic.zipEnds(c)
	local dir = ((low - top) * v(1, 0, 1)).Unit
	for _, s in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		if dir:Dot(v(s[1], 0, s[2])) < 0.5 then
			local along = s[1] == 0
			for _, y in { 1.6, 3.2 } do
				part(
					m,
					if along then v(13, 0.35, 0.35) else v(0.35, 0.35, 13),
					at + v(s[1] * 6.4, h + y, s[2] * 6.4),
					DARKWOOD,
					M.Wood,
					{ solid = true }
				)
			end
		end
	end
	-- roof posts, roof, lamp, flag
	for _, k in corners do
		part(m, v(0.7, 9.5, 0.7), at + v(k[1] * 5.9, h + 4.7, k[2] * 5.9), WOOD, M.Wood, { solid = true })
	end
	for i, s in { 15, 11, 7, 3 } do
		part(m, v(s, 0.9, s), at + v(0, h + 9.6 + i * 0.85, 0), RED:Lerp(DARKWOOD, 0.25), M.WoodPlanks, {
			solid = i == 1,
		})
	end
	part(
		m,
		v(0.9, 1.1, 0.9),
		at + v(-4, h + 7.6, 4),
		tint,
		M.Neon,
		{ solid = false, light = { 34, 1.6, tint } }
	)
	part(m, v(0.25, 7, 0.25), at + v(0, h + 16, 0), IRON, M.Metal, { solid = false })
	part(m, v(4.2, 2.4, 0.12), at + v(2.2, h + 18, 0), tint, M.Fabric, { solid = false })
	-- a ladder for those who like to climb
	local ladder = Instance.new("TrussPart")
	ladder.Name, ladder.Size = "Ladder", v(2, h + 2, 2)
	ladder.Color, ladder.Material, ladder.Anchored = IRON, M.Metal, true
	ladder.CFrame = CFrame.new(at - dir * 7.6 + v(0, (h + 2) / 2, 0))
	ladder.Parent = m
	-- the winch that pulls you up, and its prompt
	part(m, v(2.4, 1.6, 1.6), at + v(4.4, 0.8, -8.4), IRON, M.Metal, { solid = true })
	pole(m, 0.7, 0.4, at + v(4.4, 1.6, -8.4), GOLD, M.Metal, { solid = false })
	bar(m, at + v(4.4, 1.6, -8.4), at + v(4.4, h, -5.4), 0.14, IRON, M.Metal, false)
	call(m, v(3, 3, 3), at + v(4.4, 2.4, -8.4), "ZipUp")
	call(m, v(3, 3, 3), at + dir * 4 + v(0, h + 3, 0), "ZipGo")
	-- the cable
	local up = v(0, c.hang, 0)
	bar(m, top + up, low + up, 0.22, IRON, M.Metal, false)
	bar(m, top + up, at + v(0, h + 10, 0) - dir * 6, 0.22, IRON, M.Metal, false)
	-- its end: two poles and straw to stop on
	local side = v(-dir.Z, 0, dir.X)
	for _, k in { -1, 1 } do
		local foot = low * v(1, 0, 1) + dir * 5 + side * k * 4
		pole(m, 0.5, c.line + 2, foot, WOOD, M.Wood, { solid = true })
	end
	bar(
		m,
		low * v(1, 0, 1) + dir * 5 - side * 4 + v(0, c.line + 1, 0),
		low * v(1, 0, 1) + dir * 5 + side * 4 + v(0, c.line + 1, 0),
		0.6,
		WOOD,
		M.Wood,
		false
	)
	for k = -1, 1 do
		local straw = pole(
			m,
			1.5,
			2.8,
			low * v(1, 0, 1) + dir * 8 + side * k * 3,
			rgb(206, 170, 92),
			M.Fabric,
			{ solid = true }
		)
		straw.Name = "Straw"
	end
	m.WorldPivot = CFrame.new()
	return m
end

-- painted rings on the ground, best in the middle
function T.target(c: any, tint: Color3): Model
	local m = Instance.new("Model")
	m.Name = "ChuteTarget"
	local colors = { GOLD, WHITE, RED }
	pole(m, c.rings[#c.rings].r + 1, 0.3, v(0, 0, 0), rgb(120, 116, 110), M.Concrete, { solid = true })
	for i = #c.rings, 1, -1 do
		local k = #c.rings - i
		pole(m, c.rings[i].r, 0.12, v(0, 0.3 + k * 0.12, 0), colors[i], M.SmoothPlastic, { solid = true })
	end
	for i = 0, 5 do
		local a = i / 6 * 2 * math.pi
		local at = v(math.cos(a), 0, math.sin(a)) * (c.rings[#c.rings].r + 1.6)
		pole(m, 0.2, 3, at, IRON, M.Metal, { solid = false })
		part(
			m,
			v(0.7, 0.8, 0.7),
			at + v(0, 3.3, 0),
			tint,
			M.Neon,
			{ solid = false, light = { 16, 1.2, tint } }
		)
	end
	m.WorldPivot = CFrame.new()
	return m
end

-- start board of the race: a chequered banner between two poles, a stopwatch, a row of tyres
function T.rally(tint: Color3): Model
	local m = Instance.new("Model")
	m.Name = "RallyBoard"
	for _, x in { -4.4, 4.4 } do
		pole(m, 0.35, 9, v(x, 0, 0), IRON, M.Metal, { solid = true })
		part(m, v(0.8, 0.8, 0.8), v(x, 9.4, 0), tint, M.Neon, { solid = false, light = { 20, 1.3, tint } })
	end
	for i = 0, 7 do
		for r = 0, 1 do
			part(
				m,
				v(1.1, 1.1, 0.16),
				v(-3.85 + i * 1.1, 7.2 + r * 1.1, 0),
				if (i + r) % 2 == 0 then WHITE else rgb(26, 26, 28),
				M.Fabric,
				{ solid = false }
			)
		end
	end
	part(m, v(4.6, 2.8, 0.4), v(0, 3.6, 0), WOOD, M.WoodPlanks, { solid = true })
	pole(m, 0.3, 2.4, v(0, 0, 0), WOOD, M.Wood, { solid = true })
	local clock = part(m, v(0.2, 2.1, 2.1), v(0, 3.6, -0.28), WHITE, M.SmoothPlastic, {
		solid = false,
		shape = Enum.PartType.Cylinder,
		rot = v(0, 90, 0),
	})
	clock.Name = "Clock"
	part(m, v(0.14, 0.9, 0.1), v(0, 3.95, -0.42), RED, M.SmoothPlastic, { solid = false })
	part(
		m,
		v(0.12, 0.6, 0.1),
		v(0.22, 3.5, -0.42),
		IRON,
		M.SmoothPlastic,
		{ solid = false, rot = v(0, 0, 60) }
	)
	for _, x in { -6.6, 6.6 } do
		for i = 0, 2 do
			pole(m, 1.2, 0.8, v(x, i * 0.8, 0), rgb(30, 30, 32), M.Rubber, { solid = true })
		end
	end
	call(m, v(5, 5, 3), v(0, 3.2, -1.4), "Call")
	m.WorldPivot = CFrame.new()
	return m
end

local function carried(m: Model, root: BasePart)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, true
			d:SetAttribute("OwnView", true) -- CameraController hides the rest of the body in first person
			d.CFrame = root.CFrame * d.CFrame
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = root, d
			w.Parent = d
			d.Anchored = false
		end
	end
end

-- the canopy: seven panels in a bow, lines to the shoulders
function T.chute(tint: Color3, root: BasePart?): Model
	local m = Instance.new("Model")
	m.Name = "Parachute"
	local n, r = 7, 9
	for i = 1, n do
		local a = math.rad(-66 + (i - 1) * 22)
		local at = v(math.sin(a) * r, 5 + math.cos(a) * r, 0)
		part(m, v(3.7, 0.3, 7.4), at, if i % 2 == 0 then WHITE else tint, M.Fabric, {
			rot = v(0, 0, -math.deg(a)),
			solid = false,
		})
		part(m, v(3.6, 0.9, 0.3), at + v(0, -0.3, -3.6), if i % 2 == 0 then tint else WHITE, M.Fabric, {
			rot = v(0, 0, -math.deg(a)),
			solid = false,
		})
		if i % 2 == 1 then
			for _, z in { -3, 3 } do
				bar(m, at + v(0, 0, z), v(if a < 0 then -0.9 else 0.9, 1.6, 0), 0.08, IRON, M.Fabric, false)
			end
		end
	end
	if root then
		carried(m, root)
	end
	return m
end

-- the wheel on the cable with a grip under it
function T.handle(c: any, root: BasePart?): Model
	local m = Instance.new("Model")
	m.Name = "ZipHandle"
	part(m, v(0.5, 1, 1.4), v(0, c.hang, 0), GOLD, M.Metal, { solid = false })
	bar(m, v(0, c.hang, 0), v(0, c.hang - 2.4, 0), 0.16, IRON, M.Metal, false)
	part(m, v(2.6, 0.24, 0.24), v(0, c.hang - 2.4, 0), IRON, M.Metal, { solid = false })
	if root then
		carried(m, root)
	end
	return m
end

return T
