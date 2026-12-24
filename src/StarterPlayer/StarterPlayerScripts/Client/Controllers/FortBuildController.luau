--!strict
-- Phase E61: how the base you build looks alive. Presentation only (FortBuildService owns the buildings): wind turbine,
-- crane, drums and dishes turn, dogs breathe, wag and bark at an assault, gunners turn to their target, chimneys smoke,
-- damaged structures burn and show their health, new pieces drop into place under the hammer.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Profile = require(Shared.Util.Profile)
local Theme = require(Shared.UI.Theme)

local FBC = {}
FBC.Deps = { "AudioController", "VFXController" }

local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- engine textures, not asset ids
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local AXIS = { X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis }

type Rotor = { model: Model, base: CFrame, axis: Vector3, speed: number, a: number }
type Dog = { parts: { { p: BasePart, rel: CFrame, kind: string } }, base: CFrame, seed: number }
type Built = {
	model: Model,
	at: Vector3,
	rotors: { Rotor },
	dogs: { Dog },
	bar: BillboardGui?,
	fill: Frame?,
	burn: ParticleEmitter?,
	conns: { RBXScriptConnection },
}

local audio, vfx: any
local cfg: any
local built: { [Model]: Built } = {}
local byPlot: { [string]: Built } = {}
local fx: Folder

function FBC:Init(all)
	audio, vfx = all.AudioController, all.VFXController
	cfg = Config.get("FortBuild")
end

local function emitter(p: BasePart, texture: string, o: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.SpreadAngle = Vector2.new(12, 12)
	for k, v in o do
		(e :: any)[k] = v
	end
	e.Parent = p
	return e
end

local function smoke(p: BasePart, dark: boolean, rate: number): ParticleEmitter
	return emitter(p, SMOKE, {
		Rate = rate,
		Lifetime = NumberRange.new(2.5, 4.5),
		Speed = NumberRange.new(2.5, 4.5),
		Color = ColorSequence.new(if dark then Color3.fromRGB(38, 36, 34) else Color3.fromRGB(150, 148, 144)),
		Size = NumberSequence.new(0.9, 5),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.15, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		}),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0.8, 0.6, 0),
	})
end

local function flames(p: BasePart, rate: number, size: number): ParticleEmitter
	return emitter(p, FIRE, {
		Rate = rate,
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(2, 4),
		LightEmission = 0.9,
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(200, 60, 20)),
		Size = NumberSequence.new(size, size * 0.3),
		Transparency = NumberSequence.new(0.25, 1),
		EmissionDirection = Enum.NormalId.Top,
	})
end

-- health over a damaged structure
local function plate(b: Built)
	local bb = Instance.new("BillboardGui")
	bb.Name = "BuildHealth"
	bb.Size = UDim2.fromOffset(150, 30)
	bb.MaxDistance = 110
	bb.Adornee = b.model.PrimaryPart
	bb.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	local name = Instance.new("TextLabel")
	name.Name = "Title"
	name.Size, name.BackgroundTransparency = UDim2.new(1, 0, 0, 18), 1
	name.Font, name.TextSize = Theme.font(true), 13
	name.TextColor3, name.TextStrokeTransparency = Theme.Color.Text, 0.5
	name.Parent = bb
	local back = Instance.new("Frame")
	back.Position, back.Size = UDim2.fromOffset(0, 20), UDim2.new(1, 0, 0, 7)
	back.BackgroundColor3, back.BackgroundTransparency, back.BorderSizePixel = Theme.Color.Black, 0.35, 0
	back.Parent = bb
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.Parent = back
	bb.Parent = b.model
	b.bar, b.fill = bb, fill
end

local function health(b: Built)
	local h = b.model:GetAttribute("Hp") or 1
	local site = b.model:GetAttribute("State") == "site"
	local show = h > 0 and h < cfg.fx.barBelow and not site
	if show and not b.bar then
		plate(b)
	end
	if b.bar and b.fill then
		b.bar.Enabled = show
		b.fill.Size = UDim2.fromScale(h, 1)
		b.fill.BackgroundColor3 = if h > 0.6
			then Theme.Color.Green
			elseif h > 0.3 then Theme.Color.Amber
			else Theme.Color.Red;
		(b.bar:FindFirstChild("Title") :: TextLabel).Text = Loc.t("fort.k." .. b.model.Name)
	end
	local burning = h > 0 and h < cfg.fx.smokeBelow
	if burning and not b.burn and b.model.PrimaryPart then
		b.burn = smoke(b.model.PrimaryPart, true, 9)
	end
	if b.burn then
		b.burn.Enabled = burning
	end
end

local function drop(p: BasePart)
	-- a new piece falls the last bit into its place
	local to = p.CFrame
	p.CFrame = to + Vector3.new(0, 2.6, 0)
	TweenService:Create(p, TweenInfo.new(0.32, Enum.EasingStyle.Bounce), { CFrame = to }):Play()
end

local function hook(m: Instance)
	if not m:IsA("Model") or built[m] or not m:IsDescendantOf(Workspace) then
		return
	end
	local b: Built = {
		model = m,
		at = m:GetPivot().Position,
		rotors = {},
		dogs = {},
		bar = nil,
		fill = nil,
		burn = nil,
		conns = {},
	}
	built[m] = b
	local plot = m:GetAttribute("Plot")
	if type(plot) == "string" then
		byPlot[plot] = b
	end
	local state = m:GetAttribute("State")
	if state == "site" then
		table.insert(
			b.conns,
			m.DescendantAdded:Connect(function(d)
				if d:IsA("BasePart") then
					drop(d)
				end
			end)
		)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("Spin") and state == "standing" then
			table.insert(b.rotors, {
				model = d,
				base = d:GetPivot(),
				axis = AXIS[d:GetAttribute("Axis") :: any] or Vector3.yAxis,
				speed = d:GetAttribute("Spin") :: any,
				a = 0,
			})
		elseif d:IsA("Model") and d.Name == "Dog" then
			local base = d:GetPivot()
			local dog: Dog = { parts = {}, base = base, seed = #b.dogs * 1.7 }
			for _, p in d:GetChildren() do
				if p:IsA("BasePart") then
					table.insert(dog.parts, { p = p, rel = base:ToObjectSpace(p.CFrame), kind = p.Name })
				end
			end
			table.insert(b.dogs, dog)
		elseif d:IsA("BasePart") and d.Name == "Smoke" and state ~= "site" then
			smoke(d, state == "wreck", if state == "wreck" then 3 else 5)
		elseif d:IsA("BasePart") and d.Name == "Fire" and state == "standing" then
			flames(d, 14, 1.4)
		end
	end
	table.insert(
		b.conns,
		m:GetAttributeChangedSignal("Hp"):Connect(function()
			health(b)
		end)
	)
	health(b)
end

local function unhook(m: Instance)
	local b = built[m :: Model]
	if not b then
		return
	end
	for _, c in b.conns do
		c:Disconnect()
	end
	built[m :: Model] = nil
	for id, x in byPlot do
		if x == b then
			byPlot[id] = nil
		end
	end
end

------------------------------------------------------------------ dogs

local HEAD, TAIL = CFrame.new(0, 2.2, -1), CFrame.new(0, 2, 1.1)

local function animateDog(d: Dog, now: number, alarm: boolean)
	local t = now + d.seed
	-- calm: slow breath, now and then a look around; alarm: stiff, head thrown up in bark after bark
	local bark = if alarm then math.max(0, math.sin(t * 9)) ^ 3 else 0
	local look = if alarm then 0 else math.sin(t * 0.6) * 0.5 * math.max(0, math.sin(t * 0.23))
	local head = HEAD * CFrame.Angles(bark * 0.4 + math.sin(t * 1.8) * 0.03, look, 0) * HEAD:Inverse()
	local wag = math.sin(t * if alarm then 3 else 11)
		* if alarm then 0.1 else 0.55 * math.max(0.15, math.sin(t * 0.4))
	local tail = TAIL * CFrame.Angles(if alarm then 0.5 else 0, wag, 0) * TAIL:Inverse()
	local body = CFrame.new(0, math.sin(t * 2.2) * 0.02, -bark * 0.12)
	for _, x in d.parts do
		local move = if x.kind == "Head"
			then body * head
			elseif x.kind == "Tail" then body * tail
			elseif x.kind == "Body" then body
			else nil
		if move then
			x.p.CFrame = d.base * move * x.rel
		end
	end
end

------------------------------------------------------------------ effects of the server

local function bolt(a: Vector3, b: Vector3)
	local from, n = a, math.clamp(math.floor((b - a).Magnitude / 5), 2, 8)
	for i = 1, n do
		local to = if i == n
			then b
			else a:Lerp(b, i / n) + Vector3.new(
				math.random() - 0.5,
				math.random() - 0.5,
				math.random() - 0.5
			) * 3.4
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material, p.Color = Enum.Material.Neon, Color3.fromRGB(170, 215, 255)
		p.Size = Vector3.new(0.22, 0.22, (to - from).Magnitude)
		p.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
		p.Parent = fx
		TweenService
			:Create(p, TweenInfo.new(0.28), { Transparency = 1, Size = Vector3.new(0.02, 0.02, p.Size.Z) })
			:Play()
		task.delay(0.3, p.Destroy, p)
		from = to
	end
end

local function puff(at: Vector3, count: number, size: number)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size, p.CFrame = Vector3.new(10, 1, 10), CFrame.new(at)
	p.Parent = fx
	local e = emitter(p, SMOKE, {
		Rate = 0,
		Lifetime = NumberRange.new(0.7, 1.5),
		Speed = NumberRange.new(1, 5),
		SpreadAngle = Vector2.new(70, 70),
		Drag = 2,
		Color = ColorSequence.new(Color3.fromRGB(150, 134, 112)),
		Size = NumberSequence.new(size, size * 2.4),
		Transparency = NumberSequence.new(0.5, 1),
	})
	e:Emit(count)
	task.delay(1.7, p.Destroy, p)
end

local function blast(at: Vector3)
	local e = Instance.new("Explosion")
	e.BlastPressure, e.DestroyJointRadiusPercent, e.BlastRadius, e.Position = 0, 0, 10, at
	e.Parent = Workspace
	audio.play(Config.get("Audio").vehicles.explode, at, 0.9, nil, "explosion")
end

local handlers: { [string]: (Built, any, any) -> () } = {}

handlers.blow = function(b)
	local snd = Config.get("Audio")
	audio.play(snd.footsteps.metal, b.at, 1, 0.7, "world")
	audio.play(snd.footsteps.wood, b.at, 0.9, 1.3, "world")
	puff(b.at + Vector3.new(0, 1, 0), 5, 1)
end

handlers.done = function(b)
	audio.play(Config.get("Audio").ui.levelup, b.at, 0.8, 0.9, "world")
	puff(b.at + Vector3.new(0, 1.5, 0), 26, 2.2)
end

handlers.fall = function(b)
	audio.play(Config.get("Audio").horror.collapse, b.at, 0.9, 1.3, "explosion")
	puff(b.at + Vector3.new(0, 2, 0), 40, 3.4)
end

handlers.take = function(b)
	audio.play(Config.get("Audio").ui.levelup, b.at, 0.5, 1.3, "world")
end

handlers.shot = function(b, at: Vector3)
	local best: Model? = nil
	for _, g in b.model:GetChildren() do
		if g.Name == "Gunner" and g:IsA("Model") and (not best or math.random() < 0.5) then
			best = g
		end
	end
	local g = best
	if not g then
		return
	end
	local p = g:GetPivot().Position
	g:PivotTo(CFrame.lookAt(p, Vector3.new(at.X, p.Y, at.Z)))
	local muzzle = g:FindFirstChild("Muzzle")
	if muzzle and muzzle:IsA("BasePart") then
		local tip = muzzle.CFrame * CFrame.new(0, 0, -0.9)
		vfx.muzzleFlash(tip, 1)
		vfx.tracer(tip.Position, at)
		audio.play(Config.get("Audio").gunfire.assault, tip.Position, 0.5, 0.95, "gun")
	end
end

handlers.flame = function(b, seconds: number)
	for _, n in b.model:GetChildren() do
		if n.Name == "Nozzle" and n:IsA("BasePart") then
			local a = Instance.new("Attachment")
			a.CFrame = n.CFrame:ToObjectSpace(b.model:GetPivot().Rotation + n.Position)
			a.Parent = n
			local e = emitter(n, FIRE, {
				Rate = 46,
				Lifetime = NumberRange.new(0.5, 0.9),
				Speed = NumberRange.new(20, 27),
				SpreadAngle = Vector2.new(9, 9),
				LightEmission = 0.85,
				Color = ColorSequence.new(Color3.fromRGB(255, 200, 110), Color3.fromRGB(190, 50, 15)),
				Size = NumberSequence.new(1, 4.2),
				Transparency = NumberSequence.new(0.2, 1),
				EmissionDirection = Enum.NormalId.Front,
				Acceleration = Vector3.new(0, 5, 0),
			})
			e.Parent = a
			local l = Instance.new("PointLight")
			l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromRGB(255, 140, 50), 16, 2, false
			l.Parent = a
			task.delay(seconds, function()
				e.Enabled = false
				l:Destroy()
				task.wait(1)
				a:Destroy()
			end)
		end
	end
	audio.play(Config.get("Audio").world.windGust, b.at, 1, 1.7, "explosion")
end

handlers.chain = function(b, line: { Vector3 })
	local coil = b.model:FindFirstChild("Coil")
	local from = if coil and coil:IsA("BasePart") then coil.Position else b.at + Vector3.new(0, 10, 0)
	for _, at in line do
		bolt(from, at)
		bolt(from, at)
		from = at
	end
	audio.play(Config.get("Audio").world.lightBuzz, b.at, 1, 1.8, "explosion")
	audio.play(Config.get("Audio").gunfire.sniper, b.at, 0.35, 1.7, "explosion")
end

handlers.shell = function(b, at: Vector3, flight: number)
	local tubes = {}
	for _, d in b.model:GetChildren() do
		if d.Name == "Muzzle" and d:IsA("BasePart") then
			table.insert(tubes, d)
		end
	end
	local from = if #tubes > 0 then tubes[math.random(#tubes)].Position else b.at
	vfx.muzzleFlash(CFrame.lookAt(from, from + Vector3.yAxis), 3)
	audio.play(Config.get("Audio").vehicles.cannon, from, 0.8, 1.3, "explosion")
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size, p.Color, p.Material = Vector3.new(0.5, 0.5, 1.3), Color3.fromRGB(60, 64, 50), Enum.Material.Metal
	p.CFrame = CFrame.new(from)
	p.Parent = fx
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local f = (os.clock() - t0) / flight
		if f >= 1 then
			conn:Disconnect()
			p:Destroy()
			blast(at)
			return
		end
		local pos = from:Lerp(at, f) + Vector3.new(0, math.sin(f * math.pi) * 34, 0)
		p.CFrame = CFrame.lookAt(pos, pos + (pos - p.Position + Vector3.new(0, 0.001, 0)))
	end)
end

------------------------------------------------------------------

function FBC:Start()
	fx = Instance.new("Folder")
	fx.Name = "FortBuildFx"
	fx.Parent = Workspace
	for _, m in CollectionService:GetTagged("FortStructure") do
		task.spawn(hook, m)
	end
	CollectionService:GetInstanceAddedSignal("FortStructure"):Connect(hook)
	CollectionService:GetInstanceRemovedSignal("FortStructure"):Connect(unhook)
	Net.on("FortFx", function(plot: string, what: string, a: any, c: any)
		local b, f = byPlot[plot], handlers[what]
		local cam = Workspace.CurrentCamera
		if b and f and cam and (cam.CFrame.Position - b.at).Magnitude < cfg.fx.range then
			f(b, a, c)
		end
	end)

	local barkAt = 0
	RunService.Heartbeat:Connect(Profile.wrap("C/FortBuild", function(dt: number)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local eye, now = cam.CFrame.Position, os.clock()
		local state = Workspace:GetAttribute("SiegeState") or ""
		for m, b in built do
			local d = (eye - b.at).Magnitude
			if d > cfg.fx.range or #b.rotors + #b.dogs == 0 then
				continue
			end
			local seen = select(2, cam:WorldToViewportPoint(b.at + Vector3.new(0, 6, 0))) or d < 30
			if not seen then
				continue
			end
			for _, r in b.rotors do
				r.a += r.speed * dt
				r.model:PivotTo(r.base * CFrame.fromAxisAngle(r.axis, r.a))
			end
			if d < cfg.fx.dogRange then
				for _, dog in b.dogs do
					animateDog(dog, now, state ~= "")
				end
			end
			if #b.dogs > 0 and state == "warn" and now > barkAt and d < cfg.fx.range then
				barkAt = now + 1.4 + math.random() * 1.6
				audio.play(Config.get("Audio").horror.growl, b.at, 0.7, 2.1, "zombie")
			end
			if not m.Parent then
				unhook(m)
			end
		end
	end))
end

return FBC
