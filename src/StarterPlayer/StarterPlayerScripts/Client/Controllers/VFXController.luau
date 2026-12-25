--!strict
-- Pooled cosmetic effects: muzzle flash, tracers, impacts by material, shell ejection.
-- E16 realism: blood spray on infected hits, blood splats on the ground, bullet holes on walls (recycled, fading).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Pool = require(ReplicatedStorage.Shared.Util.Pool)

local VFX = {}
VFX.Deps = {}

local folder: Folder
local tracerPool, flashPool, impactPool, shellPool, bloodPool: any
local BLOOD = Color3.fromRGB(96, 10, 12)
-- ring buffers: the oldest hole / splat is reused once the cap is reached
local holes: { Part } = {}
local splats: { Part } = {}
local holeIndex, splatIndex = 0, 0
local MAX_HOLES, MAX_SPLATS = 70, 40

local MATERIAL_COLOR: { [string]: Color3 } = {
	Concrete = Color3.fromRGB(170, 170, 160),
	Wood = Color3.fromRGB(150, 110, 70),
	Metal = Color3.fromRGB(220, 200, 150),
	Grass = Color3.fromRGB(90, 130, 60),
	Asphalt = Color3.fromRGB(90, 90, 90),
	Slate = Color3.fromRGB(130, 130, 130),
	Brick = Color3.fromRGB(150, 80, 60),
	Fabric = Color3.fromRGB(180, 170, 140),
}

function VFX:Init()
	folder = Instance.new("Folder")
	folder.Name = "VFX"
	folder.Parent = Workspace
	local function basePart(size: Vector3)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size, p.Material = size, Enum.Material.Neon
		p.Parent = folder
		return p
	end
	local function park(p: Instance)
		(p :: Part).CFrame = CFrame.new(0, -500, 0)
	end
	tracerPool = Pool.new(function()
		local p = basePart(Vector3.new(0.08, 0.08, 1))
		p.Color = Color3.fromRGB(255, 220, 140)
		return p
	end, park, 40)
	flashPool = Pool.new(function()
		-- H6: a white-hot tongue along the barrel, a burst of flame and a wisp of smoke (engine textures)
		local p = basePart(Vector3.new(0.4, 0.4, 0.4))
		p.Color, p.Transparency = Color3.fromRGB(255, 226, 168), 0.25
		local tongue = Instance.new("SpecialMesh")
		tongue.MeshType = Enum.MeshType.Sphere
		tongue.Scale = Vector3.new(0.45, 0.45, 1.9)
		tongue.Parent = p
		local l = Instance.new("PointLight")
		l.Range, l.Brightness, l.Color = 12, 3, Color3.fromRGB(255, 190, 90)
		l.Parent = p
		local function emitter(name: string, texture: string): ParticleEmitter
			local e = Instance.new("ParticleEmitter")
			e.Name, e.Texture, e.Rate = name, texture, 0
			e.EmissionDirection = Enum.NormalId.Front
			e.Rotation = NumberRange.new(0, 360)
			e.Parent = p
			return e
		end
		local fire = emitter("Fire", "rbxasset://textures/particles/fire_main.dds")
		fire.Lifetime, fire.Speed = NumberRange.new(0.03, 0.07), NumberRange.new(5, 16)
		fire.SpreadAngle, fire.LightEmission = Vector2.new(24, 24), 1
		fire.Color = ColorSequence.new(Color3.fromRGB(255, 214, 140), Color3.fromRGB(255, 120, 40))
		local smoke = emitter("Smoke", "rbxasset://textures/particles/smoke_main.dds")
		smoke.Lifetime, smoke.Speed = NumberRange.new(0.3, 0.6), NumberRange.new(1, 3)
		smoke.SpreadAngle, smoke.Drag = Vector2.new(20, 20), 3
		smoke.Color = ColorSequence.new(Color3.fromRGB(150, 146, 140))
		smoke.Transparency = NumberSequence.new(0.86, 1)
		smoke.LightInfluence = 1
		return p
	end, park, 12)
	impactPool = Pool.new(function()
		local p = basePart(Vector3.new(0.2, 0.2, 0.2))
		p.Transparency = 1
		local e = Instance.new("ParticleEmitter")
		e.Rate, e.Lifetime, e.Speed = 0, NumberRange.new(0.25, 0.5), NumberRange.new(6, 14)
		e.SpreadAngle = Vector2.new(60, 60)
		-- H6: dust, not stars
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Size, e.Transparency = NumberSequence.new(0.25, 0.7), NumberSequence.new(0.35, 1)
		e.Rotation, e.Drag, e.LightInfluence = NumberRange.new(0, 360), 6, 1
		e.Parent = p
		return p
	end, park, 24)
	bloodPool = Pool.new(function()
		local p = basePart(Vector3.new(0.2, 0.2, 0.2))
		p.Transparency = 1
		local e = Instance.new("ParticleEmitter")
		e.Rate, e.Lifetime, e.Speed = 0, NumberRange.new(0.35, 0.7), NumberRange.new(4, 11)
		e.SpreadAngle = Vector2.new(35, 35)
		e.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.05) })
		e.Acceleration = Vector3.new(0, -40, 0)
		-- H6: dark drops and a mist of them, not stars
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Transparency = NumberSequence.new(0.1, 0.8)
		e.Rotation = NumberRange.new(0, 360)
		e.Color = ColorSequence.new(Color3.fromRGB(92, 6, 8), Color3.fromRGB(48, 3, 4))
		e.LightEmission, e.LightInfluence = 0, 1
		e.Parent = p
		return p
	end, park, 16)
	shellPool = Pool.new(function()
		local p = basePart(Vector3.new(0.15, 0.055, 0.055))
		p.Shape = Enum.PartType.Cylinder
		p.Anchored, p.CanCollide, p.Material, p.Color =
			false, true, Enum.Material.Metal, Color3.fromRGB(200, 160, 60)
		return p
	end, function(p)
		(p :: Part).Anchored = true
		park(p)
	end, 20)
end

-- H6: fewer or more particles by graphics preset
local function amount(n: number): number
	return math.max(1, math.round(n * (Players.LocalPlayer:GetAttribute("FxScale") or 1)))
end

function VFX.muzzleFlash(cf: CFrame, scale: number?)
	local p: Part = flashPool:Get()
	local k = scale or 1
	p.Size = Vector3.one * 0.5 * k;
	(p:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh).Scale =
		Vector3.new(0.45, 0.45, 1.4 + math.random() * 0.9)
	p.CFrame = cf * CFrame.new(0, 0, -0.35 * k)
	local fire, smoke =
		p:FindFirstChild("Fire") :: ParticleEmitter, p:FindFirstChild("Smoke") :: ParticleEmitter
	fire.Size = NumberSequence.new(0.55 * k, 0.15 * k)
	smoke.Size = NumberSequence.new(0.3 * k, 1.1 * k)
	fire:Emit(amount(6))
	smoke:Emit(amount(1))
	task.delay(0.05, function()
		flashPool:Release(p)
	end)
end

function VFX.tracer(from: Vector3, to: Vector3)
	local d = (to - from).Magnitude
	if d < 4 then
		return
	end
	local p: Part = tracerPool:Get()
	p.Size = Vector3.new(0.08, 0.08, math.min(d, 18))
	p.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
	task.delay(0.06, function()
		tracerPool:Release(p)
	end)
end

function VFX.impact(pos: Vector3, material: string)
	local p: Part = impactPool:Get()
	p.CFrame = CFrame.new(pos)
	local e = p:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
	e.Color = ColorSequence.new(MATERIAL_COLOR[material] or Color3.fromRGB(180, 180, 180))
	e:Emit(amount(8))
	task.delay(0.7, function()
		impactPool:Release(p)
	end)
end

-- a flat piece lying on a surface (normal), slightly above it
local function decal(
	list: { Part },
	index: number,
	cap: number,
	size: Vector3,
	pos: Vector3,
	normal: Vector3
): (Part, number)
	index = index % cap + 1
	local p = list[index]
	if not p then
		p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = folder
		list[index] = p
	end
	p.Size = size
	local up = if math.abs(normal.Y) > 0.95 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
	p.CFrame = CFrame.lookAt(pos + normal * 0.03, pos + normal * 2, up)
		* CFrame.Angles(0, 0, math.random() * 6.28)
	return p, index
end

-- bullet hole on a static surface (not characters, not moving parts)
function VFX.hole(pos: Vector3, normal: Vector3, on: Instance?)
	if on and (not on:IsA("BasePart") or not on.Anchored or on.Transparency > 0.5) then
		return
	end
	local s = 0.28 + math.random() * 0.12
	local p
	p, holeIndex = decal(holes, holeIndex, MAX_HOLES, Vector3.new(s, s, 0.04), pos, normal)
	p.Color = Color3.fromRGB(22, 20, 18)
	p.Transparency = 0.05
end

-- blood: spray at the hit, and a splat on the ground under it
function VFX.blood(pos: Vector3, dir: Vector3?)
	local p: Part = bloodPool:Get()
	p.CFrame = CFrame.lookAt(pos, pos + (dir or Vector3.new(0, 1, 0)))
	local e = p:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
	e.EmissionDirection = Enum.NormalId.Front
	e:Emit(amount(14))
	task.delay(0.8, function()
		bloodPool:Release(p)
	end)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local zf = Workspace:FindFirstChild("Zombies")
	params.FilterDescendantsInstances = if zf then { folder, zf } else { folder }
	local hit = Workspace:Raycast(pos, Vector3.new(0, -9, 0) + (dir or Vector3.zero) * 2, params)
	if hit and hit.Normal.Y > 0.6 then
		local s = 1.2 + math.random() * 1.6
		local sp
		sp, splatIndex = decal(
			splats,
			splatIndex,
			MAX_SPLATS,
			Vector3.new(s, s * (0.7 + math.random() * 0.5), 0.04),
			hit.Position,
			hit.Normal
		)
		sp.Color = BLOOD
		sp.Transparency = 0.12
		sp.Material = Enum.Material.Glass
		sp.Reflectance = 0.08
	end
end

function VFX.shell(cf: CFrame)
	local p: Part = shellPool:Get()
	p.Anchored = false
	p.CFrame = cf
	p.AssemblyLinearVelocity = cf.RightVector * math.random(8, 14) + Vector3.new(0, math.random(6, 10), 0)
	task.delay(1.2, function()
		shellPool:Release(p)
	end)
end

return VFX
