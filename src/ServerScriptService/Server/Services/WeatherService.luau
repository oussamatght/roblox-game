--!strict
-- Picks weather states (Clear/Rain/Fog/Storm) on a timer; clients render them. Weather masks footsteps slightly.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Weather = {}
Weather.Deps = {}

function Weather.get(): string
	return Workspace:GetAttribute("Weather") or "Clear"
end

function Weather.set(state: string)
	local def = Config.get("Weather").states[state]
	if def then
		Workspace:SetAttribute("Weather", state)
		Workspace:SetAttribute("WeatherNoiseMask", def.noiseMask)
	end
end

function Weather.pick(rng: Random): string
	local states = Config.get("Weather").states
	local total = 0
	for _, s in states do
		total += s.weight
	end
	local r = rng:NextNumber() * total
	for name, s in states do
		r -= s.weight
		if r <= 0 then
			return name
		end
	end
	return "Clear"
end

function Weather:Start()
	Weather.set("Clear")
	local rng = Random.new()
	local cfg = Config.get("Weather")
	task.spawn(function()
		while true do
			task.wait(rng:NextNumber(cfg.minSeconds, cfg.maxSeconds))
			Weather.set(Weather.pick(rng))
		end
	end)
end

return Weather
