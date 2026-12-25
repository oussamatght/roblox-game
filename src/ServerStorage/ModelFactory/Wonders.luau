--!strict
-- Phase E65: the landmark plazas and the flowering groves (Config/Wonders). Shapes from Shared/Models/Shapes, the large
-- pieces and plants are meshes of ArtLibrary/Props. Built at the origin: front = -Z, pivot on the ground.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes = require(ReplicatedStorage.Shared.Models.Shapes)
local Kit = require(script.Parent.SurpriseKit) :: any
local Art = require(script.Parent.PropArt)
local part, pole, v, rgb = Shapes.part, Shapes.pole, Shapes.v, Shapes.rgb

local W = {}
local M = Enum.Material
local STONE, STONE2, EDGE = rgb(150, 146, 136), rgb(122, 118, 110), rgb(96, 94, 90)
local WOOD, IRON, EARTH = rgb(104, 74, 46), rgb(44, 46, 50), rgb(72, 54, 40)

-- what floats in the air: texture, colours, count per second, size, speed, drift, how long, glow
local AIR: { [string]: any } = {
	petals = { c = rgb(255, 186, 205), rate = 7, size = 0.42, speed = 1.2, fall = -1.4, life = 9, glow = 0.1 },
	embers = { c = rgb(255, 140, 50), rate = 8, size = 0.22, speed = 2, fall = 1.6, life = 5, glow = 1 },
	fireflies = { c = rgb(255, 232, 130), rate = 5, size = 0.3, speed = 0.8, fall = 0.15, life = 8, glow = 1 },
	snow = { c = rgb(240, 248, 255), rate = 12, size = 0.28, speed = 0.8, fall = -1.1, life = 9, glow = 0.3 },
	motes = { c = rgb(200, 220, 255), rate = 7, size = 0.26, speed = 0.6, fall = 0.6, life = 8, glow = 1 },
	bubbles = { c = rgb(190, 240, 255), rate = 6, size = 0.5, speed = 0.8, fall = 1.1, life = 7, glow = 0.4 },
}
-- longest side of each plant mesh, its trunk (radius) when you can bump into it
local PLANT: { [string]: { len: number, trunk: number? } } = {
	Cherry = { len = 13, trunk = 0.8 },
	Willow = { len = 14, trunk = 1 },
	Pine = { len = 15, trunk = 0.7 },
	DeadOak = { len = 15, trunk = 0.7 },
	DeadBirch = { len = 10, trunk = 0.6 },
	Shrooms = { len = 4.2 },
	Flowers = { len = 5 },
	Ferns = { len = 5 },
}

-- a cluster of crystals: the amethyst mesh in the colour of the place
local function crystals(m: Instance, at: Vector3, color: Color3, yaw: number, big: number)
	Art.add(
		m,
		"Amethyst",
		CFrame.new(at - v(0, big * 0.2, 0)) * CFrame.Angles(0, math.rad(yaw), 0),
		big,
		Vector3.new(color.R / 0.78, color.G / 0.6, color.B / 0.95)
	)
end

function W.knows(kind: string): boolean
	return kind == "Crystals" or PLANT[kind] ~= nil
end

-- one plant; meshes are cheap, a trunk is an invisible post
function W.plant(m: Instance, kind: string, at: Vector3, yaw: number, scale: number, tint: Color3)
	if kind == "Crystals" then
		crystals(m, at, tint, yaw, 4 * scale)
		return
	end
	local def = PLANT[kind]
	Art.add(m, kind, CFrame.new(at) * CFrame.Angles(0, math.rad(yaw), 0), def.len * scale)
	if def.trunk then
		pole(m, def.trunk * scale, 7, at, WOOD, M.Wood, { name = "Trunk", alpha = 1, solid = true })
	end
end

function W.air(m: Instance, kind: string, at: Vector3, size: Vector3, tint: Color3): BasePart
	local a = AIR[kind]
	local box = part(m, size, at, a.c, M.SmoothPlastic, { name = "Air", alpha = 1, solid = false })
	box.CanQuery, box.CastShadow = false, false
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(if kind == "motes" then a.c:Lerp(tint, 0.7) else a.c)
	e.Rate, e.Lifetime = a.rate, NumberRange.new(a.life * 0.6, a.life)
	e.Speed, e.SpreadAngle = NumberRange.new(a.speed * 0.4, a.speed), Vector2.new(180, 180)
	e.Acceleration = v(0.12, a.fall * 0.12, 0.08)
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-60, 60)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.15, a.size),
		NumberSequenceKeypoint.new(0.85, a.size),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.LightEmission, e.LightInfluence = a.glow, 1 - a.glow
	e.Parent = box
	return box
end

local function bench(m: Instance, at: Vector3, yaw: number)
	local rot = CFrame.new(at) * CFrame.Angles(0, math.rad(yaw), 0)
	local function put(size: Vector3, off: Vector3, color: Color3, mat: Enum.Material, tilt: number?)
		local p = part(m, size, v(0, 0, 0), color, mat, { solid = size.X > 3 })
		p.CFrame = rot * CFrame.new(off) * CFrame.Angles(math.rad(tilt or 0), 0, 0)
	end
	put(v(5, 0.25, 1.6), v(0, 1.5, 0), WOOD, M.WoodPlanks)
	put(v(5, 1.3, 0.22), v(0, 2.4, 0.85), WOOD, M.WoodPlanks, 12)
	for _, x in { -2, 2 } do
		put(v(0.35, 1.5, 1.5), v(x, 0.75, 0), IRON, M.Metal)
	end
end

local function lantern(m: Instance, at: Vector3, yaw: number, color: Color3)
	Art.add(m, "FlowerLantern", CFrame.new(at) * CFrame.Angles(0, math.rad(yaw), 0), 3.4)
	pole(m, 0.3, 8, at, IRON, M.Metal, { name = "Post", alpha = 1, solid = true })
	local l = part(m, v(0.6, 0.6, 0.6), at + v(0, 7.4, 0), color, M.Neon, {
		solid = false,
		alpha = 1,
		light = { 22, 1.3, color },
	})
	l.CastShadow = false
end

-- small stones that circle the landmark (AmbientController turns parts tagged Spin on the client)
local function orbit(m: Instance, y: number, r: number, color: Color3)
	Kit.ring(6, r, function(i: number, x: number, z: number, yaw: number)
		local p = part(m, v(0.5, 1.5, 0.5), v(x, y + (i % 3) * 1.4, z), color, M.Neon, {
			name = "OrbitStone",
			rot = v(20, yaw, 15),
			solid = false,
		})
		p.CastShadow = false
		p:SetAttribute("SpinPivot", CFrame.new(0, y, 0))
		p:SetAttribute("SpinRPM", 1.6)
		CollectionService:AddTag(p, "Spin")
	end)
end

function W.build(s: any): Model
	local m = Instance.new("Model")
	m.Name = "Wonder_" .. s.art
	local tint = rgb(s.light[1], s.light[2], s.light[3])
	-- the plaza: three rings of stone, a round step under the landmark, a path to the front
	pole(m, 15.5, 0.35, v(0, 0, 0), EDGE, M.Cobblestone, { name = "Plaza", solid = true })
	pole(m, 14.6, 0.45, v(0, 0, 0), STONE, M.Pavement, { solid = true })
	pole(m, 10.6, 0.5, v(0, 0, 0), STONE2, M.Cobblestone, { solid = true })
	pole(m, 9.4, 1.1, v(0, 0, 0), STONE, M.Limestone, { solid = true })
	part(m, v(7, 0.4, 9), v(0, 0.2, -18), STONE2, M.Cobblestone, { name = "Path", solid = true })
	-- glowing line around the step
	Kit.ring(24, 9.55, function(_, x: number, z: number, yaw: number)
		part(m, v(1.5, 0.16, 0.14), v(x, 0.95, z), tint, M.Neon, { rot = v(0, yaw, 0), solid = false })
	end)
	local size = Art.size(s.art, s.size) or v(s.size, s.size, s.size)
	Art.add(m, s.art, CFrame.new(0, 1.1, 0), s.size)
	-- the landmark stops people and bullets with one simple body
	local body = pole(
		m,
		math.min(size.X, size.Z) * 0.32,
		math.min(size.Y * 0.8, 24),
		v(0, 1.1, 0),
		STONE,
		M.Slate,
		{ name = "Body", alpha = 1, solid = true }
	)
	body.CastShadow = false
	local up = part(m, v(1, 1, 1), v(0, math.min(size.Y, 20) * 0.6, -8), tint, M.SmoothPlastic, {
		name = "Glow",
		alpha = 1,
		solid = false,
		light = { 34, 1.6, tint },
	})
	up.CanQuery = false
	-- gardens: four beds between the paths, with trees behind and benches that look at the landmark
	for i, a in { 48, 132, 228, 312 } do
		local x, z = math.sin(math.rad(a)), -math.cos(math.rad(a))
		pole(m, 3, 0.75, v(x * 13, 0, z * 13), EDGE, M.Rock, { solid = true })
		pole(m, 2.6, 0.9, v(x * 13, 0, z * 13), EARTH, M.Ground, { solid = true })
		W.plant(m, s.bed, v(x * 13, 0.85, z * 13), a * 3, 1, tint)
		if s.tree and i > 1 and i < 4 then
			W.plant(m, s.tree, v(x * 18, 0, z * 18), a, 1 + (i % 2) * 0.15, tint)
		elseif not s.tree then
			crystals(m, v(x * 18, 0, z * 18), tint, a, 7)
		end
	end
	bench(m, v(13, 0.45, 0), 90)
	bench(m, v(-13, 0.45, 0), -90)
	for _, x in { -4.4, 4.4 } do
		lantern(m, v(x, 0, -15.4), 0, tint)
		lantern(m, v(x * 2.2, 0, 12.6), 180, tint)
	end
	if s.air == "motes" then
		orbit(m, 6, math.max(size.X, size.Z) * 0.55 + 1, tint)
	end
	W.air(m, s.air, v(0, 7, 0), v(32, 12, 32), tint)
	m.WorldPivot = CFrame.new(0, 0, 0)
	return m
end

-- a small flowering grove: a tree, three beds, something in the air
function W.grove(s: any, seed: number): Model
	local rng = Random.new(seed)
	local m = Instance.new("Model")
	m.Name = "Grove"
	local tint = rgb(s.light[1], s.light[2], s.light[3])
	if s.tree then
		W.plant(m, s.tree, v(0, 0, 0), rng:NextInteger(0, 359), rng:NextNumber(0.85, 1.3), tint)
	else
		crystals(m, v(0, 0, 0), tint, rng:NextInteger(0, 359), rng:NextNumber(7, 11))
	end
	for i = 1, 3 do
		local a = i * 2.1 + rng:NextNumber(0, 0.8)
		local r = rng:NextNumber(3.4, 6)
		W.plant(
			m,
			s.bed,
			v(math.sin(a) * r, 0, math.cos(a) * r),
			rng:NextInteger(0, 359),
			rng:NextNumber(0.7, 1.1),
			tint
		)
	end
	W.air(m, s.air, v(0, 5, 0), v(14, 8, 14), tint)
	m.WorldPivot = CFrame.new(0, 0, 0)
	return m
end

return W
