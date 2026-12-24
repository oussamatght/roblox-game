--!strict
-- Phase E54 (client only): plays one manga page of Config/Manga. Panels arrive one after the other, the camera moves
-- slowly over each drawing, the character's line stands in a speech bubble (a black box for the narrator) and is
-- spoken, sound words slam onto the page. Arabic pages read from right to left; the drawings are never mirrored.
-- The caller gives `step(dt)`, which returns true when the player skips the film.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Manga = require(Shared.Logic.Manga)
local Mix = require(Shared.Audio.Mix)
local Theme = require(Shared.UI.Theme)
local Voice = require(Shared.UI.Voice)

local MangaPage = {}

local INK, PAPER = Color3.new(0, 0, 0), Color3.new(1, 1, 1)

type Shown = { panel: any, frame: Frame, picture: ImageLabel, scale: UIScale, at: number, length: number }

local function make(class: string, props: { [string]: any }, parent: Instance): any
	local i = Instance.new(class)
	for k, v in props do
		(i :: any)[k] = v
	end
	i.Parent = parent
	return i
end

-- load the drawings of a film before it starts (never waits)
function MangaPage.prepare(pages: { string })
	local cfg = Config.get("Manga")
	local list: { Instance } = {}
	for _, id in pages do
		for _, p in cfg.pages[id].panels do
			local img = Instance.new("ImageLabel")
			img.Image = cfg.art[p.art]
			table.insert(list, img)
		end
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
		for _, i in list do
			i:Destroy()
		end
	end)
end

local function bubble(page: Frame, panel: any, look: any, height: number, rtl: boolean)
	local at = Manga.place({ panel.bubble[1], panel.bubble[2], panel.bubble[3] }, rtl)
	local size = math.max(look.minText, math.floor(height * look.textSize))
	local spoken = panel.who ~= nil
	local pad = math.floor(size * 0.55)
	local box = make("Frame", {
		Name = "Bubble",
		-- low bubbles grow upwards, so long lines never leave the page
		AnchorPoint = Vector2.new(0, if at.y > 0.5 then 1 else 0),
		Position = UDim2.fromScale(at.x, if at.y > 0.5 then math.min(at.y + 0.11, 0.985) else at.y),
		Size = UDim2.fromScale(at.w, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = if spoken then PAPER else INK,
		BorderSizePixel = 0,
		ZIndex = 20,
	}, page)
	make("UIStroke", { Color = if spoken then INK else PAPER, Thickness = if spoken then 3 else 2 }, box)
	if spoken then
		make("UICorner", { CornerRadius = UDim.new(0, math.floor(size * 0.9)) }, box)
	end
	make("UIPadding", {
		PaddingLeft = UDim.new(0, pad),
		PaddingRight = UDim.new(0, pad),
		PaddingTop = UDim.new(0, math.floor(pad * 0.6)),
		PaddingBottom = UDim.new(0, math.floor(pad * 0.6)),
	}, box)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, box)
	local function text(order: number, words: string, bold: boolean, px: number)
		make("TextLabel", {
			Name = if order == 1 then "Who" else "Line",
			LayoutOrder = order,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Text = words,
			TextWrapped = true,
			TextSize = px,
			Font = Theme.font(bold),
			TextColor3 = if spoken then INK else PAPER,
			TextXAlignment = Loc.alignStart(),
			ZIndex = 21,
		}, box)
	end
	if spoken then
		text(1, string.upper(Loc.t(panel.who)), true, math.max(look.minText - 2, math.floor(size * 0.72)))
	end
	text(2, Loc.t(panel.line), false, size)
	return make("UIScale", { Scale = 0.6 }, box)
end

local function soundWord(page: Frame, panel: any, look: any, height: number, rtl: boolean): UIScale
	local x = panel.sfx.at[1]
	local word = make("TextLabel", {
		Name = "SoundWord",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(if rtl then 1 - x else x, panel.sfx.at[2]),
		Size = UDim2.fromScale(0.5, look.sfxSize * 1.3),
		Rotation = panel.sfx.tilt,
		BackgroundTransparency = 1,
		Text = Loc.t(panel.sfx.key),
		TextSize = math.floor(height * look.sfxSize),
		Font = if rtl then Theme.font(true) else Enum.Font.Bangers,
		TextColor3 = INK,
		ZIndex = 15,
	}, page)
	make("UIStroke", { Color = PAPER, Thickness = math.max(3, math.floor(height * 0.008)) }, word)
	return make("UIScale", { Scale = 2.2 }, word)
end

-- plays the page; returns true when it was skipped
function MangaPage.play(id: string, step: (dt: number) -> boolean, corner: GuiObject?): boolean
	local cfg = Config.get("Manga")
	local look, def = cfg.look, cfg.pages[id]
	local rtl = Loc.isRtl()
	local white = def.paper == "white"
	local gui = make("ScreenGui", {
		Name = "MangaPage",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 51,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, Players.LocalPlayer:WaitForChild("PlayerGui"))
	make("Frame", {
		Name = "Paper",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = if white then PAPER else INK,
		BorderSizePixel = 0,
	}, gui)
	local page: Frame = make("Frame", {
		Name = "Page",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(look.fill, look.fill),
		BackgroundTransparency = 1,
	}, gui)
	make("UIAspectRatioConstraint", { AspectRatio = look.aspect }, page)
	local home: Instance? = corner and corner.Parent
	local place, anchor = corner and corner.Position, corner and corner.AnchorPoint
	if corner then -- the skip hint stays readable on white paper
		corner.ZIndex = 60
		corner.BackgroundColor3, corner.BackgroundTransparency = INK, 0.25
		if rtl then -- the first text of an Arabic page stands in the right corner
			corner.AnchorPoint, corner.Position = Vector2.zero, UDim2.fromOffset(16, 14)
		end
		corner.Parent = gui
	end
	local shown: { Shown } = {}
	local pops: { { scale: UIScale, at: number, from: number } } = {}
	local hitAt, hit = -math.huge, 0
	local skipped = false

	-- one frame of everything on the page; true = skipped
	local function frame(leave: number?): boolean
		local dt = RunService.RenderStepped:Wait()
		local now = os.clock()
		for _, s in shown do
			local k = (now - s.at) / look.enterTime
			local dx, dy, scale = Manga.enter(look, s.panel.enter, k, rtl)
			local r = Manga.place(s.panel.rect, rtl)
			s.frame.Position = UDim2.fromScale(r.x + r.w / 2 + dx, r.y + r.h / 2 + dy)
			s.scale.Scale = scale
			local a = (now - s.at) / s.length
			local fx, fy = Manga.focus(s.panel, a)
			local w, h, x, y = Manga.cover(look, look.aspect * r.w / r.h, Manga.zoom(s.panel, a), fx, fy)
			s.picture.Size = UDim2.fromScale(w, h)
			s.picture.Position = UDim2.fromScale(x, y)
		end
		for _, p in pops do
			local k = math.clamp((now - p.at) / 0.16, 0, 1)
			p.scale.Scale = p.from + (1 - p.from) * (1 - (1 - k) ^ 3)
		end
		local sx, sy = Manga.shake(look, hit, now - hitAt)
		page.Position = UDim2.fromScale(0.5 + sx + (leave or 0) * (if rtl then 1 else -1), 0.5 + sy)
		return step(dt)
	end
	local function during(seconds: number, fn: ((a: number) -> number)?): boolean
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			if frame(fn and fn((os.clock() - t0) / seconds)) then
				return true
			end
		end
		return false
	end

	for order, p in def.panels do
		local f: Frame = make("Frame", {
			Name = "Panel" .. order,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(5, 5),
			Size = UDim2.fromScale(p.rect[3], p.rect[4]),
			BackgroundColor3 = PAPER,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			ZIndex = 1 + order,
		}, page)
		local picture: ImageLabel = make("ImageLabel", {
			Name = "Drawing",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = cfg.art[p.art],
			ScaleType = Enum.ScaleType.Stretch,
		}, f)
		make("UIStroke", {
			Color = if white then INK else PAPER,
			Thickness = math.max(2, look.border * page.AbsoluteSize.Y / 720),
			LineJoinMode = Enum.LineJoinMode.Miter,
		}, f)
		local s: Shown = {
			panel = p,
			frame = f,
			picture = picture,
			scale = make("UIScale", {}, f),
			at = os.clock(),
			length = p.t,
		}
		table.insert(shown, s)
		if p.sound then
			local snd = Manga.find(Config.get("Audio"), p.sound)
			if type(snd) == "string" and snd ~= "" then
				Mix.play(snd, nil, 0.8)
			end
		end
		if during(look.sfxDelay) then
			skipped = true
			break
		end
		if p.shake then
			hitAt, hit = os.clock(), p.shake
		end
		local height = page.AbsoluteSize.Y
		if p.sfx then
			table.insert(pops, { scale = soundWord(page, p, look, height, rtl), at = os.clock(), from = 2.2 })
		end
		if during(look.bubbleDelay) then
			skipped = true
			break
		end
		table.insert(pops, { scale = bubble(page, p, look, height, rtl), at = os.clock(), from = 0.6 })
		local spoken = Voice.say(p.line, { speaker = p.who })
		s.length = Manga.duration(look, p, spoken, utf8.len(Loc.t(p.line)) or 0)
		if during(math.max(0.1, s.length - (os.clock() - s.at))) then
			skipped = true
			break
		end
	end
	if not skipped then
		skipped = during(look.hold) or during(look.turnTime, function(a)
			return a * a * 1.2
		end)
	end
	if corner and home then
		corner.BackgroundTransparency = 1
		corner.Position, corner.AnchorPoint = place :: UDim2, anchor :: Vector2
		corner.Parent = home
	end
	gui:Destroy()
	return skipped
end

return MangaPage
