--!strict
-- Phase E56: night vision goggles (Config/Balance.nightVision). Only this player's picture changes: an invisible lamp at
-- the camera, a green colour correction and a dark rim. The lamp and the goggles exclude each other. The server is not
-- involved, because nothing about the game changes: the infected see the lamp (FlashlightOn), not the goggles.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Client)
local Profile = require(Shared.Util.Profile)

local NV = {}
NV.Deps = { "InputController", "CameraController", "AudioController" }

local me = Players.LocalPlayer
local input, camera, audio: any
local on = false
local amount = 0
local lamp: Part, light: PointLight, cc: ColorCorrectionEffect, rim: ScreenGui
local rims: { Frame } = {}

function NV:Init(all)
	input, camera, audio = all.InputController, all.CameraController, all.AudioController
end

function NV.set(want: boolean)
	local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if want and (not hum or hum.Health <= 0 or camera.isOverridden()) then
		want = false
	end
	if on == want then
		return
	end
	on = want
	audio.ui("click")
	me:SetAttribute("NightVision", on or nil)
	if on and me:GetAttribute("FlashlightOn") then
		Net.fire("Flashlight", false)
	end
end

local function build()
	local cfg = Config.get("Balance").nightVision
	lamp = Instance.new("Part")
	lamp.Name, lamp.Size, lamp.Transparency = "NightVision", Vector3.one * 0.1, 1
	lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch, lamp.CastShadow =
		true, false, false, false, false
	light = Instance.new("PointLight")
	light.Range = cfg.light.range
	light.Color = Color3.fromRGB(cfg.light.color[1], cfg.light.color[2], cfg.light.color[3])
	light.Brightness = 0
	light.Parent = lamp
	cc = Instance.new("ColorCorrectionEffect")
	cc.Name, cc.Enabled = "NightVision", false
	cc.Parent = Lighting
	rim = Instance.new("ScreenGui")
	rim.Name, rim.IgnoreGuiInset, rim.ResetOnSpawn, rim.DisplayOrder, rim.Enabled =
		"NightVision", true, false, -5, false
	-- a dark rim from four gradients (no image needed)
	for i, side in { "left", "right", "top", "bottom" } do
		local f = Instance.new("Frame")
		f.Name, f.BorderSizePixel, f.BackgroundColor3 = side, 0, Color3.new(0, 0, 0)
		f.Size = if i <= 2 then UDim2.fromScale(cfg.edge, 1) else UDim2.fromScale(1, cfg.edge)
		f.Position = if side == "right"
			then UDim2.fromScale(1 - cfg.edge, 0)
			elseif side == "bottom" then UDim2.fromScale(0, 1 - cfg.edge)
			else UDim2.new()
		local g = Instance.new("UIGradient")
		g.Rotation = if i <= 2 then 0 else 90
		g.Transparency = if side == "left" or side == "top"
			then NumberSequence.new(0.1, 1)
			else NumberSequence.new(1, 0.1)
		g.Parent = f
		f.Parent = rim
		table.insert(rims, f)
	end
	rim.Parent = me:WaitForChild("PlayerGui")
end

-- 0..1: how much a burning flare in view washes the picture out
local function dazzled(cf: CFrame, cfg: any): number
	local worst = 0
	for _, f in CollectionService:GetTagged("Flare") do
		if f:IsA("BasePart") then
			local to = f.Position - cf.Position
			local d = to.Magnitude
			if d < cfg.dazzleRange and d > 0.1 then
				worst = math.max(worst, (1 - d / cfg.dazzleRange) * math.max(0, to.Unit:Dot(cf.LookVector)))
			end
		end
	end
	return worst
end

local function update(dt: number)
	local cfg = Config.get("Balance").nightVision
	local cam = Workspace.CurrentCamera
	if on then
		local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			NV.set(false)
		end
	end
	local goal = if on and cam and not camera.isOverridden() then 1 else 0
	if amount == 0 and goal == 0 then
		return
	end
	local step = dt / cfg.fade
	amount = math.clamp(amount + math.clamp(goal - amount, -step, step), 0, 1)
	local show = amount > 0
	cc.Enabled, rim.Enabled = show, show
	lamp.Parent = if show then Workspace else nil
	if not show or not cam then
		return
	end
	lamp.CFrame = cam.CFrame
	light.Brightness = cfg.light.brightness * amount
	local grain = math.noise(os.clock() * 31, 7) * 0.02
	cc.Brightness = (cfg.brightness + grain + dazzled(cam.CFrame, cfg) * cfg.dazzle) * amount
	cc.Contrast, cc.Saturation = cfg.contrast * amount, cfg.saturation * amount
	cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(cfg.tint[1], cfg.tint[2], cfg.tint[3]), amount)
	for _, f in rims do
		f.BackgroundTransparency = 1 - amount * 0.75
	end
end

function NV:Start()
	build()
	input.ActionBegan:Connect(function(action: string)
		if action == "NightVision" then
			NV.set(not on)
		end
	end)
	-- whoever lights the lamp takes the goggles off
	me:GetAttributeChangedSignal("FlashlightOn"):Connect(function()
		if me:GetAttribute("FlashlightOn") then
			NV.set(false)
		end
	end)
	RunService:BindToRenderStep(
		"EchoNightVision",
		Enum.RenderPriority.Camera.Value + 4,
		Profile.wrap("C/NightVision", update)
	)
end

return NV
