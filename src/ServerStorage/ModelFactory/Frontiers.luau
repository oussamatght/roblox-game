--!strict
-- Phase E67: the pieces of a frontier (Config/Frontiers): the great plaza under its giant, the beacon, the lake's pier.
-- Built at the origin, front (the road) = -Z, pivot on the ground. Shapes are procedural, giants and plants are meshes
-- of ArtLibrary/Props.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes = require(ReplicatedStorage.Shared.Models.Shapes)
local Kit = require(script.Parent.SurpriseKit) :: any
local Art = require(script.Parent.PropArt)
local Kits = require(script.Parent.Kits)
local Wonders = require(script.Parent.Wonders) :: any
local part, pole, v, rgb = Shapes.part, Shapes.pole, Shapes.v, Shapes.rgb

local F = {}
local M = Enum.Material
local STONE, STONE2, EDGE = rgb(146, 142, 134), rgb(118, 114, 108), rgb(92, 90, 86)
local WOOD, IRON = rgb(98, 72, 48), rgb(44, 46, 50)

-- the square: rings of stone, broken walls, lanterns, flower beds, the giant in the middle
function F.plaza(s: any, r: number): Model
	local m = Instance.new("Model")
	m.Name = "Frontier_" .. s.art
	local tint = rgb(s.light[1], s.light[2], s.light[3])
	pole(m, r, 0.4, v(0, 0, 0), EDGE, M.Cobblestone, { name = "Plaza", solid = true })
	pole(m, r - 5, 0.5, v(0, 0, 0), STONE, M.Pavement, { solid = true })
	pole(m, r * 0.62, 0.6, v(0, 0, 0), STONE2, M.Cobblestone, { solid = true })
	-- a glowing line of the land's colour
	Kit.ring(36, r - 5, function(_, x: number, z: number, yaw: number)
		part(m, v(5, 0.12, 0.35), v(x, 0.52, z), tint, M.Neon, { rot = v(0, yaw, 0), solid = false })
	end)
	local art = Art.add(m, s.art, CFrame.new(0, 0.3, 0) * CFrame.Angles(0, math.rad(s.yaw), 0), s.size)
	if art then
		art.Name, art.CanCollide, art.CanQuery = "Giant", true, true
	end
	-- low walls with gaps, open towards the road
	Kit.ring(16, r - 1, function(i: number, x: number, z: number, yaw: number)
		if i == 8 or i == 7 or i == 9 or i % 4 == 1 then
			return -- the way in, and four openings
		end
		local h = 2 + (i * 7 % 5) * 0.5
		part(m, v(17, h, 1.6), v(x, h / 2, z), STONE2, M.Cobblestone, { rot = v(0, yaw, 0), solid = true })
		part(m, v(17.4, 0.4, 2), v(x, h + 0.2, z), EDGE, M.Limestone, { rot = v(0, yaw, 0), solid = true })
	end)
	-- flower beds and lanterns between the walls
	Kit.ring(8, r - 9, function(i: number, x: number, z: number, yaw: number)
		if i == 4 then
			return
		end
		Wonders.plant(m, s.bed, v(x, 0.5, z), yaw, 1.5, tint)
	end)
	for _, a in { 160, 200, 60, 300, 120, 240 } do
		local x, z = math.sin(math.rad(a)) * (r - 14), math.cos(math.rad(a)) * (r - 14)
		Art.add(m, "FlowerLantern", CFrame.new(x, 0.5, z), 6)
		pole(m, 0.4, 13, v(x, 0, z), IRON, M.Metal, { name = "Post", alpha = 1, solid = true })
		local l = part(m, v(1, 1, 1), v(x, 12.4, z), tint, M.Neon, {
			solid = false,
			alpha = 1,
			light = { 42, 1.5, tint },
		})
		l.CastShadow = false
	end
	-- the giant is lit from below
	for _, a in { 20, 200 } do
		local x, z = math.sin(math.rad(a)) * r * 0.55, math.cos(math.rad(a)) * r * 0.55
		local p = part(m, v(2.2, 1, 2.2), v(x, 1, z), IRON, M.Metal, { solid = true })
		local spot = Instance.new("SpotLight")
		spot.Face, spot.Angle, spot.Range, spot.Brightness, spot.Color = Enum.NormalId.Front, 80, 60, 3, tint
		spot.Shadows = false
		p.CFrame = CFrame.lookAt(p.Position, v(0, 30, 0))
		spot.Parent = p
	end
	Wonders.air(m, s.air, v(0, 14, 0), v(r * 1.7, 24, r * 1.7), tint)
	m.WorldPivot = CFrame.new()
	return m
end

-- the beacon: a stone bowl on steps; its fire and beam are shown by FrontierService (attribute State)
function F.beacon(s: any): Model
	local m = Instance.new("Model")
	m.Name = "FrontierBeacon"
	local tint = rgb(s.light[1], s.light[2], s.light[3])
	pole(m, 5, 0.7, v(0, 0, 0), EDGE, M.Cobblestone, { solid = true })
	pole(m, 3.6, 1.4, v(0, 0, 0), STONE, M.Limestone, { solid = true })
	pole(m, 1.1, 4.4, v(0, 1.4, 0), STONE2, M.Slate, { solid = true })
	pole(m, 2.4, 0.9, v(0, 5.6, 0), IRON, M.CorrodedMetal, { solid = true })
	local bowl = part(
		m,
		v(2.6, 0.6, 2.6),
		v(0, 6.7, 0),
		rgb(40, 34, 30),
		M.CrackedLava,
		{ name = "Bowl", solid = false }
	)
	local fire = Instance.new("Fire")
	fire.Name, fire.Size, fire.Heat, fire.Color, fire.Enabled = "Flame", 9, 14, tint, false
	fire.Parent = bowl
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Range, light.Brightness, light.Enabled = "Glow", tint, 50, 2.4, false
	light.Parent = bowl
	local beam = part(m, v(260, 2.2, 2.2), v(0, 137, 0), tint, M.Neon, {
		name = "Beam",
		shape = Enum.PartType.Cylinder,
		rot = v(0, 0, 90),
		alpha = 1,
		solid = false,
	})
	beam.CanQuery, beam.CastShadow = false, false
	local call =
		part(m, v(4, 5, 4), v(0, 3, 0), tint, M.SmoothPlastic, { name = "Call", alpha = 1, solid = false })
	call.CanQuery = false
	m.PrimaryPart = call
	m.WorldPivot = CFrame.new()
	return m
end

-- a gate over the road with the land's name
function F.gate(s: any): Model
	local m = Instance.new("Model")
	m.Name = "FrontierGate"
	local tint = rgb(s.light[1], s.light[2], s.light[3])
	for _, x in { -17, 17 } do
		part(m, v(4.5, 16, 4.5), v(x, 8, 0), STONE2, M.Cobblestone, { solid = true })
		part(m, v(5.4, 1, 5.4), v(x, 16.4, 0), EDGE, M.Limestone, { solid = true })
		part(m, v(1.6, 2, 1.6), v(x, 18, 0), tint, M.Neon, { solid = false, light = { 34, 1.6, tint } })
		part(m, v(3, 6, 0.15), v(x, 9, -2.4), tint, M.Fabric, { solid = false })
	end
	part(m, v(30, 2.2, 2.6), v(0, 14.6, 0), WOOD, M.WoodPlanks, { solid = true })
	Kits.sign(m, CFrame.new(23, 0, 0), "frontier." .. s.art)
	m.WorldPivot = CFrame.new()
	return m
end

-- a pier into the lake (its land end at the origin, running to -Z) with a boat, a bench and a lamp
function F.pier(s: any): Model
	local m = Instance.new("Model")
	m.Name = "Pier"
	local tint = rgb(s.light[1], s.light[2], s.light[3])
	for i = 0, 9 do
		part(
			m,
			v(7, 0.35, 3.7),
			v(0, 0, -i * 4),
			WOOD:Lerp(IRON, (i * 3 % 4) * 0.06),
			M.WoodPlanks,
			{ solid = true, rot = v(0, 0, (i % 3 - 1) * 0.8) }
		)
		if i % 3 == 0 then
			for _, x in { -3.7, 3.7 } do
				pole(m, 0.4, 10, v(x, -8, -i * 4), WOOD, M.Wood, { solid = true })
			end
		end
	end
	part(m, v(4.4, 0.3, 1.4), v(0, 1.4, -35), WOOD, M.WoodPlanks, { solid = true })
	for _, x in { -1.8, 1.8 } do
		part(m, v(0.3, 1.3, 1.2), v(x, 0.7, -35), IRON, M.Metal, { solid = false })
	end
	pole(m, 0.16, 7, v(3.4, 0, -27), IRON, M.Metal, { solid = false })
	part(m, v(0.9, 1.2, 0.9), v(3.4, 7, -27), tint, M.Neon, { solid = false, light = { 26, 1.4, tint } })
	-- a rowing boat tied to it
	local function plank(size: Vector3, at: Vector3, rot: Vector3)
		part(m, size, at, rgb(120, 82, 52), M.WoodPlanks, { solid = false, rot = rot })
	end
	plank(v(3, 0.25, 9), v(-7, -1, -22), v(0, 0, 0))
	plank(v(0.25, 1.5, 9), v(-8.7, -0.4, -22), v(0, 0, 18))
	plank(v(0.25, 1.5, 9), v(-5.3, -0.4, -22), v(0, 0, -18))
	plank(v(3.4, 1.5, 0.25), v(-7, -0.4, -26.6), v(-14, 0, 0))
	plank(v(3.4, 1.5, 0.25), v(-7, -0.4, -17.4), v(14, 0, 0))
	plank(v(3.2, 0.2, 1), v(-7, -0.2, -22), v(0, 0, 0))
	m.WorldPivot = CFrame.new()
	return m
end

-- one tree of a kind, standing at `at`
function F.tree(parent: Instance, kind: string, at: CFrame, scale: number, tint: Color3)
	if kind == "Pine" then
		Kits.tree(parent, at, scale)
		return
	end
	local m = Instance.new("Model")
	m.Name = "FrontierTree"
	if kind == "DeadOak" or kind == "DeadBirch" then
		Art.add(m, kind, CFrame.new(), if kind == "DeadOak" then 15 * scale else 10 * scale)
		pole(m, 0.7 * scale, 8, v(0, 0, 0), WOOD, M.Wood, { name = "Trunk", alpha = 1, solid = true })
	else
		Wonders.plant(m, kind, v(0, 0, 0), 0, scale * 1.25, tint)
	end
	m.WorldPivot = CFrame.new()
	m:PivotTo(at)
	m.Parent = parent
end

return F
