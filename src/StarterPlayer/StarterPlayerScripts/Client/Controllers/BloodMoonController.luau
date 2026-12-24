--!strict
-- Phase E59: the red night on screen: a huge red moon where the real one was, a title and a bell. The colour of the
-- air is mixed in by LightingController (it owns the light), the music by MusicController. Presentation only.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Mix = require(Shared.Audio.Mix)
local Title = require(Shared.UI.Title)

local BC = {}
BC.Deps = {}
local moon: BasePart? = nil
local follow: RBXScriptConnection? = nil

local function color(): Color3
	local c = Config.get("BloodMoon").sky.moon
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function set()
	local sky = Config.get("BloodMoon").sky
	local on = Workspace:GetAttribute("BloodMoon") == true
	local real = Lighting:FindFirstChildOfClass("Sky")
	if real then
		real.CelestialBodiesShown = not on
	end
	if on and not moon then
		local p = Instance.new("Part")
		p.Name, p.Shape, p.Material, p.Color = "BloodMoon", Enum.PartType.Ball, Enum.Material.Neon, color()
		p.Size = Vector3.one * sky.size
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Transparency = 1
		p.Parent = Workspace.CurrentCamera
		moon = p
		TweenService:Create(p, TweenInfo.new(6), { Transparency = 0.05 }):Play()
		-- it stands still in the sky, wherever you walk
		local dir = Vector3.new(0.55, sky.height, -0.83).Unit
		follow = RunService.RenderStepped:Connect(function()
			local cam = Workspace.CurrentCamera
			if cam then
				p.CFrame = CFrame.new(cam.CFrame.Position + dir * sky.distance)
			end
		end)
		local s = Config.get("Audio").horror
		Mix.play(s.seal, nil, 0.7, 0.8)
		Title.show(Loc.t("moon.title"), Loc.t("moon.sub"), color(), 7)
	elseif not on and moon then
		if follow then
			follow:Disconnect()
			follow = nil
		end
		moon:Destroy()
		moon = nil
		Title.show(Loc.t("moon.over"), nil, Color3.fromRGB(240, 220, 190), 4)
	end
end

function BC:Start()
	Workspace:GetAttributeChangedSignal("BloodMoon"):Connect(set)
	set()
end

return BC
