--!strict
-- Gameplay noise bus. Weapons, sprinting, vehicles and decoys emit; zombie AI listens. Rain masks quieter sounds.
local Workspace = game:GetService("Workspace")
local Signal = require(game:GetService("ReplicatedStorage").Shared.Util.Signal)
local Noise = {}
Noise.Deps = {}
Noise.Emitted = Signal.new() -- (position: Vector3, radius: number, source: Instance?)

function Noise.emit(pos: Vector3, radius: number, source: Instance?)
	local mask = Workspace:GetAttribute("WeatherNoiseMask") or 0
	Noise.Emitted:Fire(pos, radius * (1 - mask * 0.5), source)
end

return Noise
