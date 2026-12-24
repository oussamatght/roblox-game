--!strict
-- Phase E17: the client mixer on the Audio API (AudioPlayer / AudioEmitter / AudioListener / Wire), replacing the
-- legacy Sound objects. Client-only (every function is a no-op on the server). Built lazily on first use.
--
--   AudioListener (camera, group "Echo") ─► WorldMuffle (EQ) ─► Room (reverb) ─► [world] ─┐
--   2D effects ──────────────────────────► WorldMuffle                                    │
--   music players ─► [music] ─┐  wind / loops ─► [ambience] ─┐  voices ─► [voice] ─┐     │
--   UI clicks ─────► [ui] ────┴──────────────────────────────┴─────────────────────┴─► [master] ─► limiter ─► speakers
--
-- [x] = an AudioFader bus. MixController sets the bus gains (sliders, ducking) and the muffle / reverb (health,
-- explosions, indoors). One-shot 3D sounds use a pool of voices: AudioPlayer ─► EQ (air absorption by distance) ─►
-- AudioEmitter on an Attachment, with a distance curve per kind of sound (Config/Audio.mixer.ranges).
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local AudioCurve = require(Shared.Logic.AudioCurve)

local Mix = {}

type Voice = {
	att: Attachment,
	player: AudioPlayer,
	eq: AudioEqualizer,
	emitter: AudioEmitter,
	out: Wire,
	busy: boolean,
	token: number,
	kind: string,
	started: number,
}

local CLIENT = RunService:IsClient()
local built = false
local root: Folder
local buses: { [string]: AudioFader } = {}
local worldEq: AudioEqualizer
local room: AudioReverb
local listener: AudioListener
local voices: { Voice } = {}
local cursor = 0
local curves: { [string]: { [number]: number } } = {}

local function cfg(): any
	return Config.get("Audio").mixer
end

local function connect(a: Instance, b: Instance, parent: Instance?): Wire
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance = a, b
	w.Parent = parent or a
	return w
end

local function curve(kind: string): { [number]: number }
	local c = curves[kind]
	if not c then
		local m = cfg()
		c = AudioCurve.curve(m.ranges[kind] or m.ranges.default, m.rolloff, m.curvePoints)
		curves[kind] = c
	end
	return c
end

local function attachListener()
	local cam = Workspace.CurrentCamera
	if cam and listener then
		listener.Parent = cam
	end
end

local function build()
	if built or not CLIENT then
		return
	end
	built = true
	local m = cfg()
	root = Instance.new("Folder")
	root.Name = "EchoMix"
	local out = Instance.new("AudioDeviceOutput")
	out.Name = "Speakers"
	out.Parent = root
	local limiter = Instance.new("AudioCompressor")
	limiter.Name = "Limiter"
	limiter.Threshold, limiter.Ratio = m.limiter.threshold, m.limiter.ratio
	limiter.Attack, limiter.Release = m.limiter.attack, m.limiter.release
	limiter.Parent = root
	connect(limiter, out)
	local master = Instance.new("AudioFader")
	master.Name = "Bus_master"
	master.Parent = root
	connect(master, limiter)
	buses.master = master
	for name, gain in m.bus do
		local f = Instance.new("AudioFader")
		f.Name = "Bus_" .. name
		f.Volume = gain
		f.Parent = root
		connect(f, master)
		buses[name] = f
	end
	worldEq = Instance.new("AudioEqualizer")
	worldEq.Name = "WorldMuffle"
	worldEq.Parent = root
	room = Instance.new("AudioReverb")
	room.Name = "Room"
	room.WetLevel, room.DecayTime, room.Density =
		m.reverb.outdoor.wet, m.reverb.outdoor.decay, m.reverb.outdoor.density
	room.Parent = root
	connect(worldEq, room)
	connect(room, buses.world)
	listener = Instance.new("AudioListener")
	listener.Name = "EchoEars"
	listener.AudioInteractionGroup = m.group
	connect(listener, worldEq, root)
	attachListener()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(attachListener)
	root.Parent = SoundService
	local holder = Workspace.Terrain
	for i = 1, m.voices do
		local att = Instance.new("Attachment")
		att.Name = "EchoVoice" .. i
		local player = Instance.new("AudioPlayer")
		player.Parent = att
		local eq = Instance.new("AudioEqualizer")
		eq.Parent = att
		local emitter = Instance.new("AudioEmitter")
		emitter.AudioInteractionGroup = m.group
		emitter.Parent = att
		connect(player, eq)
		local v: Voice = {
			att = att,
			player = player,
			eq = eq,
			emitter = emitter,
			out = connect(eq, emitter),
			busy = false,
			token = 0,
			kind = "",
			started = 0,
		}
		player.Ended:Connect(function()
			v.busy = false
		end)
		att.Parent = holder
		table.insert(voices, v)
	end
end

local function take(): Voice
	local n = #voices
	for i = 1, n do
		local v = voices[(cursor + i - 1) % n + 1]
		if not v.busy then
			cursor = (cursor + i) % n
			return v
		end
	end
	-- all busy: steal the one that started first
	local oldest = voices[1]
	for _, v in voices do
		if v.started < oldest.started then
			oldest = v
		end
	end
	return oldest
end

-- One-shot. pos = 3D at that point (distance curve of `kind`), nil = 2D (kind "ui" goes to the UI bus, anything else
-- into the world bus, so it is muffled with the world). Empty / nil ids are skipped: the game runs without assets.
function Mix.play(soundId: string?, pos: Vector3?, volume: number?, pitch: number?, kind: string?)
	if not CLIENT or not soundId or soundId == "" then
		return
	end
	build()
	local k = kind or "default"
	local v = take()
	v.token += 1
	v.player:Stop()
	v.player.Asset = soundId
	v.player.Volume = volume or 0.8
	v.player.PlaybackSpeed = pitch or 1
	if pos then
		v.att.WorldPosition = pos
		if v.kind ~= k then
			v.emitter:SetDistanceAttenuation(curve(k))
			v.kind = k
		end
		local cam = Workspace.CurrentCamera
		local dist = if cam then (cam.CFrame.Position - pos).Magnitude else 0
		local m = cfg()
		v.eq.HighGain = AudioCurve.air(dist, m.ranges[k] or m.ranges.default, m.airCut)
		v.out.TargetInstance = v.emitter
	else
		v.eq.HighGain = 0
		v.out.TargetInstance = if k == "ui" then buses.ui else worldEq
	end
	v.busy, v.started = true, os.clock()
	v.player:Play()
	-- Ended frees the voice; this is the safety net if the asset never loads
	local mine = v.token
	task.delay(8, function()
		if v.token == mine then
			v.busy = false
		end
	end)
end

-- A long-lived player you control (loops, music, voice sheets). parent given = 3D: an emitter on that part /
-- attachment with the `kind` distance curve (the player and emitter are parented to it and go away with it).
-- No parent = 2D into bus `bus` (music, ambience, voice, ui or world).
function Mix.player(
	soundId: string?,
	opts: { parent: Instance?, bus: string?, kind: string?, looping: boolean? }?
): AudioPlayer?
	if not CLIENT then
		return nil
	end
	build()
	local o = opts or {}
	local p = Instance.new("AudioPlayer")
	p.Looping = o.looping == true
	p.Volume = 0
	if soundId and soundId ~= "" then
		p.Asset = soundId
	end
	if o.parent then
		local e = Instance.new("AudioEmitter")
		e.AudioInteractionGroup = cfg().group
		e:SetDistanceAttenuation(curve(o.kind or "default"))
		e.Parent = o.parent
		connect(p, e)
		p.Parent = o.parent
		p.Destroying:Connect(function()
			e:Destroy()
		end)
	else
		connect(p, buses[o.bus or "world"] or worldEq)
		p.Parent = root
	end
	return p
end

-- E48: a spoken line made by the engine's speech, on the voice bus (Shared/UI/Voice)
function Mix.speech(text: string, voiceId: string, pitch: number, speed: number): AudioTextToSpeech?
	if not CLIENT then
		return nil
	end
	build()
	local t = Instance.new("AudioTextToSpeech")
	t.AutoLocalize = false -- the text is already in the player's chosen language
	t.VoiceId, t.Pitch, t.Speed, t.Text = voiceId, pitch, speed, text
	connect(t, buses.voice or worldEq)
	t.Parent = root
	return t
end

function Mix.bus(name: string): AudioFader?
	if not CLIENT then
		return nil
	end
	build()
	return buses[name]
end

-- MixController's handles on the world chain (muffle EQ and room reverb)
function Mix.world(): (AudioEqualizer?, AudioReverb?)
	if not CLIENT then
		return nil, nil
	end
	build()
	return worldEq, room
end

-- for the debug overlay / tests
function Mix.stats(): { voices: number, busy: number, built: boolean }
	local busy = 0
	for _, v in voices do
		if v.busy then
			busy += 1
		end
	end
	return { voices = #voices, busy = busy, built = built }
end

-- Shell shock: MixController reads this (os.clock() when the last close blast happened and how strong it was)
Mix.shockAt = 0
Mix.shockPower = 0
function Mix.blast(pos: Vector3)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local m = cfg()
	local d = (cam.CFrame.Position - pos).Magnitude
	if d < m.shock.radius then
		local power = 1 - d / m.shock.radius
		local left = Mix.shockPower * math.max(0, 1 - (os.clock() - Mix.shockAt) / m.shock.seconds)
		if power >= left then
			Mix.shockAt, Mix.shockPower = os.clock(), power
		end
	end
end

-- Ducking: Voice marks when its line ends
Mix.voiceUntil = 0

return Mix
