--!strict
-- Server-driven clock. Replicates Lighting.ClockTime (1 Hz) + Workspace attribute IsNight.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local DayCycle = require(ReplicatedStorage.Shared.Logic.DayCycle)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local DayNight = {}
DayNight.Deps = {}
DayNight.NightChanged = Signal.new()
local elapsed = 0

function DayNight.isNight(): boolean
	return Workspace:GetAttribute("IsNight") == true
end

function DayNight.skipTo(hours: number) -- admin: jump to ClockTime hours
	local b = Config.get("Balance")
	local daySec = b.dayLengthMinutes * 60
	if hours >= 6 and hours < 18 then
		elapsed = (hours - 6) / 12 * daySec
	else
		elapsed = daySec + (((hours - 18) % 24) / 12) * b.nightLengthMinutes * 60
	end
end

function DayNight:Init()
	Lighting.GlobalShadows = true
	-- Lighting.Technology is not script-writable (RobloxScript capability); it is set in default.project.json
	DayNight.skipTo(8)
end

function DayNight:Start()
	local b = Config.get("Balance")
	task.spawn(function()
		while true do
			local clock, night = DayCycle.clock(elapsed, b.dayLengthMinutes, b.nightLengthMinutes)
			Lighting.ClockTime = clock
			if Workspace:GetAttribute("IsNight") ~= night then
				Workspace:SetAttribute("IsNight", night)
				DayNight.NightChanged:Fire(night)
			end
			task.wait(1)
			elapsed += 1
		end
	end)
end

return DayNight
