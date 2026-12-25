--!strict
-- Phase E68: models of Config/Adventures: the balloon and its pad, sky lanterns, the map board, the cross and the chest,
-- the float and the fish. Built at the origin, front = -Z, pivot on the ground.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes = require(ReplicatedStorage.Shared.Models.Shapes)
local Kit = require(script.Parent.SurpriseKit) :: any
local Art = require(script.Parent.PropArt)
local part, pole, v, rgb = Shapes.part, Shapes.pole, Shapes.v, Shapes.rgb

local A = {}
local M = Enum.Material
local WOOD, IRON, GOLD, STONE = rgb(112, 78, 48), rgb(44, 46, 50), rgb(240, 190, 70), rgb(120, 116, 110)

local function call(m: Instance, size: Vector3, at: Vector3, name: string): BasePart
	local p = part(m, size, at, GOLD, M.SmoothPlastic, { name = name, alpha = 1, solid = false })
	p.CanQuery = false
	return p
end

function A.pad(tint: Color3): Model
	local m = Instance.new("Model")
	m.Name = "BalloonPad"
	pole(m, 13, 0.5, v(0, 0, 0), STONE, M.Cobblestone, { solid = true })
	pole(m, 11.4, 0.6, v(0, 0, 0), WOOD, M.WoodPlanks, { solid = true })
	Kit.ring(12, 12.2, function(_, x: number, z: number, yaw: number)
		part(m, v(3.4, 0.16, 0.3), v(x, 0.6, z), tint, M.Neon, { rot = v(0, yaw, 0), solid = false })
	end)
	for _, a in { 45, 135, 225, 315 } do
		local x, z = math.sin(math.rad(a)) * 14.5, math.cos(math.rad(a)) * 14.5
		pole(m, 0.3, 6, v(x, 0, z), WOOD, M.Wood, { solid = true })
		part(m, v(0.9, 1.1, 0.9), v(x, 6.4, z), tint, M.Neon, { solid = false, light = { 24, 1.3, tint } })
	end
	for i, p in { v(10, 0, -12), v(12.4, 0, -9.6), v(-11, 0, -11.5) } do
		part(m, v(2, 1.8, 2), p + v(0, 0.9, 0), WOOD, M.WoodPlanks, { solid = true, rot = v(0, i * 25, 0) })
	end
	m.WorldPivot = CFrame.new()
	return m
end

-- the balloon: one mesh for the look, a floor and railings that carry the passengers. PrimaryPart = Base (floor)
function A.balloon(c: any): Model
	local m = Instance.new("Model")
	m.Name = "Balloon"
	local w = c.basket
	local base = part(
		m,
		v(w * 2, 0.6, w * 2),
		v(0, c.floor - 0.3, 0),
		WOOD,
		M.WoodPlanks,
		{ name = "Base", solid = true }
	)
	local art = Art.add(m, "Balloon", CFrame.new(), c.size)
	if art then
		art.Name = "Envelope"
	end
	for _, s in { { 0, -1 }, { 0, 1 }, { 1, 0 }, { -1, 0 } } do
		local size = if s[1] == 0 then v(w * 2 + 1, c.rim, 0.5) else v(0.5, c.rim, w * 2 + 1)
		part(m, size, v(s[1] * (w + 0.1), c.floor + c.rim / 2, s[2] * (w + 0.1)), WOOD, M.SmoothPlastic, {
			name = "Rail",
			alpha = 1,
			solid = true,
		}).CanQuery =
			false
	end
	local burner = part(m, v(1.2, 1, 1.2), v(0, c.floor + 11, 0), IRON, M.Metal, {
		name = "Burner",
		alpha = 1,
		solid = false,
	})
	local fire = Instance.new("Fire")
	fire.Name, fire.Size, fire.Heat, fire.Enabled = "Flame", 6, 18, false
	fire.Parent = burner
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Range, light.Brightness = "Glow", rgb(255, 170, 90), 26, 1.4
	light.Parent = burner
	call(m, v(w * 2 + 4, 8, w * 2 + 4), v(0, 4, 0), "Call")
	m.PrimaryPart = base
	m.WorldPivot = CFrame.new()
	base.PivotOffset = CFrame.new(0, -(c.floor - 0.3), 0)
	return m
end

function A.lantern(tint: Color3): Model
	local m = Instance.new("Model")
	m.Name = "SkyLantern"
	local core = part(m, v(3.2, 4.2, 3.2), v(0, 0, 0), tint, M.Neon, {
		name = "Core",
		alpha = 0.15,
		solid = false,
		light = { 30, 2, tint },
	})
	part(m, v(3.8, 0.5, 3.8), v(0, 2.3, 0), rgb(150, 40, 40), M.Fabric, { solid = false })
	part(m, v(3.8, 0.5, 3.8), v(0, -2.3, 0), rgb(150, 40, 40), M.Fabric, { solid = false })
	part(m, v(0.2, 2.4, 0.2), v(0, -3.6, 0), GOLD, M.Fabric, { solid = false })
	m.PrimaryPart = core
	return m
end

function A.board(): Model
	local m = Instance.new("Model")
	m.Name = "TreasureBoard"
	for _, x in { -2.6, 2.6 } do
		pole(m, 0.28, 6.6, v(x, 0, 0), WOOD, M.Wood, { solid = true })
	end
	part(m, v(6.4, 3.8, 0.4), v(0, 4.3, 0), WOOD, M.WoodPlanks, { solid = true })
	part(m, v(4.8, 2.9, 0.1), v(0, 4.3, -0.27), rgb(214, 190, 140), M.Fabric, { solid = false })
	-- a drawn trail to a red cross
	for i, p in { { -1.7, 3.5 }, { -1, 3.9 }, { -0.4, 4.5 }, { 0.3, 4.4 }, { 0.9, 4.8 } } do
		part(m, v(0.4, 0.12, 0.06), v(p[1], p[2], -0.35), rgb(90, 60, 40), M.Fabric, {
			solid = false,
			rot = v(0, 0, i * 25),
		})
	end
	for _, r in { 45, -45 } do
		part(
			m,
			v(1, 0.2, 0.07),
			v(1.6, 5.1, -0.35),
			rgb(190, 40, 34),
			M.Fabric,
			{ solid = false, rot = v(0, 0, r) }
		)
	end
	part(m, v(7, 0.4, 1.6), v(0, 6.5, 0), rgb(84, 58, 36), M.WoodPlanks, { solid = false })
	part(
		m,
		v(0.8, 1, 0.8),
		v(-3.4, 5.4, -0.4),
		GOLD,
		M.Neon,
		{ solid = false, light = { 18, 1.2, rgb(255, 200, 120) } }
	)
	call(m, v(5, 5, 3), v(0, 3.4, -1.4), "Call")
	m.WorldPivot = CFrame.new()
	return m
end

function A.cross(): Model
	local m = Instance.new("Model")
	m.Name = "TreasureCross"
	pole(m, 3.4, 0.35, v(0, 0, 0), rgb(86, 64, 44), M.Ground, { solid = false })
	for _, r in { 45, -45 } do
		part(
			m,
			v(4.6, 0.3, 0.9),
			v(0, 0.45, 0),
			rgb(196, 42, 36),
			M.Fabric,
			{ solid = false, rot = v(0, r, 0) }
		)
	end
	part(m, v(0.35, 4.6, 0.35), v(2.6, 2.2, 1.6), WOOD, M.Wood, { solid = false, rot = v(10, 0, -12) })
	part(m, v(1.2, 1.5, 0.2), v(2.2, 0.5, 1.2), IRON, M.Metal, { solid = false, rot = v(10, 0, -12) })
	call(m, v(5, 3, 5), v(0, 1.5, 0), "Call")
	m.WorldPivot = CFrame.new()
	return m
end

function A.chest(): Model
	local m = Instance.new("Model")
	m.Name = "TreasureChest"
	part(m, v(4.4, 2, 2.8), v(0, 1, 0), WOOD, M.WoodPlanks, { solid = true })
	part(
		m,
		v(3.9, 0.7, 2.3),
		v(0, 2, 0),
		GOLD,
		M.Neon,
		{ solid = false, light = { 30, 2.4, rgb(255, 205, 90) } }
	)
	part(m, v(4.5, 0.8, 2.9), v(0, 3.1, 1.6), WOOD, M.WoodPlanks, { solid = false, rot = v(-68, 0, 0) })
	for _, x in { -1.7, 1.7 } do
		part(m, v(0.35, 2.1, 2.95), v(x, 1.02, 0), GOLD, M.Metal, { solid = false })
	end
	part(m, v(0.8, 0.9, 0.2), v(0, 1.7, -1.45), GOLD, M.Metal, { solid = false })
	m.WorldPivot = CFrame.new()
	return m
end

function A.float(): BasePart
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Name, p.Size, p.Color, p.Material = "Float", v(0.9, 0.9, 0.9), rgb(226, 60, 50), M.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	return p
end

function A.fish(f: any, boot: boolean): Model
	local m = Instance.new("Model")
	m.Name = "Fish"
	local c, s = rgb(f.color[1], f.color[2], f.color[3]), f.size
	if boot then
		part(m, v(0.7, 0.6, 1.6), v(0, 0, 0), c, M.Leather, { solid = false })
		part(m, v(0.7, 1.3, 0.7), v(0, 0.8, 0.45), c, M.Leather, { solid = false })
	else
		Kit.ball(m, v(s * 0.3, s * 0.42, s), v(0, 0, 0), c, M.SmoothPlastic, { solid = false })
		part(
			m,
			v(0.1, s * 0.5, s * 0.34),
			v(0, 0, s * 0.56),
			c:Lerp(rgb(20, 20, 30), 0.35),
			M.SmoothPlastic,
			{
				solid = false,
				rot = v(45, 0, 0),
			}
		)
		part(m, v(0.1, s * 0.3, s * 0.3), v(0, s * 0.24, 0), c:Lerp(rgb(20, 20, 30), 0.25), M.SmoothPlastic, {
			solid = false,
			rot = v(35, 0, 0),
		})
		for _, x in { -1, 1 } do
			part(
				m,
				v(0.06, 0.16, 0.16),
				v(x * s * 0.13, s * 0.06, -s * 0.34),
				rgb(16, 16, 16),
				M.SmoothPlastic,
				{ solid = false }
			)
		end
	end
	m.WorldPivot = CFrame.new()
	return m
end

return A
