--!strict
-- Phase E10: wind. Sets Workspace.GlobalWind locally from the weather and your zone (grass, clouds and any
-- the grass/cloud wind sway with it), blows dust/leaves (snow in Frostbite) past you outdoors, and loops
-- the wind ambience (Config/Audio.ambience.wind, PLACEHOLDER until an id is set) louder in strong wind.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local I = require(Shared.Logic.Immersion)
local Mix = require(Shared.Audio.Mix)

local W = {}
W.Deps = {}
local me = Players.LocalPlayer

function W.strength(): number
	return Workspace.GlobalWind.Magnitude
end

function W:Start()
	local cfg = Config.get("Immersion")
	local holder = Instance.new("Part")
	holder.Name = "WindDebris"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch, holder.Transparency =
		true, false, false, false, 1
	holder.Size = Vector3.new(70, 1, 70)
	local debris = Instance.new("ParticleEmitter")
	debris.Texture = "rbxasset://textures/particles/smoke_main.dds" -- built-in engine texture, not an asset id
	debris.Rate = 0
	debris.Lifetime = NumberRange.new(3, 5)
	debris.Speed = NumberRange.new(0.5, 2)
	debris.Size = NumberSequence.new(0.12)
	debris.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	debris.Drag = 0.5
	debris.RotSpeed = NumberRange.new(-120, 120)
	debris.EmissionDirection = Enum.NormalId.Bottom
	debris.Parent = holder
	holder.Parent = Workspace

	-- E17: 2D loop on the ambience bus of the Audio API mixer (scaled by the SFX slider, ducked under voices)
	local loop = Mix.player(Config.get("Audio").ambience.wind, { bus = "ambience", looping = true })
	if loop then
		loop.Name = "WindLoop"
		if loop.Asset ~= "" then
			loop:Play()
		end
	end

	local t0 = os.clock()
	local acc = 0
	RunService.Heartbeat:Connect(Profile.wrap("C/Wind", function(dt)
		acc += dt
		local cam = Workspace.CurrentCamera
		if cam then
			holder.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 12, 0))
		end
		if acc < 0.25 then
			return
		end
		acc = 0
		local zone = me:GetAttribute("Zone")
		local wind = I.wind(cfg, Workspace:GetAttribute("Weather") or "Clear", zone, os.clock() - t0)
		Workspace.GlobalWind = wind
		local indoors = me:GetAttribute("Indoors") == true
		local strength = wind.Magnitude
		debris.Rate = indoors and 0 or cfg.wind.debris * strength / 10
		debris.Acceleration = wind * 0.6 + Vector3.new(0, -0.6, 0) -- debris drifts downwind and slowly settles
		debris.Color =
			ColorSequence.new(zone == "H" and Color3.fromRGB(235, 240, 245) or Color3.fromRGB(120, 105, 80))
		if loop then
			loop.Volume = indoors and 0.05 or math.clamp(strength / 40, 0, 0.6)
		end
	end))
end

return W
