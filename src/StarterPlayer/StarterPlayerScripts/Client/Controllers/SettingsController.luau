--!strict
-- Client settings store: applies language, sensitivity (mouse + gamepad), invert-Y, FOV, sprint/crouch hold-or-toggle,
-- audio volume, graphics quality; persists through SetSetting.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Signal = require(Shared.Util.Signal)
local Config = require(Shared.Config)

local S = {}
S.Deps = { "CameraController", "InputController" }
S.Changed = Signal.new() -- (key, value)

local defaults: { [string]: any } = {
	lang = "en",
	sens = 1,
	shake = 1,
	flash = 1,
	subtitles = true,
	textScale = 1,
	colorblind = "none",
	highContrast = false,
	dyslexia = false,
	toggleAim = false,
	aimAssist = false,
	reducedMotion = false,
	master = 1,
	music = 0.7,
	sfx = 1,
	voice = 1, -- Phase E17: spoken lines (Audio API voice bus)
	graphics = "auto", -- H6: Config/Graphics
	view = "first", -- H6: "first" | "third" person
	crosshair = true,
	flightAssist = "mouse", -- E22: mouse flight by default
	-- controls (Phase E1)
	sprintMode = "hold",
	crouchMode = "toggle",
	fov = 75,
	invertY = false,
	padSens = 1,
	-- Phase E12: UI size multiplier on top of the automatic viewport scale
	uiScale = 1,
	-- Phase E14: round minimap in the top-left corner
	minimap = true,
	skyBeams = true, -- Phase E23: coloured beams over boss lairs, outposts and side missions
	missionBeam = true, -- E44: the current objective's beam
	guideTrail = true, -- E62: arrows on the ground towards the goal
}
local values: { [string]: any } = table.clone(defaults)
local camera: any
local input: any

function S:Init(all)
	camera, input = all.CameraController, all.InputController
end

function S.get(key: string): any
	return values[key]
end

local function apply(key: string, v: any)
	local player = Players.LocalPlayer
	if key == "lang" then
		Loc.setLanguage(v)
	elseif key == "sens" then
		camera.setSensitivity(v)
	elseif key == "padSens" then
		camera.setGamepadSensitivity(v)
	elseif key == "invertY" then
		camera.setInvertY(v)
	elseif key == "fov" then
		local c = Config.get("Controls")
		camera.setBaseFov(math.clamp(v, c.fovMin, c.fovMax))
	elseif key == "shake" then
		camera.setShakeScale(v)
		player:SetAttribute("ScreenShake", v)
	elseif key == "flash" then
		player:SetAttribute("FlashIntensity", v)
	elseif key == "master" then
		SoundService.Volume = v
	elseif key == "view" then
		camera.setThird(v == "third")
	end
	player:SetAttribute("Setting_" .. key, v)
end

function S.set(key: string, v: any)
	if defaults[key] == nil then
		return
	end
	values[key] = v
	apply(key, v)
	Net.fire("SetSetting", key, v)
	S.Changed:Fire(key, v)
end

function S:Start()
	input.ActionBegan:Connect(function(a)
		if a == "View" and not camera.uiOpen() and not camera.isOverridden() then
			S.set("view", if values.view == "third" then "first" else "third")
		end
	end)
	Net.on("ProfileUpdate", function(u)
		if type(u) == "table" and u.settings then
			for k, v in u.settings do
				if defaults[k] ~= nil and typeof(v) == typeof(defaults[k]) then
					values[k] = v
					apply(k, v)
					S.Changed:Fire(k, v)
				end
			end
		end
	end)
	-- default language from the player's Roblox locale on first run
	local loc = Players.LocalPlayer.LocaleId
	if string.sub(loc, 1, 2) == "ar" then
		S.set("lang", "ar")
	elseif string.sub(loc, 1, 2) == "fr" then
		S.set("lang", "fr")
	end
end

return S
