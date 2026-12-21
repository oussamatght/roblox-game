--!strict
-- Non-blocking, skippable onboarding. Each step watches for the real action, then reports it (server stores progress
-- and grants the completion reward). Restartable from the Training Course interactable (OpenScreen "Tutorial").
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)

local T = {}
T.Deps = { "CameraController", "InputController", "UIController", "CutsceneController" }
local camera, input, ui, cutscene: any

local STEPS = { "look", "move", "range", "reload", "armory", "mission", "done" }
local LOOK_RADIANS = 2.5
local MOVE_STUDS = 25
local RANGE_HITS = 5

local step: string? = nil
local panel: Frame? = nil
local text: TextLabel? = nil

function T:Init(all)
	camera, input, ui, cutscene =
		all.CameraController, all.InputController, all.UIController, all.CutsceneController
end

local function render()
	if text then
		(text :: TextLabel).Text = step and Loc.t("tut." .. step) or ""
	end
	if panel then
		(panel :: Frame).Visible = step ~= nil
	end
end

local advance: () -> ()

local function setStep(s: string?)
	step = s
	render()
	if s then
		Net.fire("TutorialStep", s)
	end
	if s == "done" then
		task.delay(6, function()
			if step == "done" then
				step = nil
				render()
			end
		end)
	end
end

advance = function()
	local i = table.find(STEPS, step or "") or 0
	setStep(STEPS[i + 1])
end

function T:Start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "Tutorial", false, 5
	gui.Parent = player:WaitForChild("PlayerGui")
	local p = C.panel(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 84),
		Size = UDim2.fromOffset(520, 70),
		Visible = false,
	})
	text = C.label(p, "", {
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -140, 1, -12),
		TextWrapped = true,
		TextColor3 = Theme.Color.Amber,
	})
	C.button(p, Loc.t("tut.skip"), function()
		step = nil
		render()
		Net.fire("TutorialStep", "skip")
	end, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(120, 32),
	})
	panel = p
	Loc.Changed:Connect(render)

	Net.on("TutorialState", function(s: string)
		-- wait for the intro cutscene before showing hints
		task.spawn(function()
			task.wait(1)
			while cutscene.isPlaying() do
				task.wait(0.5)
			end
			setStep(table.find(STEPS, s) and s or "look")
		end)
	end)
	Net.on("OpenScreen", function(name: string)
		if name == "Tutorial" then
			setStep("look")
		end
	end)

	local lastYaw = camera.yaw()
	local turned = 0
	local lastPos: Vector3? = nil
	local moved = 0
	local rangeStart: number? = nil
	RunService.Heartbeat:Connect(Profile.wrap("C/Tutorial", function()
		if step == "look" then
			local y = camera.yaw()
			turned += math.abs(y - lastYaw)
			lastYaw = y
			if turned >= LOOK_RADIANS then
				advance()
			end
		elseif step == "move" then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				if lastPos then
					moved += (root.Position - lastPos).Magnitude
				end
				lastPos = root.Position
				if moved >= MOVE_STUDS then
					advance()
				end
			end
		elseif step == "range" then
			local score = player:GetAttribute("RangeScore") or 0
			rangeStart = rangeStart or score
			if score - (rangeStart :: number) >= RANGE_HITS then
				advance()
			end
		end
	end))
	input.ActionBegan:Connect(function(a: string)
		if step == "reload" and a == "Reload" then
			advance()
		end
	end)
	ui.Opened:Connect(function(name: string)
		if step == "armory" and name == "Armory" then
			advance()
		end
	end)
	Net.on("MissionState", function(m)
		if step == "mission" and m then
			advance()
		end
	end)
end

return T
