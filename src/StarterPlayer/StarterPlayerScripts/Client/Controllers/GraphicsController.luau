--!strict
-- H6: graphics presets (Config/Graphics): Low, Medium, High, Ultra, or Auto. Auto follows Roblox's own quality slider
-- and the device, and goes one preset down when the picture stays slow. Everything here is this machine's picture only.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Graphics)

local G = {}
G.Deps = { "SettingsController", "LightingController", "VFXController" }

local settingsCtl: any
local me = Players.LocalPlayer
local CFG = Config.get("Graphics")
local game_ = UserSettings():GetService("UserGameSettings")
local current = ""
local down = 0
local lamps: { [Light]: boolean } = {} -- every lamp; true = it was built to throw shadows
local emitters: { [ParticleEmitter]: number } = {} -- the rate each one was built with
local blur: DepthOfFieldEffect? = nil

function G:Init(all)
	settingsCtl = all.SettingsController
end

-- the preset in use ("medium"), also when the setting says Auto
function G.current(): string
	return current
end

local function preset(): any
	return CFG.presets[current]
end

local function ownRate(e: ParticleEmitter): boolean
	local cam, vfx = Workspace.CurrentCamera, Workspace:FindFirstChild("VFX")
	return not (cam and e:IsDescendantOf(cam)) and not (vfx and e:IsDescendantOf(vfx))
end

local function rate(e: ParticleEmitter)
	local base = emitters[e]
	if base and e.Rate > 0 then
		e.Rate = base * preset().particles
	end
end

local function add(d: Instance)
	if d:IsA("Light") then
		lamps[d] = d.Shadows
	elseif d:IsA("ParticleEmitter") and d.Rate > 0 and ownRate(d) then
		emitters[d] = d.Rate
		if preset().particles ~= 1 then
			rate(d)
		end
	end
end

local function apply(name: string)
	if name == current then
		return
	end
	current = name
	local p = preset()
	me:SetAttribute("Graphics", name)
	me:SetAttribute("FxScale", p.particles)
	me:SetAttribute("Reflections", p.specular)
	Lighting.GlobalShadows = p.sunShadows
	local look = Config.get("Environment").look
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Enabled, bloom.Intensity = p.bloom > 0, look.bloom.intensity * p.bloom
	end
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Enabled = p.rays
	end
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	local clouds = terrain and terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds.Enabled = p.clouds
	end
	if p.depth > 0 and not blur then
		local d = Instance.new("DepthOfFieldEffect")
		d.Name = "GraphicsDepth"
		d.NearIntensity = 0
		d.FocusDistance, d.InFocusRadius = CFG.depth.focus, CFG.depth.radius
		d.Parent = Lighting
		blur = d
	end
	if blur then
		blur.Enabled, blur.FarIntensity = p.depth > 0, p.depth
	end
	for e in emitters do
		if e.Parent then
			rate(e)
		else
			emitters[e] = nil
		end
	end
end

local function choose()
	local level = game_.SavedQualityLevel.Value
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	apply(Logic.pick(settingsCtl.get("graphics"), level, phone, down, CFG.auto))
end

-- only the lamps closest to the camera throw shadows
local function lampShadows()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local from = cam.CFrame.Position
	local near: { { any } } = {}
	for l, throws in lamps do
		local at = l.Parent
		if not at then
			lamps[l] = nil
			continue
		end
		if not throws then
			if not l.Shadows then
				continue
			end
			lamps[l] = true -- given its shadow after it was put in the world
		end
		local pos = if at:IsA("BasePart")
			then at.Position
			elseif at:IsA("Attachment") then at.WorldPosition
			else nil
		local d = if pos then (pos - from).Magnitude else math.huge
		if d < CFG.lights.range and l.Enabled then
			table.insert(near, { l, d })
		elseif l.Shadows then
			l.Shadows = false
		end
	end
	table.sort(near, function(a, b)
		return a[2] < b[2]
	end)
	local most = preset().shadowLights
	for i, e in near do
		local on = i <= most
		if e[1].Shadows ~= on then
			e[1].Shadows = on
		end
	end
end

function G:Start()
	choose()
	settingsCtl.Changed:Connect(function(key)
		if key == "graphics" then
			down = 0
			choose()
		end
	end)
	game_:GetPropertyChangedSignal("SavedQualityLevel"):Connect(choose)
	Workspace.DescendantAdded:Connect(add)
	task.spawn(function()
		for i, d in Workspace:GetDescendants() do
			add(d)
			if i % 4000 == 0 then
				task.wait()
			end
		end
	end)
	local focused = true
	UserInputService.WindowFocusReleased:Connect(function()
		focused = false
	end)
	UserInputService.WindowFocused:Connect(function()
		focused = true
	end)
	local frames = 0
	RunService.RenderStepped:Connect(function()
		frames += 1
	end)
	task.spawn(function()
		local held, began, last = 0, os.clock(), os.clock()
		while true do
			task.wait(CFG.lights.every)
			lampShadows()
			local now = os.clock()
			local dt = now - last
			if dt >= 1 then
				local fps = frames / dt
				frames, last = 0, now
				if settingsCtl.get("graphics") == "auto" and focused and now - began > CFG.auto.settle then
					local drop
					held, drop = Logic.slow(held, fps, dt, CFG.auto)
					if drop and current ~= "low" then
						down += 1
						choose()
					end
				end
			end
		end
	end)
end

return G
