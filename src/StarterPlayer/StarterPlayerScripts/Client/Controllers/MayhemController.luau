--!strict
-- Phase E16 presentation for MayhemService: streak / multi-kill callouts, power-up pick-up banners, the x2 bounty
-- timer, explosions (blast + scorch mark + camera shake), airstrike flares, power-up orbs (glyph, light, bob, blink
-- before they vanish) and the golden runner (outline seen through walls + banner). Presentation only.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)
local Mix = require(Shared.Audio.Mix)

local MC = {}
MC.Deps = { "AudioController", "CameraController" }
local audio, camera: any
local gui: ScreenGui
local bigLabel, bigSub, multiLabel, bountyChip: TextLabel

function MC:Init(all)
	audio, camera = all.AudioController, all.CameraController
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function punch(label: TextLabel, text: string, color: Color3, seconds: number)
	label.Text = text
	label.TextColor3 = color
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0.2
	local scale = label:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = label
	scale.Scale = 1.6
	TweenService
		:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	local token = (label:GetAttribute("Token") or 0) + 1
	label:SetAttribute("Token", token)
	task.delay(seconds, function()
		if label:GetAttribute("Token") == token then
			TweenService
				:Create(label, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 })
				:Play()
		end
	end)
end

-- big centre callout with a smaller line under it
local function banner(title: string, sub: string, color: Color3, seconds: number?)
	punch(bigLabel, title, color, seconds or 2.6)
	punch(bigSub, sub, Theme.Color.Text, seconds or 2.6)
end

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "Mayhem", false, true, 12
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	bigLabel = C.label(gui, "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.26),
		Size = UDim2.new(0.9, 0, 0, 54),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(44),
		Font = Theme.font(true),
		TextTransparency = 1,
	})
	bigSub = C.label(gui, "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.26, 40),
		Size = UDim2.new(0.9, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(20),
		TextTransparency = 1,
	})
	multiLabel = C.label(gui, "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 64),
		Size = UDim2.new(0.6, 0, 0, 34),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(28),
		Font = Theme.font(true),
		TextTransparency = 1,
	})
	bountyChip = C.label(gui, "", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 96),
		Size = UDim2.fromOffset(260, 26),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(18),
		Font = Theme.font(true),
		TextColor3 = Color3.fromRGB(110, 230, 120),
		Visible = false,
	})
end

---------------------------------------------------------------------------------------------------- effects
local function scorch(pos: Vector3, radius: number)
	local p = Instance.new("Part")
	p.Name = "Scorch"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.05, radius * 0.9, radius * 0.9)
	p.CFrame = CFrame.new(pos + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Color, p.Material, p.Transparency = Color3.fromRGB(22, 20, 18), Enum.Material.Slate, 0.15
	p.Parent = Workspace.Terrain
	task.delay(18, function()
		TweenService:Create(p, TweenInfo.new(4), { Transparency = 1 }):Play()
		task.wait(4.2)
		p:Destroy()
	end)
end

local function boom(pos: Vector3, radius: number)
	local e = Instance.new("Explosion")
	e.Position, e.BlastRadius, e.BlastPressure, e.DestroyJointRadiusPercent = pos, radius, 0, 0
	e.Parent = Workspace
	audio.play(Config.get("Audio").vehicles.explode, pos, 1, nil, "explosion")
	Mix.blast(pos) -- E17: a close blast deafens for a moment
	local cam = Workspace.CurrentCamera
	if cam then
		local d = (cam.CFrame.Position - pos).Magnitude
		local reach = Config.get("Mayhem").barrels.shake
		if d < reach then
			camera.addShake(1.4 * (1 - d / reach))
		end
	end
	-- a scorch mark where the blast touched the ground
	local hit = Workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0))
	if hit then
		scorch(hit.Position, radius)
	end
end

local function flare(pos: Vector3, seconds: number)
	local p = Instance.new("Part")
	p.Name = "Flare"
	p.Size = Vector3.new(0.4, 1.2, 0.4)
	p.Position = pos + Vector3.new(0, 0.6, 0)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Material, p.Color = Enum.Material.Neon, Color3.fromRGB(255, 60, 40)
	local smoke = Instance.new("Smoke")
	smoke.Color, smoke.Size, smoke.RiseVelocity, smoke.Opacity = Color3.fromRGB(220, 50, 40), 3, 9, 0.35
	smoke.Parent = p
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 70, 50), 22, 3
	light.Parent = p
	p.Parent = Workspace.Terrain
	task.delay(seconds + 4, function()
		p:Destroy()
	end)
end

---------------------------------------------------------------------------------------------------- power-up orbs
local orbs: { [BasePart]: { base: CFrame, t0: number } } = {}

local function decorate(part: BasePart)
	local kind = part:GetAttribute("Drop")
	local k = typeof(kind) == "string" and Config.get("Mayhem").drops.kinds[kind]
	if not k then
		return
	end
	local color = rgb(k.color)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, 12, 2
	light.Parent = part
	local bb = Instance.new("BillboardGui")
	bb.Size, bb.StudsOffset, bb.AlwaysOnTop, bb.MaxDistance =
		UDim2.fromOffset(160, 54), Vector3.new(0, 2.6, 0), true, 90
	bb.Parent = part
	C.label(bb, k.glyph, {
		Size = UDim2.new(1, 0, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 28,
		Font = Enum.Font.GothamBold,
		TextColor3 = color,
		TextStrokeTransparency = 0.2,
	})
	C.label(bb, Loc.t(k.key), {
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.new(1, 0, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 15,
		TextStrokeTransparency = 0.2,
	})
	orbs[part] = { base = part.CFrame, t0 = os.clock() }
	part.Destroying:Connect(function()
		orbs[part] = nil
	end)
end

local function animateOrbs()
	local now = os.clock()
	local server = Workspace:GetServerTimeNow()
	local blink = Config.get("Mayhem").drops.blink
	for part, o in orbs do
		local t = now - o.t0
		part.CFrame = o.base * CFrame.new(0, math.sin(t * 2.4) * 0.4, 0) * CFrame.Angles(0, t * 2, 0)
		local exp = part:GetAttribute("Expires")
		if typeof(exp) == "number" and exp - server < blink then
			part.Transparency = if math.floor(now * 6) % 2 == 0 then 0.75 else 0
		end
	end
end

---------------------------------------------------------------------------------------------------- golden runner
local function markGolden(m: Instance?)
	if typeof(m) ~= "Instance" or not m:IsA("Model") then
		return
	end
	local h = Instance.new("Highlight")
	h.FillColor, h.OutlineColor = Color3.fromRGB(240, 196, 60), Color3.fromRGB(255, 240, 160)
	h.FillTransparency, h.DepthMode = 0.55, Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = m
	m.AncestryChanged:Connect(function()
		if not m.Parent then
			h:Destroy()
		end
	end)
	task.delay(Config.get("Mayhem").golden.lifetime + 1, function()
		h:Destroy()
	end)
end

---------------------------------------------------------------------------------------------------- lifecycle
function MC:Start()
	buildGui()
	local gold = Color3.fromRGB(240, 196, 60)
	Net.on("Mayhem", function(kind: string, a: any, b: any, c: any)
		if kind == "boom" then
			boom(a, b)
		elseif kind == "flare" then
			flare(a, b)
		elseif kind == "streak" then
			banner(Loc.t(a), Loc.t("mh.streak.sub", { n = b, bonus = c }), Theme.Color.Amber)
			audio.ui("levelup")
		elseif kind == "multi" then
			punch(multiLabel, Loc.t(a) .. "  +$" .. tostring(c), Color3.fromRGB(255, 90, 70), 1.4)
			audio.ui("kill")
		elseif kind == "pickup" then
			local k = Config.get("Mayhem").drops.kinds[a]
			if k then
				banner(Loc.t(k.key), Loc.t(k.key .. ".d", { s = k.seconds or 0 }), rgb(k.color))
				audio.ui("levelup")
			end
		elseif kind == "shout" then
			banner(Loc.t("mh.shout", { name = a, n = b }), "", Theme.Color.Amber, 3.5)
		elseif kind == "golden" then
			if a == "spawn" then
				markGolden(b)
				banner(Loc.t("mh.golden"), Loc.t("mh.golden.d"), gold, 3.5)
				audio.ui("notify")
			elseif a == "escaped" then
				banner(Loc.t("mh.golden.escaped"), "", Theme.Color.TextDim, 2.5)
			elseif a == "caught" then
				local who = if typeof(c) == "Instance" and c:IsA("Player") then c.DisplayName else "?"
				banner(Loc.t("mh.golden.caught", { name = who }), Loc.t("mh.golden.caught.d"), gold, 3)
				audio.ui("levelup")
			end
		end
	end)
	-- power-up orbs (server parts in Workspace.Mayhem)
	task.spawn(function()
		local f = Workspace:WaitForChild("Mayhem", 60)
		if not f then
			return
		end
		for _, p in f:GetChildren() do
			if p:IsA("BasePart") and p.Name == "PowerUp" then
				decorate(p)
			end
		end
		f.ChildAdded:Connect(function(p)
			if p:IsA("BasePart") and p.Name == "PowerUp" then
				task.defer(decorate, p)
			end
		end)
	end)
	RunService.RenderStepped:Connect(function()
		animateOrbs()
		local untilT = Players.LocalPlayer:GetAttribute("BountyUntil")
		local left = if typeof(untilT) == "number" then untilT - Workspace:GetServerTimeNow() else 0
		bountyChip.Visible = left > 0
		if left > 0 then
			bountyChip.Text = Loc.t("mh.bounty.left", { s = math.ceil(left) })
		end
	end)
end

return MC
