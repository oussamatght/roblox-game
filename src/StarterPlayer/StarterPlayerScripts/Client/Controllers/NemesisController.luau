--!strict
-- Phase E59: draws the enemy that came back (NemesisService): its name, skulls for its rank and what it has learned
-- over its head, a red outline and a red glow, and announces it on screen. Presentation only.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Mix = require(Shared.Audio.Mix)
local Theme = require(Shared.UI.Theme)
local Title = require(Shared.UI.Title)

local NC = {}
NC.Deps = {}
local me = Players.LocalPlayer
local marks: { [Model]: { Instance } } = {}
local running = false

local function red(): Color3
	local c = Config.get("Nemesis").look.color
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function label(parent: Instance, text: string, y: number, h: number, color: Color3)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency, t.Position, t.Size = 1, UDim2.fromScale(0, y), UDim2.fromScale(1, h)
	t.Text, t.TextColor3, t.TextScaled, t.Font = text, color, true, Theme.font(true)
	t.TextStrokeTransparency = 0.3
	t.Parent = parent
end

local function mark(m: Model, name: number)
	local look = Config.get("Nemesis").look
	local head = m:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local rank = m:GetAttribute("NemesisRank")
	local trait = m:GetAttribute("NemesisTrait")
	local gui = Instance.new("BillboardGui")
	gui.Name, gui.Size, gui.StudsOffset = "NemesisName", UDim2.new(5, 110, 1.2, 38), Vector3.new(0, 3, 0)
	gui.MaxDistance, gui.LightInfluence, gui.Adornee = look.range, 0, head
	label(gui, Loc.t("nem.name." .. name), 0, 0.5, red())
	label(gui, string.rep("☠", if type(rank) == "number" then rank else 1), 0.5, 0.24, Theme.Color.Text)
	if type(trait) == "string" and trait ~= "" then
		label(gui, Loc.t("nem.trait." .. trait), 0.74, 0.26, Theme.Color.Amber)
	end
	gui.Parent = head
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = red(), look.light, 1.6, false
	light.Parent = head
	local edge = Instance.new("Highlight")
	edge.FillTransparency, edge.OutlineColor, edge.DepthMode = 1, red(), Enum.HighlightDepthMode.Occluded
	edge.Adornee = m
	edge.Parent = m
	marks[m] = { gui, light, edge }
end

local function sweep()
	local folder = Workspace:FindFirstChild("Zombies")
	for m, things in marks do
		if not m.Parent or m:GetAttribute("State") == "Dead" then
			for _, i in things do
				i:Destroy()
			end
			marks[m] = nil
		end
	end
	for _, m in if folder then folder:GetChildren() else {} do
		local name = m:GetAttribute("Nemesis")
		if name and not marks[m] and m:IsA("Model") and m:GetAttribute("State") ~= "Dead" then
			mark(m, name)
		end
	end
end

function NC:Start()
	Net.on("Nemesis", function(kind: string, name: number, rank: number, trait: string, credits: number?)
		local who = Loc.t("nem.name." .. name)
		local sounds = Config.get("Audio").horror
		local sub = if trait ~= "" then Loc.t("nem.trait." .. trait) else Loc.t("nem.sub." .. kind)
		if kind == "born" or kind == "again" then
			-- the death screen is full of text: say it when you are back on your feet
			me.CharacterAdded:Wait()
			task.wait(2.5)
			Title.show(Loc.t("nem." .. kind, { name = who }), Loc.t("nem.sub." .. kind), red(), 5)
			Mix.play(sounds.hit, nil, 0.6)
		elseif kind == "found" then
			Title.show(Loc.t("nem.found", { name = who }), sub, red(), 4.5)
			Mix.play(sounds.stinger, nil, 0.7)
			Mix.play(sounds.growl, nil, 0.5, 0.85)
		elseif kind == "gone" then
			Title.show(Loc.t("nem.gone", { name = who }), sub, Theme.Color.TextDim, 3.5)
		elseif kind == "slain" then
			Title.show(
				Loc.t("nem.slain", { name = who }),
				Loc.t("nem.sub.slain", { credits = credits or 0 }),
				Theme.Color.Amber,
				5
			)
			Mix.play(sounds.seal, nil, 0.6)
		end
		me:SetAttribute("NemesisRank", if kind == "slain" then nil else rank)
	end)
	running = true
	task.spawn(function()
		while running do
			sweep()
			task.wait(0.4)
		end
	end)
end

function NC:Destroy()
	running = false
	for _, things in marks do
		for _, i in things do
			i:Destroy()
		end
	end
	table.clear(marks)
end

return NC
