--!strict
-- Rain particles following the camera + storm lightning flashes (respects the FlashIntensity accessibility setting).
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Profile = require(ReplicatedStorage.Shared.Util.Profile)
local Config = require(ReplicatedStorage.Shared.Config)

local W = {}
W.Deps = {}
local emitter: ParticleEmitter
local anchor: Part

function W:Init()
	anchor = Instance.new("Part")
	anchor.Name = "RainAnchor"
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(70, 1, 70)
	anchor.Parent = Workspace
	emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.7, 0.9)
	emitter.Speed = NumberRange.new(110, 130)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Size = NumberSequence.new(0.12)
	emitter.Transparency = NumberSequence.new(0.5)
	emitter.LightEmission = 0.3
	emitter.Color = ColorSequence.new(Color3.fromRGB(200, 210, 220))
	emitter.Parent = anchor
end

function W:Start()
	game:GetService("RunService").RenderStepped:Connect(Profile.wrap("C/Weather", function()
		local cam = Workspace.CurrentCamera
		if cam then
			anchor.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 35, 0))
		end
	end))
	local function refresh()
		local def = Config.get("Weather").states[Workspace:GetAttribute("Weather") or "Clear"]
		emitter.Rate = def.rain * 220 * (Players.LocalPlayer:GetAttribute("FxScale") or 1)
	end
	Players.LocalPlayer:GetAttributeChangedSignal("FxScale"):Connect(refresh)
	Workspace:GetAttributeChangedSignal("Weather"):Connect(refresh)
	refresh()
	task.spawn(function()
		while true do
			task.wait(math.random(6, 15))
			if Workspace:GetAttribute("Weather") == "Storm" then
				local k = Players.LocalPlayer:GetAttribute("FlashIntensity")
				local intensity = typeof(k) == "number" and k or 1
				if intensity > 0 then
					local old = Lighting.ExposureCompensation
					Lighting.ExposureCompensation = 2.5 * intensity
					task.wait(0.07)
					Lighting.ExposureCompensation = old
				end
			end
		end
	end)
end

return W
