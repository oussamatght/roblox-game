--!strict
-- One-shot sounds from Config.Audio. Phase E17: played through the Audio API mixer (Shared/Audio/Mix): pooled
-- AudioPlayer -> AudioEmitter voices with a distance curve per kind of sound and treble loss over distance.
-- Missing (empty) ids are skipped silently so the game runs without assets.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Components = require(ReplicatedStorage.Shared.UI.Components)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Mix = require(ReplicatedStorage.Shared.Audio.Mix)

local Audio = {}
Audio.Deps = {}

function Audio:Init() end

-- kind picks the distance curve (Config/Audio.mixer.ranges: gun, explosion, step, zombie, engine, world, default);
-- pos nil = 2D. Pitch gets a small random variation so repeated sounds do not sound identical.
function Audio.play(soundId: string?, pos: Vector3?, volume: number?, pitch: number?, kind: string?)
	Mix.play(soundId, pos, volume or 0.8, (pitch or 1) * (0.96 + math.random() * 0.08), kind)
end

function Audio.weapon(weaponId: string, which: string, pos: Vector3?)
	local set = Config.get("Audio").weapons[weaponId]
	if set then
		Audio.play(set[which], pos, nil, nil, if which == "fire" then "gun" else nil)
	end
end

function Audio.ui(which: string)
	local mixCfg = Config.get("Audio").mix
	Audio.play(Config.get("Audio").ui[which], nil, mixCfg.ui[which] or mixCfg.ui.default, nil, "ui")
end

-- E15b: button click/hover, toasts and level-ups make a sound (silent while the ids are empty)
function Audio:Start()
	Components.onSound = Audio.ui
	Net.on("Notify", function()
		Audio.ui("notify")
	end)
	local me = Players.LocalPlayer
	local level: number = me:GetAttribute("Level") or 0
	me:GetAttributeChangedSignal("Level"):Connect(function()
		local now: number = me:GetAttribute("Level") or 0
		if now > level and level > 0 then
			Audio.ui("levelup")
		end
		level = now
	end)
end

return Audio
