--!strict
-- Radio chatter with speaker name (subtitled; respects the subtitles setting), squad quick-chat feed, collectible reader.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Theme = require(Shared.UI.Theme)
local Config = require(Shared.Config)
local Voice = require(Shared.UI.Voice)

local R = {}
R.Deps = { "HUDController", "AudioController" }
local hud, audio: any
local queue: { { string } } = {}
local playing = false
local cut = false -- the line on air belongs to a place we have left

function R:Init(all)
	hud, audio = all.HUDController, all.AudioController
end

local function seconds(text: string): number
	return math.clamp(#text / 14, 3, 9)
end

local function pump()
	if playing then
		return
	end
	playing = true
	task.spawn(function()
		while #queue > 0 do
			local item = table.remove(queue, 1) :: { string }
			cut = false
			local text = Loc.t(item[2])
			audio.play(Config.get("Audio").radio.open, nil, 0.4)
			-- E15b: spoken line when the voice sheets are uploaded; the subtitle stays up as long as the voice
			local spoken = Voice.say(item[2], { radio = true, speaker = item[3] or item[1] })
			local hold = math.max(seconds(text), (spoken or 0) + 0.3)
			if Players.LocalPlayer:GetAttribute("Setting_subtitles") ~= false then
				hud.subtitle("[" .. Loc.t(item[1]) .. "] " .. text, hold)
			end
			local till = os.clock() + hold + 0.4
			while os.clock() < till and not cut do
				task.wait(0.1)
			end
		end
		playing = false
	end)
end

function R.say(speakerKey: string, lineKey: string)
	table.insert(queue, { speakerKey, lineKey })
	pump()
end

-- H8: another chapter or place begins: what was still waiting belongs to the old one
function R.clear()
	table.clear(queue)
	if playing then
		cut = true
		Voice.stop()
		hud.subtitle("", 0)
	end
end

function R:Start()
	Voice.warm()
	Loc.Changed:Connect(Voice.warm)
	Net.on("Radio", function(speakerKey: string, lineKey: string, voice: string?)
		table.insert(queue, { speakerKey, lineKey, voice })
		pump()
	end)
	Net.on("QuickChatShow", function(name: string, key: string)
		hud.toast(name .. ": " .. Loc.t(key), Theme.Color.Green)
	end)
	Net.on("Collected", function(_id: string, kind: string, titleKey: string, textKey: string)
		-- documents/audio logs play their text through the radio channel so they are readable in the moment
		if kind == "document" or kind == "audiolog" then
			R.say(titleKey, textKey)
		end
	end)
end

return R
