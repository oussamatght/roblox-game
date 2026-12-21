--!strict
-- Phase E27: presentation of pickups. Kill drops (tag "KillDrop", KillDropService) bob and spin locally and blink
-- before they vanish; a feed above the ammo counter lists what you picked up ("+24 Medium ammo", "+1 Bandage"),
-- from kill drops ("Pickup") and from searched containers ("LootOpened"). Money and scrap already have their own
-- pop-ups under the wallet (HUDController), so they are not repeated here.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)
local Net = require(Shared.Net.Client)
local Profile = require(Shared.Util.Profile)

local PC = {}
PC.Deps = { "AudioController" }

local audio: any
local feed: Frame
local order = 0

type Spin = { model: Model, base: CFrame, phase: number, expires: number }
local spins: { [Model]: Spin } = {}

function PC:Init(all)
	audio = all.AudioController
end

local function nameOf(kind: string, id: string): string
	if kind == "ammo" then
		local a = Config.get("Ammo")[id]
		return a and Loc.t(a.nameKey) or id
	end
	local it = Config.get("Items")[id]
	return it and Loc.t(it.nameKey) or id
end

local function push(kind: string, id: string, n: number)
	if type(n) ~= "number" or n <= 0 then
		return
	end
	order += 1
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromOffset(260, 20)
	l.BackgroundTransparency = 1
	l.Font = Theme.font(true)
	l.TextSize = Theme.size(14)
	l.TextStrokeTransparency = 0.4
	l.TextXAlignment = Enum.TextXAlignment.Right -- rtl-ok: stacked above the ammo counter, bottom-right
	l.TextColor3 = if kind == "ammo" then Theme.Color.Amber else Theme.Color.Text
	l.Text = Loc.t("drop.feed", { n = n, name = nameOf(kind, id) })
	l.LayoutOrder = -order
	l.Parent = feed
	local kids = 0
	for _, c in feed:GetChildren() do
		if c:IsA("TextLabel") then
			kids += 1
		end
	end
	if kids > 5 then
		-- oldest first out
		local oldest: TextLabel? = nil
		for _, c in feed:GetChildren() do
			if c:IsA("TextLabel") and (not oldest or c.LayoutOrder > (oldest :: TextLabel).LayoutOrder) then
				oldest = c
			end
		end
		if oldest then
			oldest:Destroy()
		end
	end
	task.delay(2.6, function()
		if l.Parent then
			local t = TweenService:Create(
				l,
				TweenInfo.new(0.6),
				{ TextTransparency = 1, TextStrokeTransparency = 1 }
			)
			t:Play()
			t.Completed:Wait()
			l:Destroy()
		end
	end)
end

local function track(inst: Instance)
	if not inst:IsA("Model") or spins[inst] then
		return
	end
	local base = inst:GetAttribute("Base")
	local exp = inst:GetAttribute("Expires")
	if typeof(base) ~= "CFrame" then
		return
	end
	spins[inst] = {
		model = inst,
		base = base,
		phase = math.random() * math.pi * 2,
		expires = if type(exp) == "number" then exp else math.huge,
	}
end

function PC:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PickupFeed"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	feed = Instance.new("Frame")
	feed.Name = "Feed"
	feed.AnchorPoint = Vector2.new(1, 1)
	feed.Position = UDim2.new(1, -16, 1, -104)
	feed.Size = UDim2.fromOffset(260, 130)
	feed.BackgroundTransparency = 1
	feed.Parent = gui
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 2)
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right -- rtl-ok: bottom-right HUD corner
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = feed

	Net.on("Pickup", function(kind: string, id: string, n: number)
		push(kind, id, n)
		audio.ui("click")
	end)
	Net.on("LootOpened", function(_container: Instance, summary: { string })
		if type(summary) ~= "table" then
			return
		end
		for _, s in summary do
			local kind, id, n = string.match(tostring(s), "^(%a+):([%w_]+):(%d+)$")
			if (kind == "ammo" or kind == "item") and id and n then
				push(kind, id, tonumber(n) or 0)
			end
		end
	end)

	for _, m in CollectionService:GetTagged("KillDrop") do
		track(m)
	end
	CollectionService:GetInstanceAddedSignal("KillDrop"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("KillDrop"):Connect(function(m)
		spins[m :: Model] = nil
	end)
	local blink = Config.get("KillDrops").blink
	local t = 0
	RunService.RenderStepped:Connect(Profile.wrap("C/Pickups", function(dt)
		t += dt
		local now = Workspace:GetServerTimeNow()
		for m, s in spins do
			if not m.Parent then
				spins[m] = nil
				continue
			end
			local y = math.sin(t * 2.2 + s.phase) * 0.18
			m:PivotTo(s.base * CFrame.new(0, y, 0) * CFrame.Angles(0, t * 1.6 + s.phase, 0))
			local left = s.expires - now
			local hide = left < blink and math.floor(t * 6) % 2 == 0
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = if hide then 0.85 else 0
				end
			end
		end
	end))
end

return PC
