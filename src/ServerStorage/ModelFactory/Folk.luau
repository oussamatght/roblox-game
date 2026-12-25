--!strict
-- Phase E72: a survivor with a small camp, and their keepsake (Config/Folk). The body is ArtLibrary/Folk/<id> (body, head
-- and two arms hung on an anchored Root, so clients can make them wave and look: FolkController). Origin = the ground,
-- front = -Z.
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes = require(ReplicatedStorage.Shared.Models.Shapes)
local Hang = require(script.Parent.Animals)
local part, pole, log, bar, v, rgb = Shapes.part, Shapes.pole, Shapes.log, Shapes.bar, Shapes.v, Shapes.rgb

local F = {}
local M = Enum.Material
local WOOD, IRON, STONE = rgb(112, 78, 48), rgb(44, 46, 50), rgb(120, 116, 110)

local function art(folder: string, id: string): Instance?
	local lib = ServerStorage:FindFirstChild("ArtLibrary")
	local f = lib and lib:FindFirstChild(folder)
	return f and f:FindFirstChild(id)
end

local function ghost(m: Instance, size: Vector3, at: Vector3, name: string): BasePart
	local p = part(m, size, at, STONE, M.SmoothPlastic, { name = name, alpha = 1, solid = false })
	p.CanQuery, p.CastShadow = false, false
	return p
end

function F.person(id: string, height: number): Model
	local m = Instance.new("Model")
	m.Name = "Survivor"
	local root = ghost(m, v(1, 1, 1), v(0, 0.5, 0), "Root")
	-- somebody stands here: bullets and players do not walk through
	part(m, v(2, height, 1.6), v(0, height / 2, 0), STONE, M.SmoothPlastic, {
		name = "Bump",
		alpha = 1,
		solid = true,
	}).CanQuery =
		false
	local src = art("Folk", id)
	local k = height / 10
	for _, p in if src then src:GetChildren() else {} do
		if p:IsA("BasePart") then
			local c = p:Clone()
			c.Size *= k
			c.CFrame = CFrame.new(p.Position * k) * p.CFrame.Rotation
			local top = c.Position + Vector3.new(0, c.Size.Y * (if c.Name == "Head" then -0.4 else 0.4), 0)
			c.Anchored, c.CanCollide, c.CanTouch, c.CanQuery, c.Massless = false, false, false, false, true
			Hang.hang(root, c, CFrame.new(top))
			c.Parent = m
		end
	end
	ghost(m, v(2, 2, 2), v(0, 3.6, -0.8), "Call")
	m.PrimaryPart = root
	m.WorldPivot = CFrame.new()
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:AddTag("Folk")
	return m
end

-- a tarp between two poles, a fire with stones, a log to sit on, a crate and a lantern. The person stands at 0, 0, 0
function F.camp(tint: Color3): Model
	local m = Instance.new("Model")
	m.Name = "SurvivorCamp"
	local cloth = tint:Lerp(rgb(120, 110, 90), 0.55)
	for _, x in { -5, 5 } do
		pole(m, 0.25, 8.4, v(x, 0, 3), WOOD, M.Wood, { solid = true })
		pole(m, 0.2, 5, v(x, 0, 9), WOOD, M.Wood, { solid = true })
	end
	local roof = part(m, v(11.4, 0.2, 7.4), v(0, 6.8, 6), cloth, M.Fabric, { solid = false })
	roof.CFrame = CFrame.lookAt(v(0, 6.8, 6), v(0, 5, 9.2)) * CFrame.Angles(0, 0, 0)
	part(m, v(10, 0.3, 5.4), v(0, 0.15, 6), rgb(96, 74, 56), M.Fabric, { solid = true }) -- a rug
	part(m, v(3, 0.8, 5), v(3.2, 0.6, 6), rgb(104, 112, 90), M.Fabric, { solid = true }) -- a bed
	part(m, v(2.4, 0.5, 1.2), v(3.2, 1.1, 8), rgb(214, 208, 196), M.Fabric, { solid = false })
	part(m, v(2.4, 2.2, 2.4), v(-3.4, 1.4, 7), WOOD, M.WoodPlanks, { solid = true, rot = v(0, 14, 0) })
	part(m, v(0.8, 1.1, 0.8), v(-3.4, 3.1, 7), tint, M.Neon, { solid = false, light = { 26, 1.5, tint } })
	-- the fire
	for i = 0, 6 do
		local a = i / 7 * 2 * math.pi
		part(m, v(1.1, 0.8, 0.9), v(-6 + math.cos(a) * 1.7, 0.35, -2 + math.sin(a) * 1.7), STONE, M.Slate, {
			solid = false,
			rot = v(0, i * 50, 0),
		})
	end
	bar(m, v(-7, 0.3, -2.6), v(-5, 0.9, -1.4), 0.4, WOOD, M.Wood)
	bar(m, v(-5, 0.3, -2.7), v(-7, 0.9, -1.4), 0.4, WOOD, M.Wood)
	local ember = part(m, v(1.4, 0.3, 1.4), v(-6, 0.35, -2), rgb(255, 120, 40), M.Neon, {
		solid = false,
		light = { 24, 1.6, rgb(255, 160, 80) },
	})
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat, fire.Parent = 4, 8, ember
	log(m, 0.75, 5, v(-6, 0.75, 2.4), "X", WOOD, M.Wood, { solid = true })
	pole(m, 0.12, 2.6, v(-6, 0, 0.1), IRON, M.Metal, { solid = false })
	m.WorldPivot = CFrame.new()
	return m
end

-- the lost thing on a flat stone under a pillar of light
function F.keepsake(id: string, size: number, tint: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Keepsake"
	pole(m, 1.8, 0.7, v(0, 0, 0), STONE, M.Slate, { solid = false })
	local src = art("Keepsakes", id)
	local mesh = src and src:FindFirstChildWhichIsA("BasePart")
	if mesh then
		local c = mesh:Clone()
		c.Size *= size / math.max(c.Size.X, c.Size.Y, c.Size.Z)
		c.CFrame = CFrame.new(0, 0.75 + c.Size.Y / 2, 0)
		c.Anchored, c.CanCollide, c.CanTouch, c.CanQuery = true, false, false, false
		c.Parent = m
	else
		part(m, v(size, size * 0.6, size), v(0, 0.7 + size * 0.3, 0), WOOD, M.WoodPlanks, { solid = false })
	end
	local glow = part(m, v(1.6, 220, 1.6), v(0, 116, 0), tint, M.Neon, { solid = false, alpha = 0.6 })
	glow.CastShadow = false
	part(m, v(0.4, 0.4, 0.4), v(0, 3.4, 0), tint, M.Neon, { solid = false, light = { 22, 2, tint } })
	ghost(m, v(3, 3, 3), v(0, 1.6, 0), "Call")
	m.WorldPivot = CFrame.new()
	return m
end

return F
