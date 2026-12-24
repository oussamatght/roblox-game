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

-- Phase E48: a line without a working recording is spoken by the engine (Config/Speech, one voice per character), in the
-- player's language including Arabic. `prepare` loads the lines of a film before it starts.

local sounds: { [string]: AudioPlayer } = {} -- sheet asset id -> player
local current: any = nil -- AudioPlayer or AudioTextToSpeech
type Spoken = { player: AudioTextToSpeech, used: number, failed: boolean }
local spoken: { [string]: Spoken } = {}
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

local function sheetPlayer(sheet: any): AudioPlayer?
	local s = sounds[sheet.id]
	if not s then
		s = Mix.player(sheet.id, { bus = "voice" }) :: any
		if s then
			s.Name = "Voice_" .. sheet.file
			sounds[sheet.id] = s
		end
	end
	return s
end

-- who says a key: opts.speaker, else the name inside the key ("r.x" radio lines pass their speaker), else the narrator
local function castOf(key: string, speaker: string?): any
	local cfg = Config.get("Speech")
	if speaker then
		local who = string.match(speaker, "([%w]+)$")
		if who and cfg.cast[who] then
			return cfg.cast[who]
		end
	end
	for part in string.gmatch(key, "[%w]+") do
		if cfg.cast[part] then
			return cfg.cast[part]
		end
	end
	return cfg.cast[cfg.narrator]
end

local function speech(key: string, opts: any): Spoken?
	local cfg = Config.get("Speech")
	if not cfg.enabled or not Loc.has(key) then
		return nil
	end
	local lang = cfg.languages[Loc.getLanguage()] or cfg.languages.en
	local who = castOf(key, opts and opts.speaker)
	local text = string.sub(Loc.t(key, opts and opts.args), 1, 290)
	local id = Loc.getLanguage() .. key .. text
	local e = spoken[id]
	if e and not e.failed then
		e.used = os.clock()
		return e
	end
	-- forget the line unused for longest
	local n, oldest, oldestAt = 0, nil :: string?, math.huge
	for k, v in spoken do
		n += 1
		if v.used < oldestAt and v.player ~= current then
			oldest, oldestAt = k, v.used
		end
	end
	if n >= cfg.keep and oldest then
		spoken[oldest].player:Destroy()
		spoken[oldest] = nil
	end
	local p = Mix.speech(text, lang[who.sex], who.pitch, who.speed)
	if not p then
		return nil
	end
	local made: Spoken = { player = p, used = os.clock(), failed = false }
	spoken[id] = made
	task.spawn(function()
		local ok, status = pcall(function(): any
			return (p :: any):LoadAsync()
		end)
		made.failed = not ok or status ~= Enum.AssetFetchStatus.Success
	end)
	return made
end

-- a recording that is uploaded AND approved (a sheet waiting for moderation never becomes ready)
local function recorded(key: string): (any, any)
	local line, sheet = entry(key)
	if line and Loc.getLanguage() ~= "ar" then
		local p = sheetPlayer(sheet)
		if p and p.IsReady then
			return line, p
		end
	end
	return nil, nil
end

-- load what a film is about to say; at most Config/Speech.ahead generated lines
function Voice.prepare(keys: { string }, args: any?)
	local cfg = Config.get("Speech")
	local n = 0
	for _, key in keys do
		if n >= cfg.ahead then
			break
		end
		if not recorded(key) then
			n += 1
			task.delay((n - 1) * 0.3, speech, key, { args = args })
		end
	end
end

-- start loading the recordings of the current language, so they are ready before the first line is said
function Voice.warm()
	local cfg = Config.get("Voices")
	local l = cfg.languages[Loc.getLanguage()]
	for _, sheet in l and l.sheets or {} do
		if sheet.id ~= "" then
			sheetPlayer(sheet)
		end
	end
end

function Voice.has(key: string): boolean
	return (entry(key)) ~= nil or (Config.get("Speech").enabled and Loc.has(key))
end

function Voice.stop()
	token += 1
	if current then
		if current:IsA("AudioPlayer") then
			current:Stop()
		else
			current:Pause()
			current.TimePosition = 0
		end
		current = nil
	end
	Mix.voiceUntil = 0
end

-- opts.radio: quieter (transmissions sit under the game mix); opts.speaker: who says it; opts.args: text arguments
function Voice.say(key: string, opts: { radio: boolean?, speaker: string?, args: any? }?): number?
	local line, sheet = recorded(key)
	local cfg = Config.get("Voices")
	if line then
		Voice.stop()
		local snd = sheet :: AudioPlayer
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
	local made = speech(key, opts)
	if not made then
		return nil
	end
	Voice.stop()
	local sp = Config.get("Speech")
	local p = made.player
	p.Volume = sp.volume * (if opts and opts.radio then cfg.radioVolume else cfg.volume)
	current = p
	token += 1
	local mine = token
	local function start()
		p.TimePosition = 0
		p:Play()
		Mix.voiceUntil = os.clock() + p.TimeLength
		task.delay(p.TimeLength + 0.4, function()
			if token == mine then
				current = nil
				Mix.voiceUntil = 0
			end
		end)
	end
	if p.IsLoaded then
		start()
		return p.TimeLength
	end
	-- still being made: speak as soon as it is there, unless something else is said first
	task.spawn(function()
		local t0 = os.clock()
		while not p.IsLoaded and not made.failed and os.clock() - t0 < sp.giveUp do
			task.wait(0.05)
		end
		if token == mine and p.IsLoaded and p.Parent then
			start()
		end
	end)
	return math.min(#Loc.t(key, opts and opts.args) / sp.charsPerSecond + 0.6, 12)
end

return Voice
