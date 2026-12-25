--!strict
-- Client side of stance + personal gear: turns Crouch / Flashlight / Ability actions into server intents (server owns
-- the result), predicts the crouch camera drop, shows the class ability + cooldown with the right key for the current
-- device, and keeps ProximityPrompt keys in sync with the player's Interact binding.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)
local Mix = require(Shared.Audio.Mix)
local DodgeLogic = require(Shared.Logic.Dodge)

local St = {}
St.Deps = { "InputController", "CameraController", "HUDController", "NightVisionController" }

local input, camera, hud, goggles: any
local flashlightOn = false

function St:Init(all)
	input, camera, hud = all.InputController, all.CameraController, all.HUDController
	goggles = all.NightVisionController
end

local function interactKey(): Enum.KeyCode?
	local name = input.keyFor("Interact")
	return name and (Enum.KeyCode :: any)[name] or nil
end

local function applyPromptKey(p: ProximityPrompt)
	if p:GetAttribute("OwnKey") then
		return -- E41: supply prompts use the Reload key (SupplyController)
	end
	local k = interactKey()
	if k then
		p.KeyboardKeyCode = k
	end
	local pad = input.padFor("Interact")
	if pad and (Enum.KeyCode :: any)[pad] then
		p.GamepadKeyCode = (Enum.KeyCode :: any)[pad]
	end
end

local function buildAbilityWidget(player: Player): (TextLabel, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "AbilityHUD", false, 4
	gui.Parent = player:WaitForChild("PlayerGui")
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -64) -- above the vitals bars and ammo counter
	frame.Size = UDim2.fromOffset(240, 34)
	frame.BackgroundColor3 = Theme.Color.Panel
	frame.BackgroundTransparency = 0.25
	frame.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Cooldown"
	fill.BackgroundColor3 = Theme.Color.Amber
	fill.BackgroundTransparency = 0.6
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = frame
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Theme.font(true)
	label.TextScaled = false
	label.TextSize = 15
	label.TextColor3 = Theme.Color.Text
	label.Parent = frame
	-- survival status line above the ability widget: bleeding / regen / water / battery
	local status = Instance.new("TextLabel")
	status.Name = "Survival"
	status.AnchorPoint = Vector2.new(0.5, 1)
	status.Position = UDim2.new(0.5, 0, 1, -102)
	status.Size = UDim2.fromOffset(360, 22)
	status.BackgroundTransparency = 1
	status.Font = Theme.font(true)
	status.TextSize = 14
	status.TextStrokeTransparency = 0.5
	status.TextColor3 = Theme.Color.Text
	status.Text = ""
	status.Parent = gui
	return label, fill
end

local function survivalText(player: Player): (string, boolean)
	local parts, urgent = {}, false
	local bleed = player:GetAttribute("Bleeding")
	if type(bleed) == "number" and bleed > 0 then
		table.insert(parts, Loc.t("survival.bleeding", { n = bleed }))
		urgent = true
	end
	local regen = player:GetAttribute("Regen")
	if type(regen) == "number" then
		table.insert(parts, Loc.t("survival.regen", { s = math.ceil(regen) }))
	end
	if player:GetAttribute("StaminaRegenMult") then
		table.insert(parts, Loc.t("survival.hydrated"))
	end
	local bat = player:GetAttribute("Battery")
	if
		type(bat) == "number"
		and not Config.get("Balance").flashlight.endless
		and (player:GetAttribute("FlashlightOn") or bat < 25)
	then
		table.insert(parts, Loc.t("survival.battery", { n = math.floor(bat) }))
		urgent = urgent or bat < 10
	end
	-- Phase E7 hazards: Frostbite warmth meter, toxic water
	local warm = player:GetAttribute("Warmth")
	if type(warm) == "number" then
		local cold = Config.get("Environment").cold
		table.insert(
			parts,
			Loc.t(player:GetAttribute("Freezing") and "survival.freezing" or "survival.warmth", { n = warm })
		)
		urgent = urgent or warm < cold.warn
	end
	if player:GetAttribute("Wading") then
		table.insert(parts, Loc.t("survival.toxic"))
		urgent = true
	end
	return table.concat(parts, "   "), urgent
end

-- H9: the quick step: pushes our own body for a moment; the server decides whether blows miss meanwhile
local lastDodge: number? = nil
local function dodge()
	local cfg, now = Config.get("Dodge"), Workspace:GetServerTimeNow()
	local player = Players.LocalPlayer
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if
		not root
		or not hum
		or hum.Health <= 0
		or hum.SeatPart
		or root.Anchored
		or player:GetAttribute("Downed")
		or player:GetAttribute("Mount")
		or player:GetAttribute("UIOpen")
		or camera.isOverridden()
		or not DodgeLogic.ready(cfg, lastDodge, now)
	then
		return
	end
	lastDodge = now
	Net.fire("Dodge")
	local at = root:FindFirstChild("RootAttachment") or root:FindFirstChild("RootRigAttachment")
	local own = not at
	if not at then
		at = Instance.new("Attachment")
		at.Parent = root
	end
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = at :: Attachment
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	push.PrimaryTangentAxis, push.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
	local way = DodgeLogic.way(hum.MoveDirection, root.CFrame.LookVector) * cfg.speed
	push.PlaneVelocity = Vector2.new(way.X, way.Z)
	push.MaxForce = root.AssemblyMass * 900
	push.Parent = root
	camera.setCrouch(cfg.dip)
	Mix.play(Config.get("Audio").gunfire.melee, nil, 0.5, 0.7)
	task.delay(cfg.time, function()
		push:Destroy()
		if own then
			at:Destroy()
		end
		camera.setCrouch(if input.isDown("Crouch") then Config.get("Controls").crouchCameraDrop else 0)
	end)
end

local function moving(): boolean
	local char = Players.LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.MoveDirection.Magnitude > 0.1
end

function St:Start()
	local player = Players.LocalPlayer
	local ctl = Config.get("Controls")

	input.ActionBegan:Connect(function(action: string)
		if action == "Dodge" then
			dodge()
		elseif action == "Crouch" and input.isDown("Sprint") and moving() then
			dodge() -- the way that works on every device
			input.set("Crouch", false)
		elseif action == "Crouch" then
			Net.fire("Crouch", true)
			camera.setCrouch(ctl.crouchCameraDrop)
		elseif action == "Flashlight" then
			local worn = player:GetAttribute("NightVision") == true
			if input.device() == "gamepad" and (flashlightOn or worn) then
				-- E56: a gamepad has no button left for the goggles: lamp, goggles, off
				goggles.set(not worn)
			else
				flashlightOn = not flashlightOn
				Net.fire("Flashlight", flashlightOn)
			end
		elseif action == "Ability" then
			Net.fire("UseAbility")
		end
	end)
	input.ActionEnded:Connect(function(action: string)
		if action == "Crouch" then
			Net.fire("Crouch", false)
			camera.setCrouch(0)
		end
	end)
	-- server is authoritative: if it refuses (downed, seated) the camera follows the replicated attribute
	player:GetAttributeChangedSignal("Crouched"):Connect(function()
		if not player:GetAttribute("Crouched") and input.isDown("Crouch") then
			input.set("Crouch", false)
		end
	end)
	player:GetAttributeChangedSignal("FlashlightOn"):Connect(function()
		flashlightOn = player:GetAttribute("FlashlightOn") == true
	end)
	player.CharacterAdded:Connect(function()
		flashlightOn = false
		camera.setCrouch(0)
	end)

	Net.on("AbilityResult", function(result: string, id: string?)
		if result == "cooldown" then
			hud.toast(Loc.t("ability.cooldown"))
		elseif result == "nothing" then
			hud.toast(Loc.t("ability.nothing"))
		elseif result == "ok" and id then
			hud.toast(Loc.t("ability." .. id), Theme.Color.Amber)
		end
	end)

	-- prompts follow the Interact binding (keyboard + gamepad)
	ProximityPromptService.PromptShown:Connect(function(p)
		applyPromptKey(p)
	end)
	input.BindingsChanged:Connect(function()
		for _, d in Workspace:GetDescendants() do
			if d:IsA("ProximityPrompt") then
				applyPromptKey(d)
			end
		end
	end)

	-- ability widget: "[Q] Rush  ·  12s"
	local label, fill = buildAbilityWidget(player)
	local acc = 0
	RunService.Heartbeat:Connect(Profile.wrap("C/Stance", function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local cls = player:GetAttribute("Class")
		local a = type(cls) == "string" and Config.get("Skills").abilities[cls] or nil
		local role = player:GetAttribute("VehicleRole")
		label.Parent.Visible = a ~= nil
			and player:GetAttribute("UIOpen") ~= true
			and (role == nil or role == "Passenger") -- E15b: hidden while driving / gunning
		local status = label.Parent.Parent:FindFirstChild("Survival") :: TextLabel?
		if status then
			local text, urgent = survivalText(player)
			status.Text = text
			status.Visible = player:GetAttribute("UIOpen") ~= true
			status.TextColor3 = urgent and Theme.Color.Red or Theme.Color.Text
		end
		if not a then
			return
		end
		local left = math.max(0, (player:GetAttribute("AbilityReadyAt") or 0) - Workspace:GetServerTimeNow())
		local key = "[" .. input.label("Ability") .. "] " .. Loc.t(a.nameKey)
		label.Text = left > 0 and string.format("%s  ·  %ds", key, math.ceil(left))
			or (key .. "  ·  " .. Loc.t("ability.ready"))
		fill.Size = UDim2.fromScale(left > 0 and (1 - left / a.cooldown) or 1, 1)
	end))
end

return St
