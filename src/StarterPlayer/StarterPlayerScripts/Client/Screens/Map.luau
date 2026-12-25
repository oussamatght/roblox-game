--!strict
-- World map (E14, rebuilt in E15b on owner feedback "see the whole map, bigger, many details").
-- Opens almost full screen (UIController) showing the WHOLE world: every zone coloured and labelled
-- "World N · name" with its threat and boss, roads, a grid, building footprints (names when zoomed in), every place,
-- boss lair, outpost, safe house, cache and parking lot, live teammates / vehicles / helipads, the mission and event
-- targets with a dashed route line from you, a north arrow and a scale bar. Click a zone for its details in the side
-- panel. Zoom: wheel, pinch, + / −; drag to pan; "Whole map" / "Me" buttons. Places you have not discovered yet are
-- drawn dimmed. North (+Z) is up and the view is a true top-down one (east = -X), like the minimap and compass.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local MapData = require(Shared.Logic.MapData)

local ALWAYS = {
	yard = true,
	garage = true,
	helipad = true,
	shop = true,
	medic = true,
	command = true,
	safe = true,
	boss = true,
	outpost = true,
	parking = true,
	cave = true,
	miniboss = true,
	npc = true,
	station = true,
}
local detailCache: any = nil -- E15b MapService.detail, fetched once per session

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

return function(ctx: any)
	local mcfg = Config.get("Interface").map
	local zones = Config.get("Zones")
	local cells = Net.invoke("MapRequest") or {}
	local seen: { [string]: boolean } = {}
	for k in cells do
		seen[k] = true
	end
	local function discovered(x: number, z: number): boolean
		return seen[string.format("%d,%d", math.floor(x / 100), math.floor(z / 100))] == true
	end

	-- layout: map view on the reading-start side, info + legend column on the other
	local rtl = Loc.isRtl()
	local SIDE = 240
	local view = C.frame(ctx.root, {
		Size = UDim2.new(1, -(SIDE + 10), 1, 0),
		Position = UDim2.fromScale(rtl and 1 or 0, 0),
		AnchorPoint = Vector2.new(rtl and 1 or 0, 0),
		BackgroundTransparency = 0,
		BackgroundColor3 = rgb(mcfg.groundColor),
		ClipsDescendants = true,
		Active = true,
	})
	local side = C.frame(ctx.root, {
		Size = UDim2.new(0, SIDE, 1, 0),
		Position = UDim2.fromScale(rtl and 0 or 1, 0),
		AnchorPoint = Vector2.new(rtl and 0 or 1, 0),
		BackgroundTransparency = 1,
	})

	-- world extents (with a margin) -> canvas fractions (mirrored X: east = -X is to the right)
	local minX, maxX, minZ, maxZ = Pois.bounds()
	local margin = 80
	minX, maxX, minZ, maxZ = minX - margin, maxX + margin, minZ - margin, maxZ + margin
	local spanX, spanZ = maxX - minX, maxZ - minZ
	local function frac(x: number, z: number): UDim2
		return UDim2.fromScale((maxX - x) / spanX, (maxZ - z) / spanZ)
	end
	local canvas = C.frame(view, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5) })
	local zoom, base = 1, 1
	local worldCentre = Vector2.new((minX + maxX) / 2, (minZ + maxZ) / 2)
	local centre = worldCentre -- world XZ at the view centre

	local scaleBar: Frame
	local scaleText: TextLabel
	local function updateScaleBar()
		if not scaleBar then
			return
		end
		local s = base * zoom -- px per stud
		local pick = mcfg.scaleBar[1]
		for _, len in mcfg.scaleBar do
			if len * s <= 160 then
				pick = len
			end
		end
		scaleBar.Size = UDim2.fromOffset(math.max(pick * s, 8), 4)
		scaleText.Text = string.format("%d m", pick)
	end

	-- screens sit under a UIScale (virtual root): offsets are in unscaled pixels, AbsoluteSize is in real ones
	local function uiScale(): number
		local k = 1
		local node: Instance? = view
		while node do
			local u = node:FindFirstChildOfClass("UIScale")
			if u then
				k *= u.Scale
			end
			node = node.Parent
		end
		return k
	end

	local function layout()
		local vs = view.AbsoluteSize / uiScale()
		if vs.X < 1 then
			return
		end
		base = math.min(vs.X / spanX, vs.Y / spanZ) -- px per stud at zoom 1 (whole world fits)
		local s = base * zoom
		canvas.Size = UDim2.fromOffset(spanX * s, spanZ * s)
		local px = MapData.toPixels(worldCentre.X, worldCentre.Y, centre.X, centre.Y, s)
		canvas.Position = UDim2.new(0.5, px.X, 0.5, px.Y)
		updateScaleBar()
	end

	-- grid
	local gridColor = Color3.new(1, 1, 1)
	local step = mcfg.gridStep
	for x = math.ceil(minX / step) * step, maxX, step do
		local f = Instance.new("Frame")
		f.BorderSizePixel, f.BackgroundColor3, f.BackgroundTransparency = 0, gridColor, 0.93
		f.Position = UDim2.new((maxX - x) / spanX, 0, 0, 0)
		f.Size = UDim2.new(0, 1, 1, 0)
		f.Parent = canvas
	end
	for z = math.ceil(minZ / step) * step, maxZ, step do
		local f = Instance.new("Frame")
		f.BorderSizePixel, f.BackgroundColor3, f.BackgroundTransparency = 0, gridColor, 0.93
		f.Position = UDim2.new(0, 0, (maxZ - z) / spanZ, 0)
		f.Size = UDim2.new(1, 0, 0, 1)
		f.Parent = canvas
	end

	-- zones: coloured area, border, header "World N · name", threat and boss
	local function worldName(id: string): string
		local z = zones[id]
		local w = if (z.world or 0) == 0 then Loc.t("zone.hub") else Loc.t("zone.world", { n = z.world })
		return w .. " · " .. Loc.t(z.nameKey)
	end
	local function threatText(z: any): string
		if z.safe or z.threat <= 0 then
			return Loc.t("map.safe")
		end
		return Loc.t("map.threat")
			.. " "
			.. string.rep("★", z.threat)
			.. string.rep("☆", math.max(0, 5 - z.threat))
	end
	for id, z in zones do
		local cx, cz, w, d = z.center[1], z.center[2], z.size[1], z.size[2]
		local col = mcfg.zoneColors[id]
		local r = C.frame(canvas, {
			Position = frac(cx + w / 2, cz + d / 2),
			Size = UDim2.fromScale(w / spanX, d / spanZ),
			BackgroundTransparency = 0.45,
			BackgroundColor3 = col and rgb(col) or Theme.Color.Steel,
		})
		local stroke = Instance.new("UIStroke")
		stroke.Color, stroke.Transparency, stroke.Thickness = Theme.Color.Amber, 0.35, 2
		stroke.Parent = r
		local head = C.label(r, worldName(id), {
			Size = UDim2.new(1, -8, 0, 20),
			Position = UDim2.fromOffset(4, 4),
			TextSize = Theme.size(15),
			TextColor3 = Theme.Color.Amber,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextStrokeTransparency = 0.3,
			Font = Theme.font(true),
		})
		head.ZIndex = 4
		-- shrink to fit narrow zones at the whole-map zoom instead of cutting the name
		local function fit(l: TextLabel, maxSize: number)
			l.TextScaled = true
			local k = Instance.new("UITextSizeConstraint")
			k.MaxTextSize, k.MinTextSize = maxSize, 7
			k.Parent = l
		end
		fit(head, Theme.size(15))
		local boss = MapData.bossOf(id)
		local sub = threatText(z)
		if boss then
			sub ..= "  ·  ☠ " .. Loc.t(Config.get("Zombies")[boss].nameKey)
		end
		local subl = C.label(r, sub, {
			Size = UDim2.new(1, -8, 0, 15),
			Position = UDim2.fromOffset(4, 24),
			TextSize = Theme.size(11),
			TextColor3 = Color3.fromRGB(235, 225, 200),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextStrokeTransparency = 0.3,
		})
		subl.ZIndex = 4
		fit(subl, Theme.size(11))
	end

	-- E67: the frontiers, in a lighter shade of their home world
	local fr = Config.get("Frontiers")
	for _, s in fr.sites do
		local col = mcfg.zoneColors[s.zone]
		local r = C.frame(canvas, {
			Position = frac(s.center[1] + fr.size / 2, s.center[2] + fr.size / 2),
			Size = UDim2.fromScale(fr.size / spanX, fr.size / spanZ),
			BackgroundTransparency = 0.68,
			BackgroundColor3 = col and rgb(col) or Theme.Color.Steel,
		})
		local stroke = Instance.new("UIStroke")
		stroke.Color, stroke.Transparency, stroke.Thickness =
			Color3.fromRGB(s.light[1], s.light[2], s.light[3]), 0.45, 1.5
		stroke.Parent = r
		local head =
			C.label(r, Loc.t("zone.world", { n = s.world }) .. " · " .. Loc.t("frontier." .. s.art), {
				Size = UDim2.new(1, -8, 0, 18),
				Position = UDim2.fromOffset(4, 4),
				TextSize = Theme.size(13),
				TextColor3 = Color3.fromRGB(150, 225, 245),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextStrokeTransparency = 0.3,
				TextScaled = true,
			})
		head.ZIndex = 4
		local k = Instance.new("UITextSizeConstraint")
		k.MaxTextSize, k.MinTextSize = Theme.size(13), 7
		k.Parent = head
	end

	-- roads
	local roads = Config.get("Roads")
	local rc = mcfg.roadColor
	local hw = roads.width / 2
	for _, s in roads.segments do
		local x0, x1 = math.min(s.a[1], s.b[1]) - hw, math.max(s.a[1], s.b[1]) + hw
		local z0, z1 = math.min(s.a[2], s.b[2]) - hw, math.max(s.a[2], s.b[2]) + hw
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = rgb(rc)
		f.Position = frac(x1, z1)
		f.Size = UDim2.fromScale((x1 - x0) / spanX, (z1 - z0) / spanZ)
		f.ZIndex = 2
		f.Parent = canvas
	end

	-- building footprints (names once zoomed in)
	local buildingNames: { TextLabel } = {}
	for _, b in MapData.footprints() do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = rgb(mcfg.buildingColor)
		f.BackgroundTransparency = 0.15
		f.Position = frac(b.x + b.w / 2, b.z + b.d / 2)
		f.Size = UDim2.fromScale(b.w / spanX, b.d / spanZ)
		f.ZIndex = 3
		f.Parent = canvas
		local stroke = Instance.new("UIStroke")
		stroke.Color, stroke.Transparency = Color3.fromRGB(200, 190, 160), 0.55
		stroke.Parent = f
		local n = C.label(f, Loc.t(b.locKey), {
			Size = UDim2.fromOffset(160, 14),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			TextSize = Theme.size(10),
			TextColor3 = Color3.fromRGB(235, 228, 205),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextStrokeTransparency = 0.2,
		})
		n.ZIndex = 4
		table.insert(buildingNames, n)
	end

	-- places: glyph + name (names appear once zoomed in; undiscovered places are dimmed)
	local poiNames: { TextLabel } = {}
	local function marker(parent: Instance, kind: string, size: number): TextLabel
		local g, color = MapData.style(kind)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Size = UDim2.fromOffset(size, size)
		t.Font = Enum.Font.GothamBold
		t.TextSize = size
		t.TextColor3 = color
		t.TextStrokeTransparency = 0.3
		t.Text = g
		t.ZIndex = 6
		t.Parent = parent
		return t
	end
	local placed: { [string]: boolean } = {}
	-- names already on the map (footprints, markers): stations with the same name are not repeated
	local named: { [string]: boolean } = {}
	for _, b in MapData.footprints() do
		named[b.locKey] = true
	end
	local function place(m: any): TextLabel?
		if placed[m.id] then
			return nil
		end
		placed[m.id] = true
		local repeated = named[m.locKey] == true -- a building with this name already shows it
		named[m.locKey] = true
		local known = ALWAYS[m.kind] or discovered(m.x, m.z)
		local big = m.kind == "boss" or m.kind == "outpost"
		local t = marker(canvas, m.kind, m.kind == "poi" and 12 or (big and 18 or 15))
		t.Position = frac(m.x, m.z)
		if not known then
			t.TextTransparency = 0.55
		end
		local name = C.label(t, Loc.t(m.locKey), {
			Size = UDim2.fromOffset(170, 15),
			Position = UDim2.new(0.5, 0, 1, 0),
			AnchorPoint = Vector2.new(0.5, 0),
			TextSize = Theme.size(big and 12 or 11),
			TextColor3 = select(2, MapData.style(m.kind)),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextStrokeTransparency = 0.35,
			TextTransparency = known and 0 or 0.5,
		})
		name.ZIndex = 6
		if repeated and not big then
			name:Destroy()
		elseif not big then
			table.insert(poiNames, name)
		end
		return t
	end
	for _, m in MapData.extras() do
		place(m)
	end
	for _, m in MapData.static() do
		place(m)
	end

	-- E15b live-world detail: lakes and rivers, forests, people to talk to, Fort stations, intel pickups
	local dcfg = mcfg.detail
	local zoomLayers: { { min: number, items: { GuiObject } } } = {}
	local treeDots: { Frame } = {}
	if not detailCache then
		local ok, res = pcall(Net.invoke, "MapDetail")
		detailCache = if ok and type(res) == "table" then res else nil
	end
	local det = detailCache
	if det then
		for _, w in det.water or {} do
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.BackgroundColor3 = rgb(dcfg.waterColor)
			f.Position = frac(w[1] + w[3] / 2, w[2] + w[4] / 2)
			f.Size = UDim2.fromScale(w[3] / spanX, w[4] / spanZ)
			f.ZIndex = 2
			f.Parent = canvas
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.2, 0)
			corner.Parent = f
		end
		local trees = det.trees or {}
		for i = 1, #trees - 1, 2 do
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.BackgroundColor3 = rgb(dcfg.treeColor)
			f.Position = frac(trees[i], trees[i + 1])
			f.Size = UDim2.fromOffset(dcfg.treeSize, dcfg.treeSize)
			f.ZIndex = 2
			f.Parent = canvas
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = f
			table.insert(treeDots, f)
		end
		for _, n in det.npcs or {} do
			place({ id = "npc_" .. n[1] .. n[2], kind = "npc", x = n[2], z = n[3], locKey = n[4] })
		end
		local stations = { min = dcfg.stationZoom, items = {} :: { GuiObject } }
		for _, s in det.stations or {} do
			if named[s[4]] then
				continue
			end
			local t = place({ id = "st_" .. s[1], kind = "station", x = s[2], z = s[3], locKey = s[4] })
			if t then
				table.insert(stations.items, t)
			end
		end
		local intel = { min = dcfg.intelZoom, items = {} :: { GuiObject } }
		for _, c in det.intel or {} do
			local t = place({ id = "in_" .. c[1], kind = "intel", x = c[2], z = c[3], locKey = c[4] })
			if t then
				table.insert(intel.items, t)
			end
		end
		table.insert(zoomLayers, stations)
		table.insert(zoomLayers, intel)
	end

	-- live markers (refreshed while the map is open) + the route line to the mission target
	local live = C.frame(canvas, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	live.ZIndex = 7
	local route = Instance.new("Frame")
	route.Name = "Route"
	route.AnchorPoint = Vector2.new(0.5, 0.5)
	route.BorderSizePixel = 0
	route.BackgroundColor3 = Theme.Color.Amber
	route.BackgroundTransparency = 0.25
	route.ZIndex = 7
	route.Visible = false
	route.Parent = canvas
	local pool: { TextLabel } = {}
	local used = 0
	local you = marker(canvas, "you", 24)
	you.ZIndex = 9
	local function put(kind: string, pos: Vector3)
		used += 1
		local t = pool[used]
		if not t then
			t = marker(live, kind, 16)
			t.ZIndex = 8
			pool[used] = t
		end
		local g, color = MapData.style(kind)
		t.Text, t.TextColor3, t.Visible = g, color, true
		t.Position = frac(pos.X, pos.Z)
	end
	local function canvasPx(x: number, z: number): Vector2
		local sz = canvas.AbsoluteSize / uiScale()
		return Vector2.new((maxX - x) / spanX * sz.X, (maxZ - z) / spanZ * sz.Y)
	end
	local function refreshLive()
		used = 0
		local me = Players.LocalPlayer
		for _, p in Players:GetPlayers() do
			local r = p ~= me and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r then
				put("team", r.Position)
			end
		end
		local vf = Workspace:FindFirstChild("Vehicles")
		for _, v in vf and vf:GetChildren() or {} do
			local pp = v:IsA("Model") and v.PrimaryPart
			if pp then
				put("vehicle", pp.Position)
			end
		end
		for _, h in CollectionService:GetTagged("Helipad") do
			local hp = if h:IsA("Model") then h.PrimaryPart elseif h:IsA("BasePart") then h else nil
			if hp then
				put("helipad", hp.Position)
			end
		end
		local m, e = me:GetAttribute("MapMissionTarget"), me:GetAttribute("MapEventTarget")
		if typeof(m) == "Vector3" then
			put("mission", m)
		end
		if typeof(e) == "Vector3" then
			put("event", e)
		end
		for i = used + 1, #pool do
			pool[i].Visible = false
		end
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cam = Workspace.CurrentCamera
		you.Visible = root ~= nil
		if root then
			you.Position = frac(root.Position.X, root.Position.Z)
		end
		if cam then
			you.Rotation = MapData.heading(cam.CFrame.LookVector)
		end
		-- route line: you -> mission target
		if root and typeof(m) == "Vector3" then
			local a, b = canvasPx(root.Position.X, root.Position.Z), canvasPx(m.X, m.Z)
			local d = b - a
			route.Visible = d.Magnitude > 4
			route.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
			route.Size = UDim2.fromOffset(d.Magnitude, 3)
			route.Rotation = math.deg(math.atan2(d.Y, d.X))
		else
			route.Visible = false
		end
	end

	local function myPos(): Vector2?
		local root = Players.LocalPlayer.Character
			and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		return root and Vector2.new(root.Position.X, root.Position.Z) or nil
	end
	local function setZoom(z: number)
		zoom = math.clamp(z, mcfg.zoomMin, mcfg.zoomMax)
		for _, n in poiNames do
			n.Visible = zoom >= mcfg.poiNamesZoom
		end
		for _, n in buildingNames do
			n.Visible = zoom >= mcfg.buildingNamesZoom
		end
		for _, l in zoomLayers do
			for _, g in l.items do
				g.Visible = zoom >= l.min
			end
		end
		local ts = math.floor(mcfg.detail.treeSize * math.sqrt(zoom) + 0.5)
		for _, f in treeDots do
			f.Size = UDim2.fromOffset(ts, ts)
		end
		layout()
		refreshLive()
	end

	-- overlays on the view: north arrow, scale bar, hint
	local north = C.label(view, "▲\nN", {
		Size = UDim2.fromOffset(30, 36),
		Position = UDim2.fromOffset(10, 8),
		TextSize = Theme.size(14),
		TextColor3 = Theme.Color.Amber,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.3,
		Font = Theme.font(true),
	})
	north.ZIndex = 10
	local sb = C.frame(view, {
		Size = UDim2.fromOffset(180, 26),
		Position = UDim2.new(0, 12, 1, -34),
		BackgroundTransparency = 1,
	})
	sb.ZIndex = 10
	scaleBar = C.frame(sb, {
		Position = UDim2.fromOffset(0, 20),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
	})
	scaleBar.ZIndex = 10
	scaleText = C.label(sb, "", {
		Size = UDim2.fromOffset(120, 16),
		TextSize = Theme.size(12),
		TextStrokeTransparency = 0.3,
	})
	scaleText.ZIndex = 10

	-- side column: controls, selected zone info, legend
	local bar = C.frame(side, { Size = UDim2.new(1, 0, 0, 116), BackgroundTransparency = 1 })
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -4, 0, 34)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = bar
	C.button(bar, "+", function()
		setZoom(zoom * mcfg.zoomStep)
	end, { LayoutOrder = 1 })
	C.button(bar, "−", function()
		setZoom(zoom / mcfg.zoomStep)
	end, { LayoutOrder = 2 })
	C.button(bar, Loc.t("map.whole"), function()
		centre = worldCentre
		setZoom(1)
	end, { LayoutOrder = 3 })
	C.button(bar, Loc.t("map.centre"), function()
		local p = myPos()
		if p then
			centre = p
			setZoom(math.max(zoom, 4))
		end
	end, { LayoutOrder = 4 })
	-- E31 (owner: "teleport between the worlds I opened, from the map"): the world list with Travel buttons;
	-- locked worlds are shown locked and the server refuses them
	C.button(bar, Loc.t("map.travel"), function()
		ctx.open("Worlds")
	end, { LayoutOrder = 5, BackgroundColor3 = Theme.Color.Amber, Name = "MapTravel" })

	local info = C.frame(side, {
		Position = UDim2.fromOffset(0, 124),
		Size = UDim2.new(1, 0, 0, 170),
		BackgroundTransparency = 0.3,
		BackgroundColor3 = Theme.Color.Black,
	})
	local ipad = Instance.new("UIPadding")
	ipad.PaddingLeft, ipad.PaddingRight, ipad.PaddingTop = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 6)
	ipad.Parent = info
	local infoTitle = C.label(info, Loc.t("map.clickZone"), {
		Size = UDim2.new(1, 0, 0, 34),
		TextSize = Theme.size(13),
		TextColor3 = Theme.Color.Amber,
		TextWrapped = true,
		Font = Theme.font(true),
	})
	local infoBody = C.label(info, "", {
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 1, -40),
		TextSize = Theme.size(11),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local function showZone(id: string)
		local z = zones[id]
		infoTitle.Text = worldName(id)
		local lines = { threatText(z) }
		local boss = MapData.bossOf(id)
		if boss then
			table.insert(lines, "☠ " .. Loc.t(Config.get("Zombies")[boss].nameKey))
		end
		local n = 0
		for _, b in MapData.footprints() do
			if MapData.zoneAt(b.x, b.z) == id then
				n += 1
			end
		end
		table.insert(lines, Loc.t("map.buildings", { n = n }))
		local p = myPos()
		if p then
			local dist = (Vector2.new(z.center[1], z.center[2]) - p).Magnitude
			table.insert(
				lines,
				string.format("%d m · %s", dist, Loc.t(MapData.dirKey(p.X, p.Y, z.center[1], z.center[2])))
			)
		end
		if Loc.has("loc." .. id .. ".d") then
			table.insert(lines, "")
			table.insert(lines, Loc.t("loc." .. id .. ".d"))
		end
		infoBody.Text = table.concat(lines, "\n")
	end

	local legend = C.list(side, {
		Position = UDim2.fromOffset(0, 302),
		Size = UDim2.new(1, 0, 1, -302 - 60),
	})
	C.label(legend, Loc.t("map.legend"), {
		Size = UDim2.new(1, 0, 0, 20),
		TextSize = Theme.size(14),
		TextColor3 = Theme.Color.Amber,
		LayoutOrder = 0,
	})
	for i, k in mcfg.kinds do
		local row =
			C.frame(legend, { Size = UDim2.new(1, -8, 0, 20), BackgroundTransparency = 1, LayoutOrder = i })
		local g = marker(row, k.id, 15)
		g.Position = UDim2.new(rtl and 1 or 0, rtl and -10 or 10, 0.5, 0)
		C.label(row, Loc.t("map.kind." .. k.id), {
			Position = UDim2.fromOffset(rtl and 0 or 24, 0),
			Size = UDim2.new(1, -24, 1, 0),
			TextSize = Theme.size(12),
		})
	end
	C.label(side, Loc.t("map.help"), {
		Position = UDim2.new(0, 0, 1, -56),
		Size = UDim2.new(1, 0, 0, 56),
		TextSize = Theme.size(11),
		TextWrapped = true,
		TextColor3 = Theme.Color.TextDim,
	})

	-- input: drag to pan, click (no drag) selects a zone, wheel / pinch zoom
	local dragging: InputObject? = nil
	local last, pressAt = Vector2.zero, Vector2.zero
	local moved = 0
	local conns: { RBXScriptConnection } = {}
	local function worldAt(screen: Vector2): (number, number)
		local abs, sz = canvas.AbsolutePosition, canvas.AbsoluteSize
		local fx, fz = (screen.X - abs.X) / sz.X, (screen.Y - abs.Y) / sz.Y
		return maxX - fx * spanX, maxZ - fz * spanZ
	end
	table.insert(
		conns,
		view.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				dragging = input
				last = Vector2.new(input.Position.X, input.Position.Y)
				pressAt, moved = last, 0
			end
		end)
	)
	table.insert(
		conns,
		view.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseWheel then
				-- zoom toward the cursor: keep the world point under the mouse in place
				-- input.Position is in the same space as AbsolutePosition; GetMouseLocation includes the top-bar
				-- inset (58 px), which pushed every zoom step further off the cursor
				local k = uiScale()
				local mouse = Vector2.new(input.Position.X, input.Position.Y)
				local mid = view.AbsolutePosition + view.AbsoluteSize / 2
				local off = (mouse - mid) / k
				local s0 = base * zoom
				local wx, wz = centre.X - off.X / s0, centre.Y - off.Y / s0
				setZoom(input.Position.Z > 0 and zoom * mcfg.zoomStep or zoom / mcfg.zoomStep)
				local s1 = base * zoom
				centre = Vector2.new(wx + off.X / s1, wz + off.Y / s1)
				layout()
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.InputChanged:Connect(function(input)
			if
				dragging
				and (
					input.UserInputType == Enum.UserInputType.MouseMovement
					or (input == dragging and input.UserInputType == Enum.UserInputType.Touch)
				)
			then
				local p = Vector2.new(input.Position.X, input.Position.Y)
				local d = p - last
				last = p
				moved = math.max(moved, (p - pressAt).Magnitude)
				local s = base * zoom * uiScale()
				-- dragging right moves the view west (+X), dragging down moves it north (+Z)
				centre += Vector2.new(d.X / s, d.Y / s)
				layout()
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.InputEnded:Connect(function(input)
			if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
				dragging = nil
				if moved < 6 then
					-- a click: show the zone under the cursor (GuiInset-free: map GUI ignores the inset)
					local inset = game:GetService("GuiService"):GetGuiInset()
					local x, z = worldAt(Vector2.new(input.Position.X, input.Position.Y + inset.Y))
					local id = MapData.zoneAt(x, z)
					if id then
						showZone(id)
					end
				end
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.TouchPinch:Connect(function(_, scale, _, state)
			if state == Enum.UserInputState.Change then
				setZoom(zoom * (1 + (scale - 1) * 0.05))
			end
		end)
	)
	table.insert(conns, view:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	local acc = 0
	table.insert(
		conns,
		RunService.RenderStepped:Connect(function(dt)
			acc += dt
			if acc >= 1 / mcfg.dynamicHz then
				acc = 0
				refreshLive()
			end
		end)
	)
	ctx.root.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
	end)

	-- opens on the WHOLE world; the zone you stand in is shown in the info panel
	centre = worldCentre
	setZoom(1)
	local p = myPos()
	local here = p and MapData.zoneAt(p.X, p.Y)
	if here then
		showZone(here)
	end
	task.defer(function()
		layout()
		refreshLive()
	end)
end
