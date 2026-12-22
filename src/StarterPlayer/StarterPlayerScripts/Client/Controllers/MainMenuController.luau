--!strict
-- Phase E12: main menu. Shown on join (Config/Interface.mainMenu.showOnJoin) and from the pause menu: the camera
-- orbits Fort Sentinel, the in-game HUDs are hidden, and the column offers Deploy, Operator, Missions, Settings,
-- Codex and a language switch. Screens opened from here draw above it (UIController DisplayOrder 20 > 15).
-- Purely presentation: the server keeps running and the player stands in the Fort safe zone meanwhile.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)
local Signal = require(Shared.Util.Signal)

local M = {}
M.Deps = { "CameraController", "UIController", "SettingsController" }
M.LazyDeps = { "HUDController" } -- the first-deploy hint only (E35)
M.Closed = Signal.new()

local DISPLAY_ORDER = 15
local camera, ui, settingsCtl: any
local gui: ScreenGui? = nil
local orbit: RBXScriptConnection? = nil
local hidden: { ScreenGui } = {}
local robloxGuis: { [string]: boolean } = {} -- Roblox-owned GUIs (chat, touch sticks) are never hidden
local open = false

local hud: any
local hinted = false
function M:Init(all)
	camera, ui, settingsCtl = all.CameraController, all.UIController, all.SettingsController
	hud = all.HUDController -- E35: one "How to play" hint after the first deploy (no Deps: HUD is not needed to boot)
end

function M.isOpen(): boolean
	return open
end

local function hideOne(g: Instance)
	if
		g:IsA("ScreenGui")
		and g ~= gui
		and g.Enabled
		and g.DisplayOrder < DISPLAY_ORDER
		and not robloxGuis[g.Name]
	then
		g.Enabled = false
		table.insert(hidden, g)
	end
end

local function hideHud()
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then
		return
	end
	for _, g in pg:GetChildren() do
		hideOne(g)
	end
end

local function restoreHud()
	for _, g in hidden do
		if g.Parent then
			g.Enabled = true
		end
	end
	table.clear(hidden)
end

local function startOrbit()
	local cfg = Config.get("Interface").mainMenu
	local z = Config.get("Zones")[cfg.zone]
	local centre = Vector3.new(z.center[1], 0, z.center[2])
	local t = 0
	camera.setOverride(true)
	orbit = RunService.RenderStepped:Connect(Profile.wrap("C/MainMenu", function(dt)
		t += dt * cfg.orbitSpeed
		local cam = Workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Scriptable
			local pos = centre
				+ Vector3.new(math.cos(t) * cfg.orbitRadius, cfg.orbitHeight, math.sin(t) * cfg.orbitRadius)
			cam.CFrame = CFrame.lookAt(pos, centre + Vector3.new(0, cfg.lookHeight, 0))
		end
	end))
end

local function build()
	if gui then
		gui:Destroy()
	end
	local cfg = Config.get("Interface").mainMenu
	local g = Instance.new("ScreenGui")
	local cam = Workspace.CurrentCamera
	local short = cam ~= nil and cam.ViewportSize.Y < cfg.shortHeight
	g.Name, g.ResetOnSpawn, g.IgnoreGuiInset, g.DisplayOrder = "MainMenu", false, not short, DISPLAY_ORDER
	g:SetAttribute("NoAutoScale", true) -- the column below is scaled as a virtual root instead
	gui = g
	-- shaded band on the reading-start side, the orbit stays visible on the other side
	local band = C.frame(g, {
		Size = UDim2.fromScale(0.42, 1),
		Position = UDim2.fromScale(Loc.isRtl() and 0.58 or 0, 0),
		BackgroundTransparency = 0.25,
		BackgroundColor3 = Theme.Color.Bg,
	})
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, Loc.isRtl() and 0.6 or 0),
		NumberSequenceKeypoint.new(1, Loc.isRtl() and 0 or 0.6),
	})
	grad.Parent = band
	local col = C.frame(band, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	Theme.virtualRoot(col, UDim2.new(0.8, 0, 0.8, 0))
	local list = Instance.new("UIListLayout")
	list.Padding, list.SortOrder = UDim.new(0, 8), Enum.SortOrder.LayoutOrder
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Parent = col
	C.heading(col, Loc.t("menu.title"), {
		LayoutOrder = 1,
		TextSize = Theme.size(40),
		Size = UDim2.new(1, 0, 0, Theme.size(52)),
		TextScaled = true,
		TextWrapped = false, -- E36: the longer name "18 WORLDS: ZOMBIE SIEGE" shrinks on one line instead of wrapping
	})
	local tagline = C.label(col, Loc.t("menu.tagline"), {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, Theme.size(28)),
		TextColor3 = Theme.Color.TextDim,
	})
	local spacer = C.frame(col, { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 12) })
	local pair: Frame? = nil
	for i, b in cfg.buttons do
		local isDeploy = b == "deploy"
		-- E45: short screens: two buttons per row after Deploy
		local parent: Instance = col
		local size = UDim2.new(1, 0, 0, Theme.size(isDeploy and 50 or 38))
		if short and not isDeploy then
			if not pair then
				local row = C.frame(col, { LayoutOrder = 3 + i, Size = UDim2.new(1, 0, 0, Theme.size(34)) })
				local l = Instance.new("UIListLayout")
				l.FillDirection, l.Padding = Enum.FillDirection.Horizontal, UDim.new(0.02, 0)
				l.SortOrder = Enum.SortOrder.LayoutOrder
				l.Parent = row
				pair = row
				parent = row
			else
				parent = pair :: Frame
				pair = nil
			end
			size = UDim2.new(0.49, 0, 1, 0)
		end
		local btn = C.button(parent, Loc.t(isDeploy and "menu.deploy" or "pause.open." .. b), function()
			if isDeploy then
				M.hide()
				if not hinted and hud then
					hinted = true
					task.delay(8, hud.toast, Loc.t("guide.hint"))
				end
			else
				ui.open(b)
			end
		end, { LayoutOrder = 3 + i, Size = size })
		if isDeploy then
			btn.Name = "Deploy"
			btn.BackgroundColor3 = Theme.Color.Amber:Lerp(Theme.Color.PanelLight, 0.35)
			btn.Font = Theme.font(true)
		end
	end
	-- language switch: each language is named in its own script
	local langRow = C.row(col, Theme.size(44), { LayoutOrder = 20, BackgroundTransparency = 1 })
	C.label(langRow, Loc.t("set.language"), { Size = UDim2.new(0.3, 0, 1, 0), LayoutOrder = C.order(1) })
	for i, code in cfg.languages do
		local b = C.button(langRow, Loc.t("lang." .. code), function()
			settingsCtl.set("lang", code)
		end, { Size = UDim2.new(0.21, 0, 0, Theme.size(34)), LayoutOrder = C.order(i + 1) })
		if code == Loc.getLanguage() then
			b.TextColor3 = Theme.Color.Amber
		end
	end
	local hint = C.label(col, Loc.t("menu.hint"), {
		LayoutOrder = 21,
		Size = UDim2.new(1, 0, 0, Theme.size(40)),
		TextColor3 = Theme.Color.TextDim,
		TextSize = Theme.size(14),
	})
	-- E45: on short (phone) screens the column was taller than the screen and the title was cut off: drop the
	-- spacer, the hint and the tagline (in that order) until it fits
	local function fit()
		local over = list.AbsoluteContentSize.Y > col.AbsoluteSize.Y
		for _, f in { spacer, hint, tagline } do
			if over and f.Visible then
				f.Visible = false
				over = list.AbsoluteContentSize.Y > col.AbsoluteSize.Y
			end
		end
	end
	list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
	col:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	task.defer(fit)
	task.defer(function()
		local deploy = col:FindFirstChild("Deploy")
		if deploy and not ui.isOpen() then
			GuiService.SelectedObject = deploy :: GuiObject
		end
	end)
end

function M.show()
	if open then
		return
	end
	open = true
	ui.close()
	build()
	hideHud()
	startOrbit()
	camera.setUiOpen(true, "menu")
end

function M.hide()
	if not open then
		return
	end
	open = false
	ui.close()
	if orbit then
		orbit:Disconnect()
		orbit = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
	restoreHud()
	camera.setOverride(false)
	camera.setUiOpen(false, "menu")
	GuiService.SelectedObject = nil
	M.Closed:Fire()
end

function M:Start()
	for _, name in Config.get("Interface").uiScale.skip do
		if name ~= "TouchControls" then
			robloxGuis[name] = true
		end
	end
	-- a screen closed over the menu hands the mouse back to the menu, not to first-person look
	ui.Closed:Connect(function()
		if open then
			camera.setUiOpen(true, "menu")
			if gui then
				gui.Enabled = true
			end
		end
	end)
	-- screens have translucent panels: hide the menu column under them so it doesn't bleed through
	ui.Opened:Connect(function()
		if open and gui then
			gui.Enabled = false
		end
	end)
	Loc.Changed:Connect(function()
		if open then
			build()
		end
	end)
	-- HUDs created after the menu opened stay hidden until Deploy
	Players.LocalPlayer:WaitForChild("PlayerGui").ChildAdded:Connect(function(g)
		if open then
			task.defer(hideOne, g)
		end
	end)
	if Config.get("Interface").mainMenu.showOnJoin then
		task.defer(M.show)
	end
end

return M
