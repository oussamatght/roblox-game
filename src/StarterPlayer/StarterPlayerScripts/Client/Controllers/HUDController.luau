--!strict
-- In-game HUD: vitals, ammo, crosshair, hit markers, damage direction, compass, objective line, radio subtitle.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Rtl = require(Shared.UI.Rtl)
local Config = require(Shared.Config)
local Net = require(Shared.Net.Client)

local HUD = {}
HUD.Deps = { "WeaponController", "UIController" }
HUD.LazyDeps = { "InputController", "CameraController" } -- E36 menu bar: key hints and the free-cursor toggle

local gui: ScreenGui
local refs: { [string]: any } = {}
local weapon: any
local ui: any
local input: any
local camera: any

local function make<T>(class: string, props: { [string]: any }, parent: Instance?): T
	local i = Instance.new(class)
	for k, v in props do
		(i :: any)[k] = v
	end
	i.Parent = parent
	return i :: any
end

local function label(
	parent: Instance,
	name: string,
	pos: UDim2,
	size: UDim2,
	textSize: number,
	heading: boolean,
	anchor: Vector2?
): TextLabel
	local l = make("TextLabel", {
		Name = name,
		Text = "",
		BackgroundTransparency = 1,
		Position = pos,
		Size = size,
		AnchorPoint = anchor or Vector2.zero,
		TextColor3 = Theme.text(),
		Font = Theme.font(heading),
		TextSize = Theme.size(textSize),
		TextStrokeTransparency = 0.6,
		TextXAlignment = Loc.alignStart(),
	}, parent) :: TextLabel
	-- Phase E12: follows the reading direction and language font after a language switch
	Rtl.mark(l, "start")
	Rtl.markFont(l, heading)
	return l
end

-- fixed alignment (numbers in the ammo block stay right-aligned in every language)
local function fixAlign(l: TextLabel, a: Enum.TextXAlignment)
	l.TextXAlignment = a
	l:SetAttribute("Rtl", nil)
end

local function bar(parent: Instance, name: string, y: number, color: Color3): Frame
	local back = make("Frame", {
		Name = name,
		Position = UDim2.new(0, 0, 0, y),
		Size = UDim2.new(1, 0, 0, 14),
		BackgroundColor3 = Theme.Color.Black,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
	}, parent) :: Frame
	local fill = make(
		"Frame",
		{ Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BorderSizePixel = 0 },
		back
	) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 3) }, back)
	make("UICorner", { CornerRadius = UDim.new(0, 3) }, fill)
	return fill
end

function HUD:Init(all)
	weapon = all.WeaponController
	ui = all.UIController
	input, camera = all.InputController, all.CameraController
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Phase E14: Roblox's own health bar drew over the wallet (top-right) after taking damage; the HUD has its own
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)
	gui = make("ScreenGui", {
		Name = "HUD",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		DisplayOrder = 1,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, pg) :: ScreenGui

	-- Compact top-left map card. It opens the full map when pressed.
	local mapCard = make("TextButton", {
		Name = "MapCard",
		Position = UDim2.new(0, 16, 0, 16),
		Size = UDim2.fromOffset(116, 116),
		BackgroundColor3 = Theme.Color.Panel,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Text = Loc.t("pause.open.Map"),
		TextColor3 = Theme.Color.Amber,
		Font = Theme.font(true),
		TextSize = Theme.size(18),
		AutoButtonColor = true,
		Active = true,
	}, gui) :: TextButton
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, mapCard)
	local mapStroke =
		make("UIStroke", { Color = Theme.Color.Amber, Transparency = 0.35, Thickness = 2 }, mapCard)
	mapStroke.Parent = mapCard
	Rtl.markFont(mapCard, true)
	mapCard:SetAttribute("TextKey", "pause.open.Map") -- re-translated on a language switch
	mapCard.Activated:Connect(function()
		ui.open("Map")
	end)

	-- Always-visible wallet.
	local wallet = make("Frame", {
		Name = "Wallet",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(180, 34),
		BackgroundColor3 = Theme.Color.Panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	}, gui)
	make("UICorner", { CornerRadius = Theme.Radius }, wallet)
	refs.credits = make("TextLabel", {
		Name = "Credits",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "$ 0",
		TextColor3 = Theme.Color.Amber,
		Font = Theme.font(true),
		TextSize = Theme.size(20),
	}, wallet)

	-- Phase E14: money pop-ups under the wallet: "+$6 · Zombie kill", merged while the same reason repeats
	local deltas = make("Frame", {
		Name = "MoneyDeltas",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 54),
		Size = UDim2.fromOffset(240, 120),
		BackgroundTransparency = 1,
	}, gui)
	make("UIListLayout", {
		Padding = UDim.new(0, 2),
		HorizontalAlignment = Enum.HorizontalAlignment.Right, -- rtl-ok: under the wallet, which stays top-right
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, deltas)
	refs.moneyDeltas = deltas

	-- E36: menu bar under the wallet: one button per page, with its key for the device in use.
	-- On PC the mouse is locked to aim: Left Alt (FreeCursor) frees it so the bar can be clicked.
	local barCfg = Config.get("Interface").hudBar
	if barCfg.enabled then
		local menuBar = make("Frame", {
			Name = "MenuBar",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -16, 0, barCfg.top),
			Size = UDim2.fromOffset(barCfg.width, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}, gui)
		make("UIListLayout", {
			Padding = UDim.new(0, barCfg.gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}, menuBar)
		refs.menuBar = {}
		refs.menuBarFrame = menuBar
		for i, it in barCfg.items do
			local b = make("TextButton", {
				Name = "Bar_" .. it.screen,
				LayoutOrder = i,
				Size = UDim2.new(1, 0, 0, barCfg.rowHeight),
				BackgroundColor3 = Theme.Color.Panel,
				BackgroundTransparency = 0.2,
				BorderSizePixel = 0,
				Text = Loc.t(it.key),
				TextColor3 = Theme.Color.Text,
				Font = Theme.font(false),
				TextSize = Theme.size(15),
				AutoButtonColor = true,
			}, menuBar) :: TextButton
			make("UICorner", { CornerRadius = Theme.Radius }, b)
			b.Activated:Connect(function()
				-- the page shows its own cursor; drop the bar's so closing the page locks the mouse again
				camera.setUiOpen(false, "cursor")
				ui.open(it.screen)
			end)
			table.insert(refs.menuBar, { button = b, item = it })
		end
		refs.menuHint = make("TextLabel", {
			Name = "Hint",
			LayoutOrder = #barCfg.items + 1,
			Size = UDim2.new(1, 0, 0, Theme.size(16)),
			BackgroundTransparency = 1,
			Text = "",
			TextColor3 = Theme.Color.Amber,
			Font = Theme.font(false),
			TextSize = Theme.size(13),
			TextWrapped = true,
		}, menuBar)
	end

	-- vitals bottom-left
	local vit = make("Frame", {
		Name = "Vitals",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 1, -90),
		Size = UDim2.fromOffset(220, 60),
	}, gui)
	refs.health = bar(vit, "Health", 0, Theme.Color.Red)
	refs.armor = bar(vit, "Armor", 20, Theme.Color.Steel)
	refs.stamina = bar(vit, "Stamina", 40, Theme.Color.Amber)
	-- E31: no stamina bar while running never tires you (Balance.staminaEnabled)
	local staminaBack = refs.stamina.Parent :: Frame
	staminaBack.Visible = Config.get("Balance").staminaEnabled

	-- ammo bottom-right
	local am = make("Frame", {
		Name = "Ammo",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -16),
		Size = UDim2.fromOffset(240, 80),
	}, gui)
	refs.weaponName = label(am, "WeaponName", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 22), 16, false)
	fixAlign(refs.weaponName, Enum.TextXAlignment.Right)
	refs.mag = label(am, "Mag", UDim2.new(0, 0, 0, 20), UDim2.new(0.6, 0, 0, 50), 44, true)
	fixAlign(refs.mag, Enum.TextXAlignment.Right)
	refs.reserve = label(am, "Reserve", UDim2.new(0.6, 6, 0, 36), UDim2.new(0.4, -6, 0, 30), 22, false)
	refs.reserve.TextColor3 = Theme.Color.TextDim
	-- E15b: the rifle's ammo means nothing while driving, flying or on a turret (passengers keep it: they shoot)
	local function seatedHide()
		local role = Players.LocalPlayer:GetAttribute("VehicleRole")
		am.Visible = role == nil or role == "Passenger"
		if refs.weaponBar then
			refs.weaponBar.Visible = role == nil or role == "Passenger"
		end
		-- E38: the vehicle panel uses the top-right corner while you are in any seat
		-- E45: phones use the touch row under the wallet instead of the column
		if refs.menuBarFrame then
			refs.menuBarFrame.Visible = role == nil and not input.isTouch()
		end
	end
	Players.LocalPlayer:GetAttributeChangedSignal("VehicleRole"):Connect(seatedHide)
	seatedHide()

	-- Bottom weapon bar: 1/2/3 match the in-game loadout slots and switch through the same server-authoritative EquipSlot path.
	local weaponBar = make("Frame", {
		Name = "WeaponBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(642, 64),
		BackgroundTransparency = 1,
	}, gui) :: Frame
	make("UIListLayout", {
		Padding = UDim.new(0, 6),
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, weaponBar)
	refs.weaponBar = weaponBar
	refs.weaponSlots = {}
	local slotIds = { "primary", "secondary", "melee", "slot4", "slot5", "slot6" }
	for i, slotId in slotIds do
		local slot = make("TextButton", {
			Name = "WeaponSlot" .. i,
			LayoutOrder = i,
			Size = UDim2.fromOffset(102, 58),
			BackgroundColor3 = Theme.Color.Panel,
			BackgroundTransparency = 0.18,
			BorderSizePixel = 0,
			Text = i .. "\n",
			TextColor3 = Theme.text(),
			Font = Theme.font(true),
			TextSize = Theme.size(14),
			AutoButtonColor = true,
		}, weaponBar) :: TextButton
		make("UICorner", { CornerRadius = Theme.Radius }, slot)
		make("UIStroke", { Color = Theme.Color.TextDim, Thickness = 1, Transparency = 0.55 }, slot)
		-- E45: long names shrink to fit the slot (they overflowed into the next slot on phones)
		slot.TextScaled, slot.TextWrapped = true, true
		make("UITextSizeConstraint", { MaxTextSize = Theme.size(14) }, slot)
		make("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3) }, slot)
		slot.Activated:Connect(function()
			Net.fire("EquipSlot", slotId)
		end)
		refs.weaponSlots[slotId] = slot
	end
	seatedHide()

	-- E45 phone layout (Config/Interface.touch): ammo under the touch row, money pop-ups left of the wallet,
	-- narrower weapon slots; back to the PC places when the preferred input changes
	local function touchLayout(on: boolean)
		local tc = Config.get("Interface").touch
		if on then
			am.AnchorPoint, am.Position = Vector2.new(1, 0), UDim2.new(1, -16, 0, tc.ammoTop)
			deltas.Position = UDim2.new(1, -tc.deltasRight, 0, 16)
		else
			am.AnchorPoint, am.Position = Vector2.new(1, 1), UDim2.new(1, -16, 1, -16)
			deltas.Position = UDim2.new(1, -16, 0, 54)
		end
		-- H9: a narrow window leaves the bars on the left and the ammunition on the right free
		local room = (gui.AbsoluteSize.X / Theme.Scale - 2 * tc.barSides) / #slotIds - 6
		local w = if on then tc.slotWidth else math.clamp(math.floor(room), tc.slotWidth, 102)
		for _, slot in refs.weaponSlots do
			slot.Size = UDim2.fromOffset(w, 58)
		end
		weaponBar.Size = UDim2.fromOffset(6 * w + 5 * 6, 64)
		weaponBar.Position = UDim2.new(0.5, if on then tc.barShift else 0, 1, -16)
		seatedHide()
	end
	input.TouchLayoutChanged:Connect(touchLayout)
	touchLayout(input.isTouch())
	local function again()
		touchLayout(input.isTouch())
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(again)
	Theme.ScaleChanged:Connect(again)

	-- crosshair + hit marker
	local ch = make("Frame", {
		Name = "Crosshair",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(40, 40),
	}, gui)
	refs.cross = ch
	for _, s in { { 0, -12, 2, 8 }, { 0, 12, 2, 8 }, { -12, 0, 8, 2 }, { 12, 0, 8, 2 } } do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, s[1], 0.5, s[2]),
			Size = UDim2.fromOffset(s[3], s[4]),
			BackgroundColor3 = Theme.text(),
			BorderSizePixel = 0,
		}, ch)
	end
	refs.hit = make("TextLabel", {
		Name = "HitMarker",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(40, 40),
		Text = "✕",
		TextSize = 34,
		Font = Enum.Font.SourceSansBold,
		TextColor3 = Color3.new(1, 1, 1),
		TextTransparency = 1,
	}, gui)

	-- damage direction ring
	refs.ring = make("Frame", {
		Name = "DamageRing",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(300, 300),
	}, gui)

	-- compass strip
	refs.compass = make("TextLabel", {
		Name = "Compass",
		BackgroundTransparency = 0.6,
		BackgroundColor3 = Theme.Color.Black,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(280, 26),
		TextColor3 = Theme.Color.Amber,
		Font = Enum.Font.Code,
		TextSize = 18,
		Text = "",
	}, gui)

	-- objective + subtitle
	-- E49: under the minimap and the TEST button (it used to lie behind the map), on a dark plate that fits the text
	refs.objective = label(gui, "Objective", UDim2.new(0, 16, 0, 284), UDim2.fromOffset(300, 0), 16)
	refs.objective.AutomaticSize = Enum.AutomaticSize.Y
	refs.objective.BackgroundColor3 = Theme.Color.Black
	refs.objective.BackgroundTransparency = 1
	local objPad = Instance.new("UIPadding")
	objPad.PaddingLeft, objPad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	objPad.PaddingTop, objPad.PaddingBottom = UDim.new(0, 5), UDim.new(0, 5)
	objPad.Parent = refs.objective
	refs.objective.TextWrapped = true

	-- Phase E13: "progress not saving" badge, shown while the server flags this session (ProfileUnsaved attribute)
	local unsaved = make("TextLabel", {
		Name = "Unsaved",
		BackgroundColor3 = Theme.Color.Red,
		BackgroundTransparency = 0.25,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 84),
		Size = UDim2.fromOffset(420, 24),
		Font = Theme.font(true),
		TextSize = Theme.size(14),
		TextColor3 = Theme.Color.Text,
		Text = Loc.t("data.unsaved"),
		Visible = false,
	}, gui) :: TextLabel
	unsaved:SetAttribute("TextKey", "data.unsaved") -- re-translated on a language switch
	Rtl.markFont(unsaved, true)
	make("UICorner", { CornerRadius = Theme.Radius }, unsaved)
	local me = Players.LocalPlayer
	local function showUnsaved()
		-- E64: in test mode the badge says so (amber), otherwise it warns (red)
		local test = me:GetAttribute("TestMode") == true
		local key = if test then "test.free.badge" else "data.unsaved"
		unsaved:SetAttribute("TextKey", key)
		unsaved.Text = Loc.t(key)
		unsaved.BackgroundColor3 = if test then Theme.Color.Black else Theme.Color.Red
		unsaved.TextColor3 = if test then Theme.Color.Amber else Theme.Color.Text
		unsaved.Visible = test or me:GetAttribute("ProfileUnsaved") ~= nil
	end
	me:GetAttributeChangedSignal("TestMode"):Connect(showUnsaved)
	me:GetAttributeChangedSignal("ProfileUnsaved"):Connect(showUnsaved)
	showUnsaved()
	refs.subtitle = make("TextLabel", {
		Name = "Subtitle",
		BackgroundColor3 = Theme.Color.Black,
		BackgroundTransparency = 0.5,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -110),
		Size = UDim2.fromOffset(560, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextColor3 = Theme.text(),
		Font = Theme.font(false),
		TextSize = Theme.size(20),
		TextWrapped = true,
		Text = "",
		Visible = false,
	}, gui)
	Rtl.markFont(refs.subtitle, false)
	Rtl.markFont(refs.credits, true)

	-- toast area
	refs.toasts = make("Frame", {
		Name = "Toasts",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 60),
		Size = UDim2.fromOffset(300, 300),
	}, gui)
	make("UIListLayout", {
		Padding = UDim.new(0, 6),
		HorizontalAlignment = Enum.HorizontalAlignment.Right, -- rtl-ok: toasts hug the right edge
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, refs.toasts)
end

function HUD.toast(text: string, color: Color3?)
	local t = make("TextLabel", {
		BackgroundColor3 = Theme.Color.Panel,
		BackgroundTransparency = 0.2,
		Size = UDim2.fromOffset(0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		Text = "  " .. text .. "  ",
		TextColor3 = color or Theme.text(),
		Font = Theme.font(false),
		TextSize = Theme.size(18),
	}, refs.toasts)
	make("UICorner", { CornerRadius = Theme.Radius }, t)
	task.delay(3.5, function()
		TweenService:Create(t, Theme.Tween, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		task.wait(0.2)
		t:Destroy()
	end)
end

function HUD.subtitle(text: string, seconds: number)
	refs.subtitle.Text = text
	refs.subtitle.Visible = true
	local mine = text
	task.delay(seconds, function()
		if refs.subtitle.Text == mine then
			refs.subtitle.Visible = false
		end
	end)
end

function HUD.setObjective(text: string)
	refs.objective.Text = text == "" and "" or ("▶ " .. text)
	refs.objective.BackgroundTransparency = if text == "" then 1 else 0.45
end

local function refreshAmmo()
	local cfg = weapon.cfg()
	-- E31: the ammo the gun uses, next to its name
	local ammoCfg = Config.get("Ammo")[cfg.ammoType or ""]
	refs.weaponName.Text = Loc.t(cfg.nameKey) .. (if ammoCfg then "  ·  " .. Loc.t(ammoCfg.nameKey) else "")
	if cfg.kind == "melee" then
		refs.mag.Text, refs.reserve.Text = "—", ""
	else
		refs.mag.Text = tostring(weapon.state.mag)
		refs.reserve.Text = "/ " .. weapon.state.reserve
		refs.mag.TextColor3 = weapon.state.mag <= math.ceil(cfg.mag * 0.25) and Theme.Color.Red
			or Theme.text()
	end
	local slotIds = { "primary", "secondary", "melee", "slot4", "slot5", "slot6" }
	for i, slotId in slotIds do
		local button = refs.weaponSlots[slotId]
		if button then
			local weaponId = weapon.state.slots[slotId]
			local weaponCfg = weaponId and Config.get("Weapons")[weaponId]
			button.Text = i .. "\n" .. (weaponCfg and Loc.t(weaponCfg.nameKey) or "—")
			local active = weapon.state.equipped == slotId
			button.BackgroundTransparency = active and 0.05 or 0.18
			local stroke = button:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = active and Theme.Color.Amber or Theme.Color.TextDim
				stroke.Transparency = active and 0 or 0.55
				stroke.Thickness = active and 2 or 1
			end
		end
	end
end

local DIRS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }

-- E36: labels of the menu bar with the key of the device in use ("Map  [M]"); phones show no keys
local function refreshMenuBar()
	if not refs.menuBar then
		return
	end
	local device = input.device()
	for _, e in refs.menuBar do
		local text = Loc.t(e.item.key)
		if e.item.action and device ~= "touch" then
			local k = input.label(e.item.action)
			if k ~= "—" then
				text ..= "  [" .. k .. "]"
			end
		end
		e.button.Text = text
	end
	refs.menuHint.Text = if device == "keyboard"
		then Loc.t("hud.bar.alt", { key = input.label("FreeCursor") })
		else ""
	refs.menuHint.Visible = device == "keyboard"
end

function HUD:Start()
	refreshMenuBar()
	input.DeviceChanged:Connect(refreshMenuBar)
	input.BindingsChanged:Connect(refreshMenuBar)
	Loc.Changed:Connect(refreshMenuBar)
	input.ActionBegan:Connect(function(action: string)
		if action == "FreeCursor" and not ui.isOpen() then
			camera.setUiOpen(not camera.uiOpen(), "cursor")
		end
	end)
	local player = Players.LocalPlayer
	local function refreshCredits()
		refs.credits.Text = "$ " .. tostring(player:GetAttribute("Credits") or 0)
	end
	refreshCredits()
	player:GetAttributeChangedSignal("Credits"):Connect(refreshCredits)
	weapon.Changed:Connect(refreshAmmo)
	refreshAmmo()
	weapon.NoFlare:Connect(function()
		HUD.toast(Loc.t("flare.none"))
	end)
	weapon.HitConfirmed:Connect(function(_, head, kill)
		local m: TextLabel = refs.hit
		m.TextColor3 = kill and Theme.Color.Red or (head and Theme.Color.Amber or Color3.new(1, 1, 1))
		m.TextTransparency = 0
		TweenService:Create(m, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
	end)
	weapon.Damaged:Connect(function(dir: Vector3)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		local angle = math.atan2(dir.X, dir.Z) - math.atan2(look.X, look.Z)
		local a = make("Frame", {
			BackgroundColor3 = Theme.Color.Red,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(60, 10),
			Position = UDim2.new(0.5, math.sin(angle) * 140, 0.5, -math.cos(angle) * 140),
			Rotation = math.deg(angle) + 90,
		}, refs.ring) :: Frame
		TweenService:Create(a, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
		task.delay(1.2, function()
			a:Destroy()
		end)
	end)
	-- Phase E14: money pop-ups (see MoneyDeltas above)
	local SYMBOL = { credits = "$", tokens = "◆", scrap = "⚙" }
	local live: { [string]: { label: TextLabel, amount: number, count: number, t: number } } = {}
	local order = 0
	Net.on("MoneyDelta", function(amount: number, category: string, currency: string)
		if type(amount) ~= "number" or amount == 0 then
			return
		end
		local key = tostring(category) .. "|" .. tostring(currency) .. "|" .. (amount > 0 and "+" or "-")
		local now = os.clock()
		local e = live[key]
		if not e or now - e.t > 2.5 or not e.label.Parent then
			order += 1
			local l = make("TextLabel", {
				Size = UDim2.fromOffset(240, 20),
				BackgroundTransparency = 1,
				Font = Theme.font(true),
				TextSize = Theme.size(14),
				TextStrokeTransparency = 0.4,
				TextXAlignment = Enum.TextXAlignment.Right, -- rtl-ok: right-aligned under the wallet
				LayoutOrder = -order,
			}, refs.moneyDeltas) :: TextLabel
			e = { label = l, amount = 0, count = 0, t = now }
			live[key] = e
		end
		e.amount += amount
		e.count += 1
		e.t = now
		local reasonKey = "money.reason." .. tostring(category)
		local reason = Loc.has(reasonKey) and Loc.t(reasonKey) or Loc.t("money.reason.other")
		local sign = e.amount > 0 and "+" or "−"
		e.label.Text = string.format(
			"%s%s%d  ·  %s%s",
			sign,
			SYMBOL[currency] or "",
			math.abs(e.amount),
			reason,
			e.count > 1 and (" ×" .. e.count) or ""
		)
		e.label.TextColor3 = e.amount > 0 and Theme.Color.Amber or Theme.Color.Red
		e.label.TextTransparency = 0
		local mine = e
		task.delay(3, function()
			if mine.t == e.t and mine.label.Parent and os.clock() - mine.t >= 2.9 then
				TweenService
					:Create(
						mine.label,
						TweenInfo.new(0.6),
						{ TextTransparency = 1, TextStrokeTransparency = 1 }
					)
					:Play()
				task.delay(0.65, function()
					if os.clock() - mine.t >= 3.5 then
						mine.label:Destroy()
					end
				end)
			end
		end)
	end)
	Net.on("Notify", function(key, args)
		if type(args) == "table" then
			local out = {}
			for k, v in args do
				out[k] = (type(v) == "string" and Loc.has(v)) and Loc.t(v) or v -- item names etc. arrive as loc keys
			end
			args = out
		end
		HUD.toast(Loc.t(key, args))
	end)
	-- boss health bar: tracks the model the server tagged with the Boss attribute
	local bossBar = make("Frame", {
		Name = "Boss",
		BackgroundColor3 = Theme.Color.Black,
		BackgroundTransparency = 0.3,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.fromOffset(460, 34),
		Visible = false,
	}, gui)
	local bossName = label(bossBar, "Name", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 18), 15, true)
	bossName.TextXAlignment = Enum.TextXAlignment.Center
	local bossNameColor = bossName.TextColor3
	local bossFill = bar(bossBar, "Fill", 20, Theme.Color.Red)
	local bossModel: Model? = nil
	Net.on("BossState", function(kind: string, id: any, phase: any)
		if kind == "spawn" then
			task.wait(0.5)
			local folder = Workspace:FindFirstChild("Zombies")
			for _, m in folder and folder:GetChildren() or {} do
				if m:GetAttribute("Boss") == id then
					bossModel = m :: Model
				end
			end
			bossName.Text = Loc.t("zombie." .. tostring(id))
			-- E30a: the boss's own colour (Config/BossLook) and the fill of its health bar
			local own = Config.get("BossLook").looks[id]
			local tint = if own then Color3.fromRGB(own.aura[1], own.aura[2], own.aura[3]) else nil
			bossName.TextColor3 = if tint then tint:Lerp(Color3.new(1, 1, 1), 0.35) else bossNameColor
			bossFill.BackgroundColor3 = if tint then tint:Lerp(Theme.Color.Red, 0.4) else Theme.Color.Red
			bossBar.Visible = bossModel ~= nil
		elseif kind == "phase" then
			bossName.Text = Loc.t("zombie." .. tostring(id)) .. "  ·  " .. string.rep("◆", phase)
		elseif kind == "defeated" then
			bossBar.Visible, bossModel = false, nil
		end
	end)
	-- Phase E12 perf: write a GUI property only when its value changes (every write re-lays the HUD)
	local function setFill(f: Frame, frac: number)
		local v = math.floor(math.clamp(frac, 0, 1) * 500 + 0.5) / 500
		if f.Size.X.Scale ~= v then
			f.Size = UDim2.fromScale(v, 1)
		end
	end
	RunService.RenderStepped:Connect(Profile.wrap("C/HUD", function()
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			setFill(refs.health, hum.Health / hum.MaxHealth)
		end
		setFill(refs.armor, (player:GetAttribute("Armor") or 0) / 100)
		setFill(refs.stamina, (player:GetAttribute("Stamina") or 0) / 100)
		local cam = Workspace.CurrentCamera
		if cam then
			local look = cam.CFrame.LookVector
			-- Phase E14: north is +Z (the world design: northern highway, AEGIS up north), east is -X; the
			-- minimap and full map use the same convention (MapData.toPixels)
			local deg = (math.deg(math.atan2(-look.X, look.Z)) + 360) % 360
			local text = if player:GetAttribute("CompassJammed")
				then string.format("?? %03d°", math.random(0, 359))
				else string.format("%s  %03d°", DIRS[math.floor((deg + 22.5) / 45) % 8 + 1], deg)
			if refs.compass.Text ~= text then
				refs.compass.Text = text
			end
		end
		if bossModel then
			setFill(bossFill, bossModel:GetAttribute("Health") or 0)
		end
		local crossVisible = player:GetAttribute("Setting_crosshair") ~= false
			and not (
				player:GetAttribute("Aiming") == true
				and weapon.cfg().adsFov < 0.6
				and not player:GetAttribute("ThirdView")
			)
		if refs.cross.Visible ~= crossVisible then
			refs.cross.Visible = crossVisible
		end
	end))
	refreshAmmo()
end

return HUD
