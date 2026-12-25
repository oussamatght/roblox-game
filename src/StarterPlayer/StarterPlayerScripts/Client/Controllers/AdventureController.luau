--!strict
-- Phase E68: the client side of Config/Adventures: sounds and small effects (remote AdventureFx) and the "cold / warm /
-- hot" sign of a treasure hunter (player attribute TreasureHeat). Presentation only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)

local AC = {}
AC.Deps = { "AudioController" }
local audio: any

local COLOR = {
	cold = Color3.fromRGB(120, 190, 255),
	warm = Color3.fromRGB(255, 190, 80),
	hot = Color3.fromRGB(255, 92, 60),
}
-- pitch, volume and seconds between two beats of the sign
local BEAT = { cold = { 0.7, 0.12, 3 }, warm = { 1, 0.18, 1.6 }, hot = { 1.35, 0.26, 0.7 } }

function AC:Init(all)
	audio = all.AudioController
end

function AC:Start()
	local player = Players.LocalPlayer
	local a = Config.get("Audio")
	Net.on("AdventureFx", function(kind: string, at: Vector3)
		if typeof(at) ~= "Vector3" then
			return
		end
		if kind == "splash" then
			audio.play(a.footsteps.water, at, 0.9, 0.8, "world")
		elseif kind == "bite" then
			audio.play(a.footsteps.water, at, 1, 1.3, "world")
		elseif kind == "pop" then
			audio.play(a.world.doorBreak, at, 0.5, 1.6, "explosion")
		elseif kind == "chest" then
			audio.play(a.world.doorOpen, at, 1, 0.8, "world")
		elseif kind == "chute" then
			audio.play(a.world.windGust, at, 1, 1.7, "world")
		elseif kind == "zip" then
			audio.play(a.world.windGust, at, 1, 2.2, "world")
		elseif kind == "burner" or kind == "cross" then
			audio.play(a.world.windGust, at, 0.9, 1, "world")
		end
	end)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "TreasureSign", false, 11
	gui.Parent = player:WaitForChild("PlayerGui")
	local label = C.label(gui, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -178),
		Size = UDim2.fromOffset(320, 28),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(22),
		Font = Theme.font(true),
		TextStrokeTransparency = 0.3,
		Visible = false,
	})
	task.spawn(function()
		while true do
			local heat = player:GetAttribute("TreasureHeat")
			local beat = type(heat) == "string" and BEAT[heat]
			label.Visible = beat ~= nil and beat ~= false
			if beat then
				label.Text = Loc.t("adv.heat." .. heat)
				label.TextColor3 = COLOR[heat]
				audio.play(a.ui.hover, nil, beat[2], beat[1])
				task.wait(beat[3])
			else
				task.wait(0.5)
			end
		end
	end)
end

return AC
