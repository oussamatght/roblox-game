--!strict
-- Phase E9: squad panel (teammate health, status, distance) and world markers (teammates through walls, downed
-- teammates at any range, your own dropped-gear cache). Reads replicated Humanoid health and the Downed/BleedUntil
-- player attributes; no extra network traffic.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Coop = require(Shared.Logic.Coop)
local Loc = require(Shared.Localization)
local Rtl = require(Shared.UI.Rtl)
local Theme = require(Shared.UI.Theme)

local SH = {}
SH.Deps = { "SquadController" }
local squadCtl: any
local me = Players.LocalPlayer

type Row = { frame: Frame, name: TextLabel, info: TextLabel, fill: Frame }
type Marker = { gui: BillboardGui, title: TextLabel, fill: Frame }
local rows: { [number]: Row } = {}
local markers: { [number]: Marker } = {}

function SH:Init(all)
	squadCtl = all.SquadController
end

local STATUS_COLOR = {
	ok = Theme.Color.Green,
	vehicle = Theme.Color.Glow,
	downed = Theme.Color.Red,
	dead = Theme.Color.TextDim,
}

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font, l.TextColor3, l.TextStrokeTransparency = Theme.font(false), Theme.Color.Text, 0.5
	l.TextXAlignment = Loc.alignStart()
	for k, v in props do
		(l :: any)[k] = v
	end
	-- Phase E12: re-aligned / re-fonted on a language switch (UI/Rtl)
	if props.TextXAlignment == nil then
		Rtl.mark(l, "start")
	end
	if props.Font == nil then
		Rtl.markFont(l, false)
	end
	l.Parent = parent
	return l
end

local function bar(parent: Instance, pos: UDim2, size: UDim2): Frame
	local back = Instance.new("Frame")
	back.Position, back.Size, back.BorderSizePixel = pos, size, 0
	back.BackgroundColor3, back.BackgroundTransparency = Theme.Color.Black, 0.3
	local fill = Instance.new("Frame")
	fill.Name, fill.Size, fill.BorderSizePixel, fill.BackgroundColor3 =
		"Fill", UDim2.fromScale(1, 1), 0, Theme.Color.Green
	fill.Parent = back
	back.Parent = parent
	return fill
end

-- Teammate state: health fraction, status, distance (m) and seconds of bleed-out left.
local function stateOf(p: Player): (number, string, number?, number?)
	local ch = p.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local root = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	local myRoot = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hp = hum and hum.Health or 0
	local frac = hum and hum.MaxHealth > 0 and math.clamp(hp / hum.MaxHealth, 0, 1) or 0
	local status = Coop.status(hp, p:GetAttribute("Downed") == true, hum ~= nil and hum.SeatPart ~= nil)
	local dist = (root and myRoot) and (root.Position - myRoot.Position).Magnitude or nil
	local bleed = nil
	if status == "downed" then
		bleed = math.max(0, (p:GetAttribute("BleedUntil") or 0) - Workspace:GetServerTimeNow())
	end
	return frac, status, dist, bleed
end

-- Phase E11: an ending title follows the name (e.g. "Ana • Warden")
local function nameOf(p: Player): string
	local e = p:GetAttribute("Ending")
	if type(e) == "string" and e ~= "" then
		return p.DisplayName .. " • " .. Loc.t("title." .. e)
	end
	return p.DisplayName
end

local function statusText(status: string, dist: number?, bleed: number?): string
	local s = Loc.t("squadhud." .. status)
	if bleed then
		s ..= string.format(" %ds", math.ceil(bleed))
	end
	if dist and status ~= "dead" then
		s ..= string.format("  •  %dm", math.floor(dist))
	end
	return s
end

local function makeRow(panel: Frame, p: Player): Row
	local f = Instance.new("Frame")
	f.Size, f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel =
		UDim2.new(1, 0, 0, 42), Theme.Color.Black, 0.45, 0
	local name = label(f, {
		Position = UDim2.fromOffset(6, 2),
		Size = UDim2.new(1, -12, 0, 16),
		TextSize = 14,
		Font = Theme.font(true),
		Text = nameOf(p),
	})
	local info = label(f, {
		Position = UDim2.fromOffset(6, 18),
		Size = UDim2.new(1, -12, 0, 13),
		TextSize = 12,
		TextColor3 = Theme.Color.TextDim,
	})
	local fill = bar(f, UDim2.new(0, 6, 1, -8), UDim2.new(1, -12, 0, 5))
	f.Parent = panel
	return { frame = f, name = name, info = info, fill = fill }
end

local function makeMarker(p: Player): Marker
	local g = Instance.new("BillboardGui")
	g.Name = "SquadMarker_" .. p.UserId
	g.Size, g.StudsOffset, g.AlwaysOnTop, g.LightInfluence =
		UDim2.fromOffset(150, 40), Vector3.new(0, 3.2, 0), true, 0
	g.ResetOnSpawn = false
	local title = label(g, {
		Size = UDim2.new(1, 0, 0, 30),
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
	})
	local fill = bar(g, UDim2.new(0.2, 0, 1, -6), UDim2.new(0.6, 0, 0, 4))
	g.Parent = me:WaitForChild("PlayerGui")
	return { gui = g, title = title, fill = fill }
end

local function cacheMarker(part: BasePart)
	if part.Name ~= "GearCache" or part:GetAttribute("Owner") ~= me.UserId then
		return
	end
	local g = Instance.new("BillboardGui")
	g.Size, g.StudsOffset, g.AlwaysOnTop, g.LightInfluence =
		UDim2.fromOffset(160, 30), Vector3.new(0, 3, 0), true, 0
	g.Adornee = part
	local t = label(g, {
		Size = UDim2.fromScale(1, 1),
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Color.Amber,
	})
	g.Parent = me:WaitForChild("PlayerGui")
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(Profile.wrap("C/SquadHUD", function()
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not part.Parent then
			conn:Disconnect()
			g:Destroy()
			return
		end
		local d = root and (root.Position - part.Position).Magnitude or 0
		t.Text = string.format("▼ %s  %dm", Loc.t("coop.cache"), math.floor(d))
	end))
end

function SH:Start()
	local cfg = Config.get("Coop").hud
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "SquadHUD", false, 2
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = me:WaitForChild("PlayerGui")
	local panel = Instance.new("Frame")
	panel.Name, panel.BackgroundTransparency = "Squad", 1
	panel.Position = UDim2.fromOffset(16, 150)
	panel.Size = UDim2.fromOffset(200, 260)
	Rtl.mirror(panel, Loc.isRtl()) -- left edge in LTR, right edge in Arabic; follows language switches
	local layout = Instance.new("UIListLayout")
	layout.Padding, layout.SortOrder = UDim.new(0, 4), Enum.SortOrder.LayoutOrder
	layout.Parent = panel
	local weak = label(panel, {
		Size = UDim2.new(1, 0, 0, 16),
		TextSize = 13,
		TextColor3 = Theme.Color.Red,
		LayoutOrder = 0,
		Visible = false,
	})
	panel.Parent = gui

	for _, c in Workspace:GetChildren() do
		if c:IsA("BasePart") then
			cacheMarker(c)
		end
	end
	Workspace.ChildAdded:Connect(function(c)
		if c:IsA("BasePart") then
			task.defer(cacheMarker, c)
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(Profile.wrap("C/SquadHUD2", function(dt)
		acc += dt
		if acc < cfg.panelRefresh then
			return
		end
		acc = 0
		-- your own Weakened timer (after a death in standard/hardcore)
		local wu = me:GetAttribute("WeakenedUntil")
		local left = wu and (wu - Workspace:GetServerTimeNow()) or 0
		weak.Visible = left > 0
		if left > 0 then
			weak.Text = Loc.t("coop.weakened", { t = string.format("%d:%02d", left // 60, left % 60) })
		end
		local seen: { [number]: boolean } = {}
		for i, uid in squadCtl.members() do
			local p = Players:GetPlayerByUserId(uid)
			if p and p ~= me then
				seen[uid] = true
				local frac, status, dist, bleed = stateOf(p)
				local row = rows[uid] or makeRow(panel, p)
				rows[uid] = row
				row.frame.LayoutOrder = i
				row.name.Text = nameOf(p) -- an ending title can arrive mid-session
				row.info.Text = statusText(status, dist, bleed)
				row.info.TextColor3 = STATUS_COLOR[status] or Theme.Color.TextDim
				row.fill.Size = UDim2.fromScale(frac, 1)
				row.fill.BackgroundColor3 = frac < 0.35 and Theme.Color.Red or Theme.Color.Green
				local m = markers[uid] or makeMarker(p)
				markers[uid] = m
				local head = p.Character and p.Character:FindFirstChild("Head")
				m.gui.Adornee = head
				m.gui.Enabled = head ~= nil
					and status ~= "dead"
					and (status == "downed" or (dist or 0) <= cfg.markerMaxDistance)
				m.title.Text = (status == "downed" and "✚ " or "")
					.. nameOf(p)
					.. "\n"
					.. statusText(status, dist, bleed)
				m.title.TextColor3 = STATUS_COLOR[status] or Theme.Color.Green
				m.fill.Size = UDim2.fromScale(frac, 1)
			end
		end
		for uid, row in rows do
			if not seen[uid] then
				row.frame:Destroy()
				rows[uid] = nil
				if markers[uid] then
					markers[uid].gui:Destroy()
					markers[uid] = nil
				end
			end
		end
	end))
end

return SH
