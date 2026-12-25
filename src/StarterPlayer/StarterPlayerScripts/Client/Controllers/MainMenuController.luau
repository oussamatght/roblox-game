--!strict
-- Phase E12: main menu. Shown on join (Config/Interface.mainMenu.showOnJoin) and from the pause menu: the camera
-- orbits Fort Sentinel, the in-game HUDs are hidden, and the column offers Deploy, Operator, Missions, Settings,
-- Codex and a language switch. Screens opened from here draw above it (UIController DisplayOrder 20 > 15).
-- Purely presentation: the server keeps running and the player stands in the Fort safe zone meanwhile.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)
local Signal = require(Shared.Util.Signal)
local Net = require(Shared.Net.Client)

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
		and g.Name ~= "MenuVeil"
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

-- H4: the picture behind the menu: the street in front of the Greywood police station at night (WorldChunks/Station),
-- rain, a dying street lamp, one lit window. Until the level stands the old orbit over the Fort is shown.
local rain: { Instance } = {}
local drops: BasePart? = nil
local function clearScene()
	for _, i in rain do
		i:Destroy()
	end
	table.clear(rain)
	drops = nil
	Lighting.ExposureCompensation = 0
	Players.LocalPlayer:SetAttribute("MenuScene", nil)
	Players.LocalPlayer:SetAttribute("FilmMusic", nil)
end

-- black over the picture while the engine lights the new place, then slowly away; the words stay above it
local function veil(wait: number)
	local g = Instance.new("ScreenGui")
	g.Name, g.IgnoreGuiInset, g.DisplayOrder, g.ResetOnSpawn = "MenuVeil", true, DISPLAY_ORDER - 1, false
	local f = C.frame(g, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Color.Black,
	})
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	table.insert(rain, g)
	task.delay(wait, function()
		TweenService:Create(f, TweenInfo.new(2.5), { BackgroundTransparency = 1 }):Play()
	end)
end

local function makeRain(cam: Camera)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.new(70, 1, 50)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Rate, e.Lifetime, e.Speed = 900, NumberRange.new(0.7), NumberRange.new(70)
	e.EmissionDirection, e.SpreadAngle = Enum.NormalId.Bottom, Vector2.new(2, 2)
	e.Size, e.Squash = NumberSequence.new(0.5), NumberSequence.new(-2.6)
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Color, e.Transparency = ColorSequence.new(Color3.fromRGB(170, 190, 214)), NumberSequence.new(0.45)
	e.LightInfluence, e.LightEmission = 0.2, 0.3
	e.Parent = p
	p.CFrame = cam.CFrame * CFrame.new(0, 24, -26)
	p.Parent = Workspace
	table.insert(rain, p)
	drops = p
	return p
end

local function scene(t: number, cam: Camera, origin: Vector3)
	local s = Config.get("Interface").mainMenu.scene
	local k = 0.5 - 0.5 * math.cos(math.min(1, (t % s.seconds) / s.seconds) * math.pi * 2)
	local function at(a: { number }): Vector3
		return origin + Vector3.new(a[1], a[2], a[3])
	end
	local from = at(s.from):Lerp(at(s.to), k)
	local sway = Vector3.new(math.noise(t * 0.35, 2), math.noise(t * 0.3, 8), 0) * 0.35
	cam.CFrame = CFrame.lookAt(from + sway, at(s.look):Lerp(at(s.look2), k))
	cam.FieldOfView = s.fov
	-- far lightning: two short flashes, now and then
	local f = t % s.lightning
	Lighting.ExposureCompensation = if f < 0.1
		then 1.5
		elseif f > 0.22 and f < 0.75 then 1.1 * (1 - (f - 0.22) / 0.53)
		else 0
	local p = drops or makeRain(cam)
	p.CFrame = CFrame.new(cam.CFrame.Position + cam.CFrame.LookVector * 26 + Vector3.new(0, 24, 0))
end

local function startOrbit()
	local cfg = Config.get("Interface").mainMenu
	local z = Config.get("Zones")[cfg.zone]
	local centre = Vector3.new(z.center[1], 0, z.center[2])
	local t = 0
	local asked, ready = false, false
	local again = 0
	camera.setOverride(true)
	orbit = RunService.RenderStepped:Connect(Profile.wrap("C/MainMenu", function(dt)
		t += dt * cfg.orbitSpeed
		again -= dt
		if again <= 0 then -- parts of the HUD that switch themselves on again
			again = 0.5
			hideHud()
		end
		local cam = Workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Scriptable
			local origin = Workspace:GetAttribute("MenuScene")
			if typeof(origin) == "Vector3" and Config.get("Interface").mainMenu.scene.enabled then
				if ready then
					scene(t / cfg.orbitSpeed, cam, origin)
					return
				elseif not asked then
					asked = true
					task.spawn(function()
						pcall(function()
							Players.LocalPlayer:RequestStreamAroundAsync(origin + Vector3.new(0, 8, 55), 8)
						end)
						task.wait(1)
						if open then
							veil(3.5)
							Players.LocalPlayer:SetAttribute("MenuScene", true)
							Players.LocalPlayer:SetAttribute("FilmMusic", "DreadE")
							ready = true
						end
					end)
				end
			end
			local pos = centre
				+ Vector3.new(math.cos(t) * cfg.orbitRadius, cfg.orbitHeight, math.sin(t) * cfg.orbitRadius)
			cam.CFrame = CFrame.lookAt(pos, centre + Vector3.new(0, cfg.lookHeight, 0))
		end
	end))
end

-- H4: a line of the menu: only words, and an amber bar beside the one that is chosen (mouse, touch or controller)
local function quiet(b: TextButton, big: boolean)
	b.BackgroundTransparency = 1
	b.TextXAlignment = Loc.alignStart()
	b.Font = Theme.font(true)
	if big then
		b.TextSize, b.TextColor3 = Theme.size(24), Theme.Color.Amber
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 16), UDim.new(0, 16)
	pad.Parent = b
	b.SelectionImageObject = C.frame(b, { Visible = false }) -- the bar shows what is chosen, not Roblox's white box
	local rtl = Loc.isRtl()
	local bar = C.frame(b, {
		Name = "Bar",
		AnchorPoint = Vector2.new(if rtl then 1 else 0, 0.5),
		Position = UDim2.new(if rtl then 1 else 0, if rtl then 16 else -16, 0.5, 0),
		Size = UDim2.new(0, 3, if big then 0.7 else 0, 0),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Color.Amber,
	})
	local plain = b.TextColor3
	local function lit(on: boolean)
		TweenService:Create(bar, Theme.Tween, { Size = UDim2.new(0, 3, if on or big then 0.7 else 0, 0) })
			:Play()
		TweenService:Create(b, Theme.Tween, { TextColor3 = if on then Theme.Color.Amber else plain }):Play()
	end
	for signal, on in
		{
			[b.MouseEnter] = true,
			[b.SelectionGained] = true,
			[b.MouseLeave] = false,
			[b.SelectionLost] = false,
		} :: { [any]: boolean }
	do
		signal:Connect(function()
			lit(on)
		end)
	end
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
		Size = UDim2.fromScale(0.52, 1),
		Position = UDim2.fromScale(Loc.isRtl() and 0.48 or 0, 0),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Color.Black,
	})
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, Loc.isRtl() and 1 or 0.08),
		NumberSequenceKeypoint.new(0.5, 0.3),
		NumberSequenceKeypoint.new(1, Loc.isRtl() and 0.08 or 1),
	})
	grad.Parent = band
	local col = C.frame(
		band,
		{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(Loc.isRtl() and 0.55 or 0.45, 0.5) }
	)
	Theme.virtualRoot(col, UDim2.new(0.74, 0, 0.88, 0))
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
	local tagline = C.label(col, Loc.t("menu.tagline.story"), {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, Theme.size(28)),
		TextColor3 = Theme.Color.TextDim,
	})
	local spacer = C.frame(col, { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 12) })
	local pair: Frame? = nil
	local used = Players.LocalPlayer:GetAttribute("SaveUsed") ~= false
	for i, b in cfg.buttons do
		if b == "deploy" and not used then
			continue -- H4: nothing to continue yet
		end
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
		local btn = C.button(parent, Loc.t(isDeploy and "menu.continue" or "pause.open." .. b), function()
			if isDeploy then
				M.play(false)
			else
				ui.open(b)
			end
		end, { LayoutOrder = if parent == col then 3 + i else C.order(3 + i), Size = size })
		btn.Name = if isDeploy then "Deploy" else b
		quiet(btn, isDeploy)
	end
	-- H4: straight into the eighteen worlds, without the story
	local roam = C.button(col, Loc.t("menu.roam"), function()
		task.spawn(M.roam)
	end, { Name = "Roam", LayoutOrder = 19, Size = UDim2.new(1, 0, 0, Theme.size(32)) })
	roam.TextSize, roam.TextColor3 = Theme.size(15), Theme.Color.TextDim
	quiet(roam, false)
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
	clearScene()
	restoreHud()
	camera.setOverride(false)
	camera.setUiOpen(false, "menu")
	GuiService.SelectedObject = nil
	M.Closed:Fire()
end

-- H4: into the story of the save being played, or into the worlds when its chapters are finished. waitBody = the
-- server is just making a new body (another save was loaded)
function M.play(waitBody: boolean?)
	local id: string? = nil
	local res = Net.invoke("ChapterList")
	for _, c in res and res.chapters or {} do
		if c.progress < 1 and not id then
			id = c.id
		end
	end
	if waitBody then
		task.wait(1.5)
	end
	M.hide()
	if not id or Players.LocalPlayer:GetAttribute("Chapter") then
		return -- everything is finished, or the story is running already
	end
	for _ = 1, 10 do
		local r = Net.invoke("ChapterStart", id)
		if r and (r.ok or (r.why ~= "dead" and r.why ~= "busy")) then
			break
		end
		task.wait(1.5)
	end
end

function M.roam()
	if Players.LocalPlayer:GetAttribute("SaveUsed") == false then
		local cfg = Config.get("SaveSlots")
		Net.invoke("SaveCreate", Players.LocalPlayer:GetAttribute("SaveSlot") or 1, cfg.default, false)
	end
	M.hide()
	if not hinted and hud then
		hinted = true
		task.delay(8, hud.toast, Loc.t("guide.hint"))
	end
end

function M:Start()
	for _, name in { "SaveUsed", "SaveSlot" } do
		Players.LocalPlayer:GetAttributeChangedSignal(name):Connect(function()
			if open and not ui.isOpen() then
				build()
			end
		end)
	end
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
