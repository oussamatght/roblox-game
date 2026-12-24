--!strict
-- Applies accessibility settings: text scale, colour-blind palette, high contrast, dyslexia font, reduced motion, aim assist.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Profile = require(ReplicatedStorage.Shared.Util.Profile)
local Theme = require(ReplicatedStorage.Shared.UI.Theme)

local A = {}
A.Deps = { "SettingsController", "CameraController", "InputController" }
local settings, camera, input: any

function A:Init(all)
	settings, camera, input = all.SettingsController, all.CameraController, all.InputController
end

function A:Start()
	settings.Changed:Connect(function(key, v)
		if key == "textScale" then
			Theme.TextScale = v
		elseif key == "colorblind" then
			Theme.setColorblind(v)
		elseif key == "highContrast" then
			Theme.HighContrast = v
		elseif key == "dyslexia" then
			Theme.Dyslexia = v
		elseif key == "reducedMotion" then
			Players.LocalPlayer:SetAttribute("ReducedMotion", v)
		end
	end)
	-- Aim assist (gamepad/touch only): gentle pull toward the nearest infected near the crosshair while aiming/firing.
	RunService.RenderStepped:Connect(Profile.wrap("C/Accessibility", function(dt)
		if not settings.get("aimAssist") then
			return
		end
		local lastInput = UserInputService:GetLastInputType()
		local padOrTouch = lastInput == Enum.UserInputType.Touch
			or string.find(lastInput.Name, "Gamepad") ~= nil
		if not padOrTouch or not (input.isDown("Aim") or input.isDown("Fire")) then
			return
		end
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local best, bestAng = nil, math.rad(7)
		for _, m in CollectionService:GetTagged("Zombie") do
			local root = (m :: Model).PrimaryPart
			if root and m:GetAttribute("State") ~= "Dead" and not m:GetAttribute("Playing") then
				local to = (root.Position + Vector3.new(0, 1, 0)) - cam.CFrame.Position
				if to.Magnitude < 120 then
					local ang = math.acos(math.clamp(cam.CFrame.LookVector:Dot(to.Unit), -1, 1))
					if ang < bestAng then
						best, bestAng = to, ang
					end
				end
			end
		end
		if best then
			local look = cam.CFrame.LookVector
			local yawErr = math.atan2(-best.X, -best.Z) - math.atan2(-look.X, -look.Z)
			yawErr = (yawErr + math.pi) % (2 * math.pi) - math.pi
			local pitchErr = math.asin(best.Unit.Y) - math.asin(look.Y)
			camera.nudge(yawErr * math.min(1, 3 * dt), pitchErr * math.min(1, 3 * dt))
		end
	end))
end

return A
