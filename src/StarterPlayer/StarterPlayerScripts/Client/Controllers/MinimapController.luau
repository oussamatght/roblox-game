--!strict
-- Phase E14: round minimap in the HUD's top-left corner (it replaces the plain "Map" card while enabled).
-- North-up, centred on you: roads and static places (Logic/MapData) sit on one layer that moves with you each frame;
-- teammates, vehicles, helipads and the mission / event targets refresh a few times a second. The mission, event,
-- teammates and the Testing Yard stay pinned to the rim when out of range. Click / tap opens the full map (M).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local MapData = require(Shared.Logic.MapData)
local Profile = require(Shared.Util.Profile)

local MM = {}
MM.Deps = { "HUDController", "UIController", "SettingsController", "MissionController" }
local ui, settings, missions: any

local cfg = Config.get("Interface").map
local SIZE, RANGE = cfg.minimapSize, cfg.minimapRange
local R = SIZE / 2
local SCALE = R / RANGE -- px per stud

local gui: ScreenGui? = nil
local layer: Frame? = nil -- static content in world pixels (origin = world 0,0)
local dyn: Frame? = nil -- dynamic markers, centred coordinates
local arrow: TextLabel? = nil
local clipFrame: CanvasGroup? = nil
local SAFE_BG = Color3.fromRGB(28, 48, 26)
local pool: { TextLabel } = {}
local used = 0

function MM:Init(all)
	ui, settings, missions = all.UIController, all.SettingsController, all.MissionController
end

local function glyph(parent: Instance, kind: string, size: number): TextLabel
	local g, color = MapData.style(kind)
	local t = Instance.new("TextLabel")
	t.Name = kind
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Size = UDim2.fromOffset(size, size)
	t.Font = Enum.Font.GothamBold
	t.TextSize = size
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.3
	t.Text = g
	t.Parent = parent
	return t
end

local staticMarks: { { t: TextLabel, x: number, z: number } } = {}
local roadFrames: { { f: Frame, seg: any } } = {}

local function buildStatic(l: Frame, roadsParent: Frame)
	-- roads: one frame per segment, clipped to the circle every frame (see clipRoads)
	local roads = Config.get("Roads")
	local rc = cfg.roadColor
	local roadColor = Color3.fromRGB(rc[1], rc[2], rc[3])
	table.clear(roadFrames)
	for _, seg in roads.segments do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = roadColor
		f.BackgroundTransparency = 0.1
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Visible = false
		f.Parent = roadsParent
		table.insert(roadFrames, { f = f, seg = seg })
	end
	-- places sit on the moving layer; markers beyond the rim are hidden at the dynamic refresh rate
	table.clear(staticMarks)
	for _, m in MapData.static() do
		local t = glyph(l, m.kind, m.kind == "poi" and 10 or 13)
		local px = MapData.toPixels(m.x, m.z, 0, 0, SCALE)
		t.Position = UDim2.fromOffset(px.X, px.Y)
		table.insert(staticMarks, { t = t, x = m.x, z = m.z })
	end
end

-- Axis-aligned road centre lines clipped to the minimap circle (round clipping without relying on CanvasGroup).
local function clipRoads(px: number, pz: number)
	local rw = (R - 3) / SCALE -- visible radius in studs
	local half = Config.get("Roads").width / 2
	for _, r in roadFrames do
		local a, b = r.seg.a, r.seg.b
		local shown = false
		if a[2] == b[2] then -- runs along X
			local dz = a[2] - pz
			if math.abs(dz) < rw then
				local h = math.sqrt(rw * rw - dz * dz)
				local x0 = math.max(math.min(a[1], b[1]), px - h)
				local x1 = math.min(math.max(a[1], b[1]), px + h)
				if x1 > x0 then
					local c = MapData.toPixels((x0 + x1) / 2, a[2], px, pz, SCALE)
					r.f.Position = UDim2.new(0.5, c.X, 0.5, c.Y)
					r.f.Size = UDim2.fromOffset((x1 - x0) * SCALE, math.max(2, half * 2 * SCALE))
					shown = true
				end
			end
		else -- runs along Z
			local dx = a[1] - px
			if math.abs(dx) < rw then
				local h = math.sqrt(rw * rw - dx * dx)
				local z0 = math.max(math.min(a[2], b[2]), pz - h)
				local z1 = math.min(math.max(a[2], b[2]), pz + h)
				if z1 > z0 then
					local c = MapData.toPixels(a[1], (z0 + z1) / 2, px, pz, SCALE)
					r.f.Position = UDim2.new(0.5, c.X, 0.5, c.Y)
					r.f.Size = UDim2.fromOffset(math.max(2, half * 2 * SCALE), (z1 - z0) * SCALE)
					shown = true
				end
			end
		end
		if r.f.Visible ~= shown then
			r.f.Visible = shown
		end
	end
end

-- dynamic marker pool (reused every refresh)
local function take(kind: string): TextLabel
	used += 1
	local t = pool[used]
	local g, color = MapData.style(kind)
	if not t then
		t = glyph(dyn :: Frame, kind, 13)
		pool[used] = t
	end
	t.Text, t.TextColor3, t.Visible = g, color, true
	return t
end

local function place(kind: string, pos: Vector3, me: Vector3)
	local v = MapData.toPixels(pos.X, pos.Z, me.X, me.Z, SCALE)
	local rim = table.find(cfg.rimKinds, kind) ~= nil
	local p, clamped = MapData.clampToRim(v, R - 8)
	if clamped and not rim then
		return
	end
	local t = take(kind)
	t.Position = UDim2.new(0.5, p.X, 0.5, p.Y)
	t.TextTransparency = clamped and 0.25 or 0
end

local function refresh()
	if not dyn then
		return
	end
	local me = Players.LocalPlayer
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	used = 0
	if root then
		local pos = root.Position
		for _, sm in staticMarks do
			local inside = MapData.toPixels(sm.x, sm.z, pos.X, pos.Z, SCALE).Magnitude <= R - 8
			if sm.t.Visible ~= inside then
				sm.t.Visible = inside
			end
		end
		-- safe-zone tint on the background
		if clipFrame then
			clipFrame.BackgroundColor3 = if me:GetAttribute("InSafeZone") then SAFE_BG else Theme.Color.Black
		end
		for _, p in Players:GetPlayers() do
			local r = p ~= me and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r then
				place("team", r.Position, pos)
			end
		end
		local vf = Workspace:FindFirstChild("Vehicles")
		for _, v in vf and vf:GetChildren() or {} do
			local pp = v:IsA("Model") and v.PrimaryPart
			if pp and (pp.Position - pos).Magnitude < cfg.vehicleRange then
				place("vehicle", pp.Position, pos)
			end
		end
		for _, h in CollectionService:GetTagged("Helipad") do
			local hp = if h:IsA("Model") then h.PrimaryPart elseif h:IsA("BasePart") then h else nil
			if hp then
				place("helipad", hp.Position, pos)
			end
		end
		local m, e = missions.targets()
		if m then
			place("mission", m, pos)
		end
		if e then
			place("event", e, pos)
		end
		-- the Testing Yard stays on the rim so new players can always find the free car and tank
		for _, s in MapData.static() do
			if s.kind == "yard" then
				local v = MapData.toPixels(s.x, s.z, pos.X, pos.Z, SCALE)
				if v.Magnitude > R - 8 then
					place("yard", Vector3.new(s.x, 0, s.z), pos)
				end
			end
		end
	end
	for i = used + 1, #pool do
		pool[i].Visible = false
	end
end

local function build()
	if gui then
		gui:Destroy()
	end
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local g = Instance.new("ScreenGui")
	g.Name, g.ResetOnSpawn, g.DisplayOrder, g.IgnoreGuiInset = "Minimap", false, 3, false
	g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- stays below the Roblox menu / chat buttons
	-- the whole round map is one button (open the full map)
	local f = Instance.new("TextButton")
	f.Name = "Minimap"
	f.Text = ""
	f.AutoButtonColor = false
	f.Position = UDim2.fromOffset(16, 16)
	f.Size = UDim2.fromOffset(SIZE, SIZE)
	f.BackgroundTransparency = 1
	f.Parent = g
	Theme.applyScale(f)
	local clip = Instance.new("CanvasGroup")
	clip.Name = "Clip"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundColor3 = Theme.Color.Black
	clip.BackgroundTransparency = 0.25
	-- CanvasGroup clips to the round corner; ClipsDescendants is the square fallback when the engine has to render
	-- the group uncomposited (low GPU memory)
	clip.ClipsDescendants = true
	clip.Parent = f
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = clip
	local roadsParent = Instance.new("Frame")
	roadsParent.Name = "Roads"
	roadsParent.BackgroundTransparency = 1
	roadsParent.Size = UDim2.fromScale(1, 1)
	roadsParent.Parent = clip
	local l = Instance.new("Frame")
	l.Name = "Layer"
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromOffset(0, 0)
	l.Parent = clip
	buildStatic(l, roadsParent)
	local d = Instance.new("Frame")
	d.Name = "Dynamic"
	d.BackgroundTransparency = 1
	d.Size = UDim2.fromScale(1, 1)
	d.Parent = clip
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Transparency = Theme.Color.Amber, 2, 0.3
	stroke.Parent = f
	local ring = Instance.new("UICorner")
	ring.CornerRadius = UDim.new(1, 0)
	ring.Parent = f
	-- north tick
	local n = Instance.new("TextLabel")
	n.BackgroundTransparency = 1
	n.AnchorPoint = Vector2.new(0.5, 0)
	n.Position = UDim2.new(0.5, 0, 0, 2)
	n.Size = UDim2.fromOffset(16, 14)
	n.Font = Enum.Font.GothamBold
	n.TextSize = 12
	n.TextColor3 = Theme.Color.Amber
	n.Text = "N"
	n.Parent = f
	-- you: arrow in the centre, rotated to the camera heading
	local a = glyph(f, "you", 18)
	a.Position = UDim2.fromScale(0.5, 0.5)
	a.ZIndex = 3
	f.Activated:Connect(function()
		ui.open("Map")
	end)
	g.Parent = pg
	gui, layer, dyn, arrow, clipFrame = g, l, d, a, clip
	table.clear(pool)
	used = 0
end

-- the plain HUD map card is hidden while the minimap is on (and shown again when it is switched off)
local function applyVisible()
	local on = settings.get("minimap") ~= false
	if gui then
		gui.Enabled = on
	end
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local card = pg and pg:FindFirstChild("MapCard", true)
	if card and card:IsA("GuiObject") then
		card.Visible = not on
	end
end

function MM.isShown(): boolean
	return gui ~= nil and gui.Enabled
end

function MM:Start()
	build()
	applyVisible()
	settings.Changed:Connect(function(key)
		if key == "minimap" then
			applyVisible()
		end
	end)
	Loc.Changed:Connect(function()
		applyVisible()
	end)
	local acc = 0
	RunService.RenderStepped:Connect(Profile.wrap("C/Minimap", function(dt)
		if not gui or not gui.Enabled or not layer or not arrow then
			return
		end
		local root = Players.LocalPlayer.Character
			and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cam = Workspace.CurrentCamera
		if root then
			local p = root.Position
			local off = MapData.toPixels(0, 0, p.X, p.Z, SCALE)
			layer.Position = UDim2.new(0.5, off.X, 0.5, off.Y)
			clipRoads(p.X, p.Z)
		end
		if cam then
			local look = cam.CFrame.LookVector
			arrow.Rotation = MapData.heading(look)
		end
		acc += dt
		if acc >= 1 / cfg.dynamicHz then
			acc = 0
			refresh()
		end
	end))
end

return MM
