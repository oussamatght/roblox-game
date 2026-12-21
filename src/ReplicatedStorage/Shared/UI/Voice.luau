--!strict
-- Client-only: speaks a localization key if it has a recorded voice line (Config/Voices). One voice at a time: a new
-- line stops the previous one. Lines are slices of long "voice sheet" sounds (Sound.PlaybackRegion), so the whole
-- cast is a handful of audio assets. Returns the line's length in seconds, or nil when there is nothing to play
-- (no line for this key, or the sheet is not uploaded yet: the line stays subtitle-only).
-- Phase E17: sheets are Audio API players (AudioPlayer.PlaybackRegion) on the voice bus of Shared/Audio/Mix (Voice
-- volume slider); while a line plays the mixer ducks the music and ambience.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Mix = require(Shared.Audio.Mix)

local Voice = {}

local sounds: { [string]: AudioPlayer } = {} -- sheet asset id -> player
local current: AudioPlayer? = nil
local token = 0

local function entry(key: string): (any, any)
	local cfg = Config.get("Voices")
	for _, lang in { Loc.getLanguage(), cfg.fallback } do
		local l = cfg.languages[lang]
		local line = l and l.lines[key]
		if line then
			local sheet = l.sheets[line.sheet]
			if sheet and sheet.id ~= "" then
				return line, sheet
			end
		end
	end
	return nil, nil
end

function Voice.has(key: string): boolean
	return (entry(key)) ~= nil
end

function Voice.stop()
	token += 1
	if current then
		current:Stop()
		current = nil
	end
	Mix.voiceUntil = 0
end

-- opts.radio: quieter (transmissions sit under the game mix)
function Voice.say(key: string, opts: { radio: boolean? }?): number?
	local line, sheet = entry(key)
	if not line then
		return nil
	end
	Voice.stop()
	local cfg = Config.get("Voices")
	local s = sounds[sheet.id]
	if not s then
		local p = Mix.player(sheet.id, { bus = "voice" })
		if not p then
			return nil
		end
		p.Name = "Voice_" .. sheet.file
		sounds[sheet.id] = p
		s = p
	end
	local snd = s :: AudioPlayer
	snd.Volume = if opts and opts.radio then cfg.radioVolume else cfg.volume
	snd.PlaybackRegion = NumberRange.new(line.start, line.start + line.dur)
	snd.TimePosition = line.start
	snd:Play()
	current = snd
	Mix.voiceUntil = os.clock() + line.dur
	-- PlaybackRegion already ends the slice; the timer is a safety net if the sheet is still loading
	token += 1
	local mine = token
	task.delay(line.dur + 0.5, function()
		if token == mine and current == snd then
			snd:Stop()
			current = nil
			Mix.voiceUntil = 0
		end
	end)
	return line.dur
end

return Voice
