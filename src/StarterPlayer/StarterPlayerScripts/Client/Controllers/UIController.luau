--!strict
-- Screen manager: one full-screen screen at a time, mouse unlock, gamepad focus, hotkeys (Config.Controls), server-driven
-- opens, language rebuild.
local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Signal = require(Shared.Util.Signal)
local Config = require(Shared.Config)

local UI = {}
-- H4: these screens show their name in the top line
local TITLED = { NewGame = true, LoadGame = true, JoinFriend = true, Extras = true }
UI.Deps = { "CameraController", "InputController" }
UI.Opened = Signal.new()
UI.Closed = Signal.new()

local camera, input: any
local gui: ScreenGui
local current: { name: string, args: any, frame: Frame }? = nil
local screens: { [string]: (any) -> () } = {}

function UI:Init(all)
	camera, input = all.CameraController, all.InputController
	gui = Instance.new("ScreenGui")
	gui.Name = "Screens"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.IgnoreGuiInset = true
	gui.Enabled = true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local folder = script.Parent.Parent:FindFirstChild("Screens")
	if folder then
		for _, m in folder:GetChildren() do
			if m:IsA("ModuleScript") then
				local ok, mod = pcall(require, m)
				if ok then
					screens[m.Name] = mod
				else
					warn("[UI] screen " .. m.Name .. " failed to load: " .. tostring(mod))
				end
			end
		end
	end
end

function UI.isOpen(): boolean
	return current ~= nil
end

function UI.current(): string?
	return current and current.name
end

function UI.close()
	if not current then
		return
	end
	local name = current.name
	current.frame:Destroy()
	current = nil
	ContextActionService:UnbindAction("EchoUIClose")
	camera.setUiOpen(false)
	GuiService.SelectedObject = nil -- E22: never leave a closed screen's button selected (see C.focusFirst)
	UI.Closed:Fire(name)
end

function UI.open(name: string, args: any?)
	local build = screens[name]
	if not build then
		return
	end
	if current then
		UI.close()
	end
	local shade = C.frame(gui, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0.35,
		BackgroundColor3 = Theme.Color.Black,
		Active = true,
	})
	-- Phase E12: the panel is a virtual root (screen fraction / scale, then UIScale), so screen content follows the
	-- UI scale and still fills the same part of the screen
	local safe = C.frame(shade, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	-- Phase E15b: the map opens almost full screen; every other screen keeps the standard panel
	local big = name == "Map" and Config.get("Interface").map.panel or nil
	Theme.virtualRoot(safe, if big then UDim2.fromScale(big[1], big[2]) else UDim2.new(0.86, 0, 0.84, 0))
	local panel = C.panel(safe, { Size = UDim2.fromScale(1, 1) })
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight =
		UDim.new(0, 14), UDim.new(0, 14), UDim.new(0, 16), UDim.new(0, 16)
	pad.Parent = panel
	C.button(panel, Loc.t("common.close"), UI.close, {
		AnchorPoint = Vector2.new(Loc.isRtl() and 0 or 1, 0),
		Position = UDim2.fromScale(Loc.isRtl() and 0 or 1, 0),
		Size = UDim2.fromOffset(100, 34),
		ZIndex = 5,
	})
	if TITLED[name] then
		C.heading(panel, Loc.t("pause.open." .. name), {
			Position = UDim2.fromOffset(if Loc.isRtl() then 130 else 0, 0),
			Size = UDim2.new(1, -130, 0, 34),
		})
	end
	local body = C.frame(panel, { Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 1, -44) })
	current = { name = name, args = args, frame = shade }
	camera.setUiOpen(true)
	ContextActionService:BindAction("EchoUIClose", function(_, state)
		if state == Enum.UserInputState.Begin then
			UI.close()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonB, Enum.KeyCode.Escape)
	local ok, err = pcall(build, { root = body, args = args, close = UI.close, gui = gui, open = UI.open })
	if not ok then
		warn("[UI] screen " .. name .. " error: " .. tostring(err))
	end
	task.defer(C.focusFirst, body) -- gamepad focus starts on the screen content, not the Close button
	UI.Opened:Fire(name)
end

function UI:Start()
	GuiService.AutoSelectGuiEnabled = true
	GuiService.GuiNavigationEnabled = true
	-- E22: keyboard / mouse players drop any gamepad selection (auto-select can pick a HUD button on its own)
	game:GetService("UserInputService").InputBegan:Connect(function(i: InputObject)
		if
			GuiService.SelectedObject
			and (
				i.UserInputType == Enum.UserInputType.Keyboard
				or i.UserInputType == Enum.UserInputType.MouseButton1
			)
		then
			GuiService.SelectedObject = nil
		end
	end)
	Net.on("OpenScreen", function(name: string, id: string)
		UI.open(name, id)
	end)
	local function rebuild()
		if current then
			UI.open(current.name, current.args)
		end
	end
	Loc.Changed:Connect(rebuild) -- a scale change needs no rebuild: the virtual root is resized in place
	-- hotkeys from Config.Controls (actions with a `screen`): press opens it, pressing again closes it. Typing in a
	-- TextBox never reaches here because InputController ignores processed input.
	local screenOf: { [string]: string } = {}
	for action, def in Config.get("Controls").actions do
		if def.screen then
			screenOf[action] = def.screen
		end
	end
	input.ActionBegan:Connect(function(action: string)
		local name = screenOf[action]
		if not name or not screens[name] then
			return
		end
		if current and current.name == name then
			UI.close()
		elseif not current then
			UI.open(name)
		end
	end)
end

return UI
