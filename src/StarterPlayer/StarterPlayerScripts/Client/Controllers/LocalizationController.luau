--!strict
-- Keeps text direction/fonts consistent when the language changes and mirrors the Roblox locale default.
-- Phase E12: UI that was built once (HUD, squad panel, prompts) is re-laid for the new reading direction and font
-- through UI/Rtl marks; screens rebuild themselves (UIController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Loc = require(Shared.Localization)
local Rtl = require(Shared.UI.Rtl)
local Theme = require(Shared.UI.Theme)

local L = {}
L.Deps = { "SettingsController" }

-- re-lay every marked GuiObject under PlayerGui; returns how many were touched
function L.refresh(): number
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	return pg and Rtl.apply(pg, Loc.isRtl(), Theme.font, function(k: string): string
		return Loc.t(k)
	end) or 0
end

function L:Start()
	Loc.Changed:Connect(function(code)
		Players.LocalPlayer:SetAttribute("Language", code)
		task.defer(L.refresh) -- after UIController has rebuilt the open screen
	end)
end

return L
