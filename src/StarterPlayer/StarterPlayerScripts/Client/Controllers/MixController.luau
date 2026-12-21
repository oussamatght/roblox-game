--!strict
-- Phase E17: drives the Audio API mixer (Shared/Audio/Mix) every frame, smoothly:
--   * bus gains from the Settings sliders (master, music, sfx, voice), with music and ambience ducked while a voice
--     line or a story scene plays;
--   * the world muffle (EQ) at low health, when downed, and for a few seconds after a close explosion;
--   * the room reverb: a short room indoors (Indoors attribute), a faint open-air tail outdoors.
-- All numbers live in Config/Audio.mixer.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Profile = require(Shared.Util.Profile)
local AudioCurve = require(Shared.Logic.AudioCurve)
local Mix = require(Shared.Audio.Mix)

local M = {}
M.Deps = {}
local me = Players.LocalPlayer
local SLIDER_DEFAULTS = { master = 1, music = 0.7, sfx = 1, voice = 1 }

local function setting(key: string): number
	local v = me:GetAttribute("Setting_" .. key)
	return if type(v) == "number" then v else (SLIDER_DEFAULTS :: any)[key] or 1
end

local function approach(cur: number, target: number, rate: number): number
	return cur + (target - cur) * math.min(1, rate)
end

-- current duck factor for music and ambience
function M.duck(): number
	local m = Config.get("Audio").mixer
	local until_ = me:GetAttribute("CinematicUntil")
	if type(until_) == "number" and Workspace:GetServerTimeNow() < until_ then
		return m.duck.cinematic
	end
	if os.clock() < Mix.voiceUntil then
		return m.duck.voice
	end
	return 1
end

function M:Start()
	local m = Config.get("Audio").mixer
	local eq, room = Mix.world()
	if not eq or not room then
		return
	end
	local busNames = {}
	for name in m.bus do
		table.insert(busNames, name)
	end
	RunService.Heartbeat:Connect(Profile.wrap("C/Mix", function(dt)
		-- bus gains
		local values = { music = setting("music"), sfx = setting("sfx"), voice = setting("voice") }
		local master, duck = setting("master"), M.duck()
		for _, name in busNames do
			local f = Mix.bus(name)
			if f then
				local target = AudioCurve.gain(name, m.bus, m.sliders, values, master, duck)
				f.Volume = approach(f.Volume, target, m.duck.speed * dt)
			end
		end
		-- world muffle
		local char = me.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local frac = if hum and hum.MaxHealth > 0 then hum.Health / hum.MaxHealth else 1
		local shockLeft = Mix.shockPower * math.max(0, 1 - (os.clock() - Mix.shockAt) / m.shock.seconds)
		local high, mid = AudioCurve.muffle(m, frac, me:GetAttribute("Downed") == true, shockLeft)
		-- muffle comes in fast (a blast is instant) and clears slowly
		local rate = (if high < eq.HighGain then 20 else 3) * dt
		eq.HighGain = approach(eq.HighGain, high, rate)
		eq.MidGain = approach(eq.MidGain, mid, rate)
		-- room
		local r = if me:GetAttribute("Indoors") == true then m.reverb.indoor else m.reverb.outdoor
		local rr = m.reverb.speed * dt
		room.WetLevel = approach(room.WetLevel, r.wet, rr)
		room.DecayTime = approach(room.DecayTime, r.decay, rr)
		room.Density = approach(room.Density, r.density, rr)
	end))
end

return M
