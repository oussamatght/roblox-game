--!strict
-- Phase E69: the runner's view of a race (RallyService, remote RallyState): the next gate and the one after it, the clock,
-- the medal that is still possible, and the result. The gates exist only on this screen. Presentation only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Logic = require(Shared.Logic.Thrills)
local Frontiers = require(Shared.Logic.Frontiers)
local Shapes = require(Shared.Models.Shapes)
local Net = require(Shared.Net.Client)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)

local RC = {}
RC.Deps = { "AudioController" }
local audio: any
local conns: { RBXScriptConnection } = {}
local part, v = Shapes.part, Shapes.v
local COLOR = {
	gold = Color3.fromRGB(255, 205, 80),
	silver = Color3.fromRGB(205, 214, 224),
	bronze = Color3.fromRGB(214, 140, 84),
	done = Color3.fromRGB(150, 160, 150),
}
local NEXT, LATER = Color3.fromRGB(80, 255, 150), Color3.fromRGB(255, 190, 80)

function RC:Init(all)
	audio = all.AudioController
end

local function ground(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -100, 0), params)
	return if hit then hit.Position.Y else 0
end

local function gate(at: Vector2, from: Vector2, radius: number, color: Color3, first: boolean): Model
	local m = Instance.new("Model")
	m.Name = "RallyGate"
	for _, x in { -radius, radius } do
		part(m, v(1, 30, 1), v(x, 9, 0), color, Enum.Material.Neon, { solid = false, alpha = 0.1 })
	end
	part(m, v(radius * 2, 1.6, 0.6), v(0, 23, 0), color, Enum.Material.Neon, { solid = false, alpha = 0.25 })
	if first then
		-- a pillar of light, seen from anywhere in the land
		part(m, v(2.4, 260, 2.4), v(0, 154, 0), color, Enum.Material.Neon, { solid = false, alpha = 0.55 })
	end
	local pos = Vector3.new(at.X, ground(at.X, at.Y), at.Y)
	m.WorldPivot = CFrame.new()
	m:PivotTo(CFrame.lookAt(pos, Vector3.new(from.X, pos.Y, from.Y)))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
	m.Parent = Workspace
	return m
end

local function clock(s: number): string
	return string.format("%d:%04.1f", s // 60, s % 60)
end

function RC:Start()
	local player = Players.LocalPlayer
	local cfg = Config.get("Thrills").rally
	local a = Config.get("Audio")
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "RallyHUD", false, 11
	gui.Parent = player:WaitForChild("PlayerGui")
	local function line(y: number, size: number): TextLabel
		return C.label(gui, "", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, y),
			Size = UDim2.fromOffset(420, size + 8),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = Theme.size(size),
			Font = Theme.font(true),
			TextStrokeTransparency = 0.2,
			Visible = false,
		})
	end
	local top, sub = line(150, 26), line(182, 16)
	local models: { Model } = {}
	local start: number? = nil
	local length, count, nextGate, wheels = 0, 0, 0, false
	local token = 0
	local function clear()
		for _, m in models do
			m:Destroy()
		end
		table.clear(models)
	end
	table.insert(
		conns,
		Net.on("RallyState", function(id: any, n: any, t0: any, result: any, onWheels: any)
			token += 1
			clear()
			local site
			for _, s in Config.get("Frontiers").sites do
				site = if s.id == id then s else site
			end
			top.Visible, sub.Visible, start = site ~= nil, site ~= nil, nil
			if not site or type(n) ~= "number" then
				return
			end
			if type(result) == "table" then
				local mine = token
				top.Text = Loc.t("thrill.medal." .. result.medal) .. "  " .. clock(result.seconds)
				top.TextColor3 = COLOR[result.medal]
				sub.Text =
					Loc.t("thrill.rally.result", { best = clock(result.best), credits = result.credits })
				audio.play(a.ui.levelup, nil, 0.6, 1)
				task.delay(6, function()
					if token == mine then
						top.Visible, sub.Visible = false, false
					end
				end)
				return
			end
			local gates: { Vector2 } = {}
			for _, g in Logic.gates(cfg, Config.get("Frontiers"), Config.get("Ruins").radius) do
				local x, z = Frontiers.toWorld(site, g.X, g.Y)
				table.insert(gates, Vector2.new(x, z))
			end
			length, count, nextGate, wheels = Logic.length(gates), #gates, n, onWheels == true
			start = if type(t0) == "number" then t0 else nil
			for k = 0, 1 do
				local g = gates[n + k]
				if g then
					local from = gates[n + k - 1] or gates[n + k + 1]
					table.insert(models, gate(g, from, cfg.radius, if k == 0 then NEXT else LATER, k == 0))
				end
			end
			if n > 1 then
				audio.play(a.ui.hover, nil, 0.5, 1 + n * 0.05)
			end
			top.TextColor3 = Color3.new(1, 1, 1)
			if not start then
				top.Text = Loc.t("thrill.rally.first")
				sub.Text = Loc.t("thrill.rally.goals", {
					foot = clock(Logic.limit(cfg, length, "gold", false)),
					wheels = clock(Logic.limit(cfg, length, "gold", true)),
				})
			end
		end)
	)
	table.insert(
		conns,
		RunService.Heartbeat:Connect(function()
			local t0 = start
			if not t0 then
				return
			end
			local t = math.max(0, Workspace:GetServerTimeNow() - t0)
			top.Text = clock(t) .. "   " .. Loc.t("thrill.rally.gate", { n = nextGate, total = count })
			sub.Text = ""
			for _, medal in { "gold", "silver", "bronze" } do
				local limit = Logic.limit(cfg, length, medal, wheels)
				if t < limit then
					sub.Text = Loc.t("thrill.medal." .. medal) .. " < " .. clock(limit)
					sub.TextColor3 = (COLOR :: any)[medal]
					break
				end
			end
		end)
	)
end

function RC:Destroy()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
end

return RC
