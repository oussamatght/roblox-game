--!strict
-- Phase E20 presentation for the 20 world ecosystems: ground warnings, projectiles, waves, beams and smoke of creature and
-- boss abilities (remote EcoFx), the status label (burning, chilled, shocked...), the pulse of a boss's core while it is
-- exposed, and the Proving Ground messages (remote TrialState). Cues only: hits are decided on the server.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Profile = require(Shared.Util.Profile)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)

local FX = {}
FX.Deps = { "HUDController", "CameraController", "AudioController" }

local hud, cam, audio: any
local folder: Folder
local statusLabel: TextLabel
local FLAT = CFrame.Angles(0, 0, math.rad(90)) -- cylinders extend along X
local DRAW = 260 -- cues farther than this from the camera are skipped
local MAX = 260 -- live cue parts; low-end safety
local WARN = Color3.fromRGB(220, 50, 40)
local STATUS_COLOR: { [string]: Color3 } = {
	chill = Color3.fromRGB(150, 215, 255),
	soak = Color3.fromRGB(90, 160, 200),
	shock = Color3.fromRGB(255, 235, 110),
	blind = Color3.fromRGB(210, 190, 150),
	burn = Color3.fromRGB(255, 130, 50),
	poison = Color3.fromRGB(140, 220, 70),
	irradiate = Color3.fromRGB(200, 240, 60),
	bleed = Color3.fromRGB(230, 70, 70),
	caged = Color3.fromRGB(190, 190, 200),
}

type Opt = { shape: Enum.PartType?, mat: Enum.Material?, alpha: number? }

local live = 0
local function part(size: Vector3, cf: CFrame, color: Color3, o: Opt?): Part?
	if live >= MAX then
		return nil
	end
	live += 1
	local opt: Opt = o or {}
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Shape = opt.shape or Enum.PartType.Block
	p.Material = opt.mat or Enum.Material.Neon
	p.Size, p.CFrame, p.Color, p.Transparency = size, cf, color, opt.alpha or 0
	p.Parent = folder
	p.Destroying:Once(function()
		live -= 1
	end)
	return p
end

-- fade out (and grow) over `seconds`, then remove
local function fade(p: Part?, seconds: number, size: Vector3?, wait: number?)
	if not p then
		return
	end
	local goal: { [string]: any } = { Transparency = 1 }
	if size then
		goal.Size = size
	end
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, wait or 0)
	local tw = TweenService:Create(p, info, goal)
	tw.Completed:Once(function()
		p:Destroy()
	end)
	tw:Play()
end

local function near(pos: Vector3, r: number): boolean
	local c = Workspace.CurrentCamera
	return c ~= nil and (c.CFrame.Position - pos).Magnitude < r
end

local function disc(pos: Vector3, r: number, color: Color3, alpha: number): Part?
	return part(
		Vector3.new(0.14, r * 2, r * 2),
		CFrame.new(pos + Vector3.new(0, 0.12, 0)) * FLAT,
		color,
		{ shape = Enum.PartType.Cylinder, alpha = alpha }
	)
end

local function shake(pos: Vector3, reach: number, amount: number)
	if near(pos, reach) then
		cam.addShake(amount)
	end
end

local function emit(pos: Vector3, color: Color3, count: number, speed: number, size: number, rise: number)
	local host = part(Vector3.one * 0.2, CFrame.new(pos), color, { alpha = 1 })
	if not host then
		return
	end
	local e = Instance.new("ParticleEmitter")
	e.Rate, e.Lifetime = 0, NumberRange.new(0.5, 1.1)
	e.Speed, e.SpreadAngle = NumberRange.new(speed * 0.5, speed), Vector2.new(180, 180)
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new(size, size * 1.8)
	e.Transparency = NumberSequence.new(0.25, 1)
	e.Acceleration, e.Drag = Vector3.new(0, rise, 0), 2
	e.Parent = host
	e:Emit(count)
	task.delay(1.2, function()
		host:Destroy()
	end)
end

-- a beam-like bar between two points
local function bar(from: Vector3, to: Vector3, width: number, color: Color3, alpha: number): Part?
	local d = (to - from).Magnitude
	if d < 0.1 then
		return nil
	end
	return part(Vector3.new(width, width, d), CFrame.lookAt(from:Lerp(to, 0.5), to), color, { alpha = alpha })
end

-- moves a ball from a to b; arc = height of the throw
local function fly(from: Vector3, to: Vector3, seconds: number, color: Color3, size: number, arc: number)
	local p = part(Vector3.one * size, CFrame.new(from), color, { shape = Enum.PartType.Ball })
	if not p then
		return
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, size * 0.4, 0), Vector3.new(0, -size * 0.4, 0)
	a0.Parent, a1.Parent = p, p
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1, trail.Lifetime = a0, a1, 0.3
	trail.Color, trail.LightEmission = ColorSequence.new(color), 0.6
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Parent = p
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		t += dt / math.max(seconds, 0.05)
		if t >= 1 or p.Parent == nil then
			conn:Disconnect()
			p:Destroy()
			return
		end
		p.CFrame = CFrame.new(from:Lerp(to, t) + Vector3.new(0, math.sin(t * math.pi) * arc, 0))
	end)
end

local function wave(pos: Vector3, r: number, color: Color3)
	for i = 0, 1 do
		local p = disc(pos + Vector3.new(0, 0.3 + i * 0.5, 0), 1.5, color, 0.35 + i * 0.25)
		fade(p, 0.55 + i * 0.12, Vector3.new(0.5, r * 2, r * 2))
	end
	shake(pos, r * 2 + 20, 0.6)
end

local function boom(pos: Vector3, volume: number, pitch: number)
	audio.play(Config.get("Audio").vehicles.explode, pos, volume, pitch, "explosion")
end

local H: { [string]: (...any) -> () } = {}

-- the zone that is about to be hit: outline colour fills up until it goes off
function H.circle(pos: Vector3, r: number, seconds: number, color: Color3)
	if not near(pos, DRAW) then
		return
	end
	local rim = disc(pos, r, color, 0.8)
	local fill = disc(pos + Vector3.new(0, 0.05, 0), 0.5, color, 0.55)
	if fill then
		local goal = { Size = Vector3.new(0.14, r * 2, r * 2) }
		TweenService:Create(fill, TweenInfo.new(seconds, Enum.EasingStyle.Linear), goal):Play()
	end
	fade(rim, 0.15, nil, seconds)
	fade(fill, 0.2, nil, seconds)
end

function H.line(from: Vector3, to: Vector3, width: number, seconds: number, color: Color3)
	local d = (to - from).Magnitude
	if d > 0.1 and near(from, DRAW) then
		local cf = CFrame.lookAt(from:Lerp(to, 0.5), to) * CFrame.new(0, -2.4, 0)
		fade(part(Vector3.new(width, 0.14, d), cf, color, { alpha = 0.55 }), 0.3, nil, seconds)
	end
end

function H.wave(pos: Vector3, r: number, color: Color3)
	if near(pos, DRAW) then
		wave(pos, r, color)
	end
end

function H.slash(cf: CFrame, range: number, color: Color3)
	if not near(cf.Position, DRAW) then
		return
	end
	for i = -3, 3 do
		local at = cf * CFrame.Angles(0, -i * 0.3, 0) * CFrame.new(0, 0.4, -range * 0.75)
		fade(
			part(Vector3.new(range * 0.28, 0.25, 0.5), at, color, { alpha = 0.2 }),
			0.22,
			nil,
			(i + 3) * 0.02
		)
	end
end

function H.dig(pos: Vector3, color: Color3)
	if not near(pos, DRAW) then
		return
	end
	emit(pos + Vector3.new(0, 0.5, 0), Color3.fromRGB(120, 100, 80), 16, 14, 1.4, -18)
	for k = 1, 5 do
		local a = k / 5 * math.pi * 2
		local cf = CFrame.new(pos + Vector3.new(math.cos(a) * 2.4, 0.4, math.sin(a) * 2.4))
			* CFrame.Angles(a, a * 2, 0.5)
		local rock = { mat = Enum.Material.Slate }
		fade(part(Vector3.new(1.5, 1.1, 1.2), cf, Color3.fromRGB(96, 82, 68), rock), 0.8, nil, 0.8)
	end
	fade(disc(pos, 3, color, 0.5), 0.5)
end

-- smoke(pos, color) or smoke(pos, radius, color)
function H.smoke(pos: Vector3, a: any, b: any)
	local color = if typeof(a) == "Color3" then a else b
	if near(pos, DRAW) then
		emit(pos, color:Lerp(Color3.new(0, 0, 0), 0.65), 22, 10, 2.6, 3)
	end
end

function H.chain(from: BasePart?, to: BasePart?, seconds: number, color: Color3)
	if not from or not to then
		return -- streamed out here
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = from, to
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1, beam.FaceCamera = a0, a1, true
	beam.Width0, beam.Width1, beam.Segments = 0.35, 0.35, 1
	beam.Color, beam.LightEmission = ColorSequence.new(color), 0.5
	beam.Transparency = NumberSequence.new(0.1)
	beam.Parent = a0
	task.delay(seconds, function()
		a0:Destroy()
		a1:Destroy()
	end)
end

function H.burst(pos: Vector3, r: number, c: Color3?)
	if not near(pos, DRAW) then
		return
	end
	-- E30a fix: secrets and the sky lift send no colour (the burst errored on every secret found)
	local color = c or Color3.fromRGB(190, 110, 255)
	local ball = { shape = Enum.PartType.Ball, alpha = 0.35 }
	fade(part(Vector3.one * 2, CFrame.new(pos), color, ball), 0.4, Vector3.one * math.min(r * 1.5, 60))
	wave(pos, r, color)
	emit(pos + Vector3.new(0, 1, 0), color, 20, math.min(r * 2, 40), 0.8, -10)
	boom(pos, 0.5, 1.3)
end

function H.bolt(from: Vector3, to: Vector3, seconds: number, color: Color3)
	if near(from, DRAW) then
		fly(from, to, seconds, color, 1, 0)
	end
end

function H.lob(from: Vector3, to: Vector3, seconds: number, color: Color3)
	if near(to, DRAW) then
		fly(from, to, seconds, color, 1.6, math.clamp((to - from).Magnitude * 0.3, 6, 30))
	end
end

function H.hull(pos: Vector3)
	if near(pos, 120) then
		emit(pos, Color3.fromRGB(255, 210, 130), 10, 18, 0.25, -40)
		shake(pos, 18, 0.35)
	end
end

function H.charge(pos: Vector3, seconds: number, color: Color3)
	local p = part(Vector3.one * 30, CFrame.new(pos), color, { shape = Enum.PartType.Ball, alpha = 0.92 })
	if p then
		local goal = { Size = Vector3.one * 5, Transparency = 0.15 }
		TweenService:Create(p, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), goal)
			:Play()
		fade(p, 0.1, nil, seconds)
	end
end

function H.pull(pos: Vector3, r: number, seconds: number, color: Color3)
	for i = 0, math.floor(seconds / 0.4) do
		task.delay(i * 0.4, function()
			local p = disc(pos, r, color, 0.9)
			if p then
				local goal = { Size = Vector3.new(0.14, 4, 4), Transparency = 0.3 }
				TweenService
					:Create(p, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), goal)
					:Play()
				fade(p, 0.1, nil, 0.9)
			end
		end)
	end
	if near(pos, r) then
		cam.addShake(0.4)
	end
end

-- the half of the field that will be cut: side -1 = left of cf, 1 = right
function H.half(cf: CFrame, r: number, side: number, seconds: number)
	local at = cf * CFrame.new(side * r / 2, 0.15, 0)
	local p = part(Vector3.new(r, 0.14, r * 2), at, WARN, { alpha = 0.95 })
	if p then
		TweenService:Create(p, TweenInfo.new(seconds), { Transparency = 0.55 }):Play()
		fade(p, 0.25, nil, seconds)
	end
end

function H.strips(
	cf: CFrame,
	n: number,
	width: number,
	gap: number,
	length: number,
	seconds: number,
	color: Color3
)
	for i = 0, n - 1 do
		local at = cf * CFrame.new((i - (n - 1) / 2) * (width + gap), 0.15, 0)
		local p = part(Vector3.new(width, 0.14, length), at, color, { alpha = 0.9 })
		if p then
			local blink =
				TweenInfo.new(seconds / 5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 4, true)
			TweenService:Create(p, blink, { Transparency = 0.6 }):Play()
			task.delay(seconds, function()
				if p.Parent then
					p.Size = Vector3.new(width, 5, length)
					p.Transparency = 0.35
					fade(p, 0.35)
				end
			end)
		end
	end
	task.delay(seconds, boom, cf.Position, 0.4, 1.6)
end

function H.lightning(pos: Vector3, r: number, color: Color3)
	if not near(pos, DRAW) then
		return
	end
	local from = pos + Vector3.new(math.random(-10, 10), 70, math.random(-10, 10))
	local last = from
	for i = 1, 5 do
		local jitter = if i == 5
			then Vector3.zero
			else Vector3.new(math.random(-40, 40) / 10, 0, math.random(-40, 40) / 10)
		local nextAt = from:Lerp(pos, i / 5) + jitter
		fade(bar(last, nextAt, 0.6, color:Lerp(Color3.new(1, 1, 1), 0.5), 0), 0.3)
		last = nextAt
	end
	wave(pos, r, color)
	boom(pos, 0.45, 1.8)
end

function H.cage(pos: Vector3, r: number, color: Color3)
	local steel = { mat = Enum.Material.Metal }
	for k = 1, 10 do
		local a = k / 10 * math.pi * 2
		local at = CFrame.new(pos + Vector3.new(math.cos(a) * r, 4, math.sin(a) * r))
		fade(part(Vector3.new(0.4, 9, 0.4), at, Color3.fromRGB(80, 84, 92), steel), 0.4, nil, 2)
	end
	fade(disc(pos, r, color, 0.4), 0.6)
	shake(pos, 40, 0.5)
end

local dark: ColorCorrectionEffect
function H.dark(warn: number, seconds: number)
	local goal = { Brightness = -0.28, Contrast = 0.15, TintColor = Color3.fromRGB(150, 130, 190) }
	TweenService:Create(dark, TweenInfo.new(warn), goal):Play()
	task.delay(warn + seconds, function()
		local back = { Brightness = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }
		TweenService:Create(dark, TweenInfo.new(0.8), back):Play()
	end)
end

function H.laser(
	origin: Vector3,
	start: number,
	spin: number,
	warn: number,
	seconds: number,
	length: number,
	color: Color3
)
	local p = part(Vector3.new(0.4, 0.4, length), CFrame.new(origin), color, { alpha = 0.6 })
	if not p then
		return
	end
	local t = -warn
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		t += dt
		if t >= seconds or p.Parent == nil then
			conn:Disconnect()
			p:Destroy()
			return
		end
		if t >= 0 and p.Size.X < 1 then
			p.Size, p.Transparency = Vector3.new(1.4, 1.4, length), 0.1
		end
		local a = start + spin * math.max(t, 0)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		p.CFrame = CFrame.lookAt(origin + dir * length / 2, origin + dir * length)
	end)
end

---------------------------------------------------------------------------------------------------- trial messages
local function trialMessage(kind: string, worldId: number, data: any)
	local world = Config.get("Ecosystems").worlds[worldId]
	local args = {
		world = Loc.t(world.nameKey),
		boss = Loc.t(Config.get("Zombies")[world.boss].nameKey),
		n = data and data.n,
		total = data and data.total,
	}
	if kind == "left" then
		return
	end
	local color = if kind == "won"
		then Theme.Color.Green
		elseif kind == "lost" then WARN
		else Theme.Color.Amber
	hud.toast(Loc.t("trial." .. kind, args), color)
	if kind == "start" then
		hud.toast(Loc.t(world.envKey), Theme.text())
	end
end

function FX:Init(all)
	hud, cam, audio = all.HUDController, all.CameraController, all.AudioController
	folder = Instance.new("Folder")
	folder.Name = "EcoFX"
	folder.Parent = Workspace
	dark = Instance.new("ColorCorrectionEffect")
	dark.Name = "EcoDark"
	dark.Parent = Lighting
end

function FX:Start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "EcoStatus", false, 11
	gui.Parent = player:WaitForChild("PlayerGui")
	statusLabel = C.label(gui, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -150),
		Size = UDim2.fromOffset(320, 26),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(20),
		Font = Theme.font(true),
		TextStrokeTransparency = 0.3,
		Visible = false,
	})
	Net.on("EcoFx", function(kind: string, ...)
		local h = H[kind]
		if h then
			h(...)
		end
	end)
	Net.on("TrialState", trialMessage)
	-- slow loop: status label and the core glow of exposed bosses
	task.spawn(function()
		while true do
			task.wait(0.1)
			local id, untilT = player:GetAttribute("Status"), player:GetAttribute("StatusUntil")
			local on = type(id) == "string"
				and type(untilT) == "number"
				and Workspace:GetServerTimeNow() < untilT
			statusLabel.Visible = on
			if on then
				statusLabel.Text = Loc.t("status." .. id)
				statusLabel.TextColor3 = STATUS_COLOR[id] or Theme.text()
			end
		end
	end)
	RunService.Heartbeat:Connect(Profile.wrap("C/EcoFx", function()
		for _, core in CollectionService:GetTagged("BossCore") do
			local model = core.Parent
			if core:IsA("BasePart") and model then
				local open = model:GetAttribute("Exposed") == true
				-- dim ember while armoured, bright pulse while it can be hurt
				core.Transparency = if open then 0.15 + 0.15 * math.sin(os.clock() * 14) else 0.75
				local light = core:FindFirstChildOfClass("PointLight")
				if light then
					light.Enabled = open
				end
			end
		end
	end))
end

return FX
