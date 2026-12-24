--!strict
-- A large line across the upper middle of the screen with a smaller one under it, that fades in and out (E59).
-- One at a time: a new one replaces the old one. Client only.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Theme = require(script.Parent.Theme)

local T = {}
local current: ScreenGui? = nil

local function line(gui: ScreenGui, text: string, color: Color3, y: number, h: number, max: number): TextLabel
	local t = Instance.new("TextLabel")
	t.AnchorPoint, t.Position, t.Size =
		Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, y), UDim2.fromScale(0.8, h)
	t.BackgroundTransparency, t.Text, t.TextColor3 = 1, text, color
	t.Font, t.TextScaled, t.TextTransparency, t.TextStrokeTransparency = Theme.font(true), true, 1, 1
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = max
	cap.Parent = t
	t.Parent = gui
	return t
end

function T.show(text: string, sub: string?, color: Color3, seconds: number)
	if current then
		current:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.IgnoreGuiInset = "Title", false, 12, true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	current = gui
	local lines = { line(gui, text, color, 0.395, 0.08, 46) }
	if sub then
		table.insert(lines, line(gui, sub, Theme.Color.Text, 0.455, 0.04, 22))
	end
	local function fade(to: number, stroke: number, time: number)
		for _, l in lines do
			TweenService
				:Create(l, TweenInfo.new(time), { TextTransparency = to, TextStrokeTransparency = stroke })
				:Play()
		end
	end
	fade(0, 0.35, 0.6)
	task.delay(seconds, function()
		if gui.Parent then
			fade(1, 1, 1)
			task.wait(1.1)
			gui:Destroy()
			if current == gui then
				current = nil
			end
		end
	end)
end

return T
