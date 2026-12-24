--!strict
-- Dynamic music: picks a layer from context every 0.5 s and crossfades to it.
--   Horror place (E48, attribute HorrorMusic) > Boss (a boss is alive nearby) > Combat (infected hunting you / recent damage) > Night > zone theme > Safe.
-- Zone themes come from Config.Zones[zone].music. Ids come from Config.Audio.ambience (empty = silent placeholder,
-- the state machine still runs so wiring can be tested). Phase E17: tracks are Audio API players on the music bus of
-- Shared/Audio/Mix; the bus applies the music / master sliders and ducks under voices and scenes.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Zones = require(Shared.Logic.Zones)
local Net = require(Shared.Net.Client)
local Mix = require(Shared.Audio.Mix)

local M = {}
local FADE = 2.5
local COMBAT_HOLD = 8 -- seconds combat music lingers after the last threat
local TICK = 0.5
local THREAT_RADIUS = 60
local tracks: { [string]: AudioPlayer } = {}
local current = ""
local lastThreat = 0
local bossAlive = false

function M.state(): string
	return current
end

local function track(name: string): AudioPlayer
	local s = tracks[name]
	if not s then
		s =
			Mix.player(Config.get("Audio").ambience[name] or "", { bus = "music", looping = true }) :: AudioPlayer
		s.Name = "Music_" .. name
		tracks[name] = s
	end
	return s
end

-- the music bus does the slider and ducking; a track itself fades between 0 and 1
local function volume(): number
	return 1
end

local function switch(name: string)
	if name == current then
		local s = tracks[name]
		if s then
			s.Volume = volume()
		end
		return
	end
	for n, s in tracks do
		if n ~= name then
			TweenService:Create(s, TweenInfo.new(FADE), { Volume = 0 }):Play()
			task.delay(FADE, function()
				if current ~= n then
					s:Stop()
				end
			end)
		end
	end
	local s = track(name)
	if s.Asset ~= "" and not s.IsPlaying then
		s:Play()
	end
	TweenService:Create(s, TweenInfo.new(FADE), { Volume = volume() }):Play()
	current = name
	Players.LocalPlayer:SetAttribute("MusicState", name)
end

local function pick(): string
	local root = Players.LocalPlayer.Character
		and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- E24: a film's own music cue wins while it plays
	local film = Players.LocalPlayer:GetAttribute("FilmMusic")
	if type(film) == "string" and Config.get("Audio").ambience[film] then
		return film
	end
	-- E48: inside a horror place its own music wins (dread / chase / ritual, HorrorController)
	local horror = Players.LocalPlayer:GetAttribute("HorrorMusic")
	if type(horror) == "string" and Config.get("Audio").ambience[horror] then
		return horror
	end
	if not root then
		return current ~= "" and current or "Safe"
	end
	if bossAlive then
		return "Boss"
	end
	-- threat: any infected within range that has noticed someone (Target attribute) or our recent damage
	local zombies = Workspace:FindFirstChild("Zombies")
	if zombies then
		for _, z in zombies:GetChildren() do
			local pp = z:IsA("Model") and z.PrimaryPart
			if
				pp
				and (pp.Position - root.Position).Magnitude < THREAT_RADIUS
				and z:GetAttribute("State") == "Chase"
			then
				lastThreat = os.clock()
				break
			end
		end
	end
	if os.clock() - lastThreat < COMBAT_HOLD then
		return "Combat"
	end
	if Workspace:GetAttribute("BloodMoon") and root.Position.Y > -40 then
		return "DreadC" -- E59
	end
	local zone = Zones.zoneAt(Config.get("Zones"), root.Position.X, root.Position.Z)
	local zc = zone and Config.get("Zones")[zone]
	if zc and zc.safe then
		return "Safe"
	end
	if Lighting.ClockTime < 6 or Lighting.ClockTime > 19 then
		return "Night"
	end
	return zc and zc.music or "Exploration"
end

function M:Start()
	Net.on("BossState", function(kind: string)
		if kind == "spawn" or kind == "hp" or kind == "phase" then
			bossAlive = true
		elseif kind == "defeated" then
			bossAlive = false
		end
	end)
	-- taking damage counts as combat
	local function hook(char: Model)
		local hum = char:WaitForChild("Humanoid") :: Humanoid
		local last = hum.Health
		hum.HealthChanged:Connect(function(h)
			if h < last then
				lastThreat = os.clock()
			end
			last = h
		end)
	end
	if Players.LocalPlayer.Character then
		task.spawn(hook, Players.LocalPlayer.Character)
	end
	Players.LocalPlayer.CharacterAdded:Connect(hook)
	task.spawn(function()
		while true do
			switch(pick())
			task.wait(TICK)
		end
	end)
end

return M
