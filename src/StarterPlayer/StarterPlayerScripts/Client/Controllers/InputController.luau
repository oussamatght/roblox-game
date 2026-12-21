--!strict
-- One abstraction over keyboard/mouse, gamepad (Xbox) and touch. Bindings come from Config.Controls; keyboard keys are
-- rebindable (persisted as settings "key_<Action>", conflicts resolved by swapping through Logic.Controls). Sprint and
-- Crouch follow the player's hold/toggle settings. Mouse wheel cycles weapons. Consumers listen to ActionBegan/Ended.
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Signal = require(Shared.Util.Signal)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local Controls = require(Shared.Logic.Controls)

local Input = {}
Input.Deps = {}
Input.ActionBegan = Signal.new()
Input.ActionEnded = Signal.new()
Input.BindingsChanged = Signal.new()
Input.DeviceChanged = Signal.new() -- ("keyboard" | "gamepad" | "touch")

local cfg = Config.get("Controls")
local actions = cfg.actions
local keyboard: Controls.Map = Controls.resolve(actions, nil)
local gamepad: { [string]: string } = {}
for action, def in actions do
	if def.pad then
		gamepad[action] = def.pad
	end
end
local down: { [string]: boolean } = {}
local lastWheel = 0
local device = "keyboard"
local capturing = false -- Settings is waiting for a key: swallow it so it doesn't also trigger an action

-- short, readable labels for prompts and the controls list
local PRETTY: { [string]: string } = {
	LeftShift = "Shift",
	RightShift = "RShift",
	LeftControl = "Ctrl",
	RightControl = "RCtrl",
	LeftAlt = "Alt",
	MouseButton1 = "LMB",
	MouseButton2 = "RMB",
	MouseButton3 = "MMB",
	MouseWheelUp = "Wheel ↑",
	MouseWheelDown = "Wheel ↓",
	One = "1",
	Two = "2",
	Three = "3",
	Four = "4",
	Five = "5",
	Six = "6",
	Seven = "7",
	Eight = "8",
	Nine = "9",
	Zero = "0",
	Tab = "Tab",
	Space = "Space",
	Return = "Enter",
	Backspace = "Bksp",
	CapsLock = "Caps",
	ButtonA = "A",
	ButtonB = "B",
	ButtonX = "X",
	ButtonY = "Y",
	ButtonL1 = "LB",
	ButtonR1 = "RB",
	ButtonL2 = "LT",
	ButtonR2 = "RT",
	ButtonL3 = "LS click",
	ButtonR3 = "RS click",
	DPadUp = "D-pad ↑",
	DPadDown = "D-pad ↓",
	DPadLeft = "D-pad ←",
	DPadRight = "D-pad →",
	ButtonSelect = "View",
	ButtonStart = "Menu",
	Thumbstick1 = "Left stick",
}

-- E15b: keyboard keys are shown with the player's own key labels (AZERTY shows Z for the W position, M for
-- Semicolon). Key codes are QWERTY positions; GetStringForKeyCode gives the printed label.
function Input.pretty(name: string?): string
	if not name then
		return "—"
	end
	if PRETTY[name] then
		return PRETTY[name]
	end
	local ok, label = pcall(function()
		return UserInputService:GetStringForKeyCode((Enum.KeyCode :: any)[name])
	end)
	if ok and type(label) == "string" and #label > 0 and #label <= 3 then
		return string.upper(label)
	end
	return name
end

-- true when the keyboard is AZERTY (the Q position is printed A)
function Input.isAzerty(): boolean
	local ok, label = pcall(function()
		return UserInputService:GetStringForKeyCode(Enum.KeyCode.Q)
	end)
	return ok and type(label) == "string" and string.upper(label) == "A"
end

function Input.isDown(action: string): boolean
	return down[action] == true
end

local function set(action: string, on: boolean)
	if down[action] == on then
		return
	end
	down[action] = on
	if on then
		Input.ActionBegan:Fire(action)
	else
		Input.ActionEnded:Fire(action)
	end
end
Input.set = set -- used by touch buttons and tests

-- "hold" | "toggle" for actions with a modeSetting (sprintMode / crouchMode), else the config mode
local function modeOf(action: string): string
	local def = actions[action]
	if def and def.modeSetting then
		local s = Players.LocalPlayer:GetAttribute("Setting_" .. def.modeSetting)
		if s == "hold" or s == "toggle" then
			return s
		end
	end
	return def and def.mode or "hold"
end

local function press(action: string)
	if modeOf(action) == "toggle" then
		set(action, not down[action])
	else
		set(action, true)
	end
end

local function release(action: string)
	if modeOf(action) ~= "toggle" then
		set(action, false)
	end
end

function Input.bindings(): Controls.Map
	return table.clone(keyboard)
end

function Input.keyFor(action: string): string?
	return keyboard[action]
end

function Input.padFor(action: string): string?
	return gamepad[action]
end

-- label for the device the player is using right now
function Input.label(action: string): string
	if device == "gamepad" then
		return Input.pretty(gamepad[action])
	end
	return Input.pretty(keyboard[action])
end

function Input.setCapture(on: boolean)
	capturing = on
end

-- name of the key/button an InputObject represents (KeyCode name, else UserInputType name e.g. MouseButton2)
function Input.nameOf(input: InputObject): string
	if input.KeyCode ~= Enum.KeyCode.Unknown then
		return input.KeyCode.Name
	end
	return input.UserInputType.Name
end

function Input.device(): string
	return device
end

-- returns ok, reason, displacedAction. On a conflict the two actions swap keys, so nothing is ever unbound.
function Input.rebind(action: string, key: string): (boolean, string?, string?)
	local ok, why = Controls.check(actions, keyboard, action, key)
	if not ok and why ~= "conflict" then
		return false, why, nil
	end
	local newMap, displaced = Controls.swap(keyboard, action, key)
	keyboard = newMap
	Net.fire("SetSetting", "key_" .. action, key)
	if displaced then
		Net.fire("SetSetting", "key_" .. displaced, keyboard[displaced])
	end
	Input.BindingsChanged:Fire()
	return true, nil, displaced
end

function Input.resetBindings()
	for action, def in actions do
		if def.rebind ~= false and keyboard[action] ~= def.key then
			Net.fire("SetSetting", "key_" .. action, def.key)
		end
	end
	keyboard = Controls.resolve(actions, nil)
	Input.BindingsChanged:Fire()
end

-- Phase E15b: keyboard layout preset (Config.Controls.layouts): qwerty / azerty. Saved like single rebinds.
function Input.applyLayout(name: string): boolean
	local layout = cfg.layouts[name]
	if not layout then
		return false
	end
	local newMap, changed = Controls.applyLayout(keyboard, layout)
	if #Controls.conflicts(newMap) > 0 then
		return false
	end
	keyboard = newMap
	for _, action in changed do
		Net.fire("SetSetting", "key_" .. action, keyboard[action])
	end
	Input.BindingsChanged:Fire()
	return true
end

function Input.layout(): string?
	return Controls.layoutOf(keyboard, cfg.layouts)
end

local layoutChecked = false
function Input.loadBindings(settings: { [string]: any })
	keyboard = Controls.resolve(actions, settings)
	Input.BindingsChanged:Fire()
	-- E15b: once per profile pick the preset for the player's keyboard; also repairs the first E15b AZERTY preset,
	-- which wrongly moved the walk keys to Z/Q codes
	if not layoutChecked and settings.kbLayoutV ~= cfg.layoutVersion then
		layoutChecked = true
		local oldAzerty = keyboard.MoveForward == "Z" and keyboard.MoveLeft == "Q"
		if Input.isAzerty() then
			Input.applyLayout("azerty")
		elseif oldAzerty then
			Input.applyLayout("qwerty")
		end
		Net.fire("SetSetting", "kbLayoutV", cfg.layoutVersion)
	end
end

local function match(input: InputObject): { string }
	local name = Input.nameOf(input)
	local isPad = string.find(input.UserInputType.Name, "Gamepad") ~= nil
	local out = {}
	for action, key in (isPad and gamepad or keyboard) :: any do
		if key == name then
			table.insert(out, action)
		end
	end
	return out
end

local function setDevice(d: string)
	if d ~= device then
		device = d
		Input.DeviceChanged:Fire(d)
	end
end

local function touchUi()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchControls"
	gui.ResetOnSpawn, gui.IgnoreGuiInset = false, true
	gui.DisplayOrder = 5
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function button(action: string, label: string, pos: UDim2, size: number)
		local b = Instance.new("TextButton")
		b.Name = action
		b.Size = UDim2.fromOffset(size, size)
		b.AnchorPoint = Vector2.new(1, 1)
		b.Position = pos
		b.BackgroundColor3 = Color3.fromRGB(45, 52, 30)
		b.BackgroundTransparency = 0.35
		b.TextColor3 = Color3.fromRGB(235, 160, 30)
		b.Font = Enum.Font.Michroma
		b.TextSize = 14
		b.Text = label
		b.AutoButtonColor = false
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = b
		b.Parent = gui
		b.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.Touch then
				press(action)
			end
		end)
		b.InputEnded:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.Touch then
				if modeOf(action) == "press" then
					set(action, false)
				else
					release(action)
				end
			end
		end)
	end
	-- right thumb cluster: combat; left of it: movement + utility; edge column: weapon slots
	button("Fire", "FIRE", UDim2.new(1, -30, 1, -110), 96)
	button("Aim", "AIM", UDim2.new(1, -140, 1, -50), 64)
	button("Reload", "R", UDim2.new(1, -30, 1, -220), 56)
	button("Throw", "G", UDim2.new(1, -90, 1, -230), 48)
	button("Ability", "Q", UDim2.new(1, -150, 1, -260), 48)
	button("Medkit", "+", UDim2.new(1, -150, 1, -200), 48)
	button("Sprint", "RUN", UDim2.new(0, 190, 1, -150), 60)
	button("Crouch", "▼", UDim2.new(0, 260, 1, -110), 52)
	button("Flashlight", "☀", UDim2.new(1, -210, 1, -140), 44)
	button("Slot1", "1", UDim2.new(1, -30, 0.5, -60), 44)
	button("Slot2", "2", UDim2.new(1, -30, 0.5, -10), 44)
	button("Slot3", "3", UDim2.new(1, -30, 0.5, 40), 44)
	-- E32 (owner: "playable on phone"): all 6 weapon slots, drop, missions
	button("Slot4", "4", UDim2.new(1, -80, 0.5, -60), 44)
	button("Slot5", "5", UDim2.new(1, -80, 0.5, -10), 44)
	button("Slot6", "6", UDim2.new(1, -80, 0.5, 40), 44)
	button("DropWeapon", "⇣", UDim2.new(1, -80, 0.5, -110), 44)
	button("Inventory", "▤", UDim2.new(0, 60, 0, 120), 44)
	button("Map", "⌖", UDim2.new(0, 110, 0, 120), 44)
	button("Pause", "Ⅱ", UDim2.new(0, 160, 0, 120), 44)
	button("Missions", "!", UDim2.new(0, 210, 0, 120), 44)
end

local function humanoid(): Humanoid?
	local character = Players.LocalPlayer.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

function Input:Start()
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or capturing then
			return
		end
		local isPad = string.find(input.UserInputType.Name, "Gamepad") ~= nil
		if isPad then
			setDevice("gamepad")
		elseif
			input.UserInputType == Enum.UserInputType.Keyboard
			or string.find(input.UserInputType.Name, "Mouse")
		then
			setDevice("keyboard")
		elseif input.UserInputType == Enum.UserInputType.Touch then
			setDevice("touch")
		end
		for _, a in match(input) do
			press(a)
			if a == "Jump" and isPad then
				local hum = humanoid()
				if hum then
					hum.Jump = true
				end
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		for _, a in match(input) do
			release(a)
			if a == "Jump" and string.find(input.UserInputType.Name, "Gamepad") then
				local hum = humanoid()
				if hum then
					hum.Jump = false
				end
			end
		end
	end)
	-- mouse wheel: weapon cycling (rate-limited so one notch = one switch)
	UserInputService.InputChanged:Connect(function(input, processed)
		if processed or input.UserInputType ~= Enum.UserInputType.MouseWheel then
			return
		end
		local now = os.clock()
		if now - lastWheel < cfg.wheelCooldown then
			return
		end
		lastWheel = now
		local action = input.Position.Z > 0 and "PrevWeapon" or "NextWeapon"
		set(action, true)
		task.defer(set, action, false)
	end)
	-- toggled states reset on respawn so the new character doesn't start crouched
	Players.LocalPlayer.CharacterAdded:Connect(function()
		for _, a in { "Crouch", "Sprint", "Aim" } do
			set(a, false)
		end
	end)
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		setDevice("touch")
		touchUi()
	elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		setDevice("gamepad")
	end
	Net.on("ProfileUpdate", function(update)
		if type(update) == "table" and update.settings then
			Input.loadBindings(update.settings)
		end
	end)
end

return Input
