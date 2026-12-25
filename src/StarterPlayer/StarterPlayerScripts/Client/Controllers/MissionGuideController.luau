--!strict
-- Phase E62: makes the mission clear (Config/MissionGuide, Logic/MissionGuide). Presentation only.
--  * a card beside the minimap: mission, every step ticked off / now / to come, how far you are, and how to do it with
--    the key of the device you hold; it changes with the moment (far away, driving, on the spot, no progress)
--  * with no mission running the card says what the next mission is and how to start it
--  * a big line when a step begins
--  * arrows on the ground that run from your feet towards the goal, around walls (Settings > Interface)
--  * the last few infected of a kill step are outlined, also behind walls
local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local L = require(Shared.Logic.MissionGuide)
local Loc = require(Shared.Localization)
local Pois = require(Shared.Logic.Pois)
local Profile = require(Shared.Util.Profile)
local Theme = require(Shared.UI.Theme)
local Title = require(Shared.UI.Title)
local C = require(Shared.UI.Components)

local G = {}
G.Deps = { "MissionController", "InputController", "AudioController" }

local me = Players.LocalPlayer
local cfg: any
local mc, input, audio: any
local card: Frame
local head, dist, how: TextLabel, TextLabel, TextLabel
local lines: { TextLabel } = {}
local fill: Frame
local signature = "" -- what the lines show
local stepId, stepSince, lastCount = "", 0, 0
local trail: { Model } = {}
local way: { Vector3 } = {}
local wayFrom, wayTo, wayAt, searching = Vector3.zero, Vector3.zero, 0, false
local marks: { Highlight } = {}

function G:Init(all)
	mc, input, audio = all.MissionController, all.InputController, all.AudioController
	cfg = Config.get("MissionGuide")
end

local function touch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

------------------------------------------------------------------ words

-- the switch, terminal, door... of a "use" step, by the name it carries in the world
local things: { [string]: string } = {}
local function thing(id: string?): string
	if not id then
		return Loc.t("step.thing")
	end
	if not things[id] then
		for _, p in CollectionService:GetTagged("Interactable") do
			if p:GetAttribute("InteractId") == id and p:GetAttribute("LocKey") then
				things[id] = p:GetAttribute("LocKey") :: string
				break
			end
		end
	end
	return Loc.t(things[id] or "step.thing")
end

local function order(s: L.Step): string
	local npc = s.npc and Config.get("MissionRules").npcs[s.npc]
	return Loc.t("step." .. s.key, {
		n = s.n,
		poi = if s.poi then Loc.t(Pois.locKey(s.poi)) else Loc.t("step.spot"),
		boss = if s.boss then Loc.t("zombie." .. s.boss) else "",
		npc = if npc then Loc.t(npc.nameKey) else "",
		thing = if s.key == "interact" then thing(s.id) else "",
	})
end

local function keys(): { [string]: any }
	return {
		use = if touch() then Loc.t("step.tapUse") else "[" .. input.label("Interact") .. "]",
		lamp = if touch() then Loc.t("touch.light") else "[" .. input.label("Flashlight") .. "]",
		map = if touch() then Loc.t("touch.map") else "[" .. input.label("Map") .. "]",
		board = if touch() then Loc.t("touch.missions") else "[" .. input.label("Missions") .. "]",
	}
end

------------------------------------------------------------------ the card

local function makeCard(parent: Instance)
	card = C.frame(parent, {
		Name = "MissionCard",
		BackgroundColor3 = Theme.Color.Black,
		BackgroundTransparency = 0.42,
		Position = UDim2.fromOffset(16, 16),
		Size = UDim2.fromOffset(cfg.card.width, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
	})
	Theme.applyScale(card)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = card
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 7), UDim.new(0, 8)
	pad.Parent = card
	local list = Instance.new("UIListLayout")
	list.Padding, list.SortOrder = UDim.new(0, 3), Enum.SortOrder.LayoutOrder
	list.Parent = card
	local function text(i: number, size: number, color: Color3, bold: boolean): TextLabel
		return C.label(card, "", {
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = i,
			TextSize = Theme.size(size),
			Font = Theme.font(bold),
			TextColor3 = color,
			TextWrapped = true,
			TextStrokeTransparency = 0.7,
		})
	end
	head = text(1, 14, Theme.Color.Amber, true)
	local back = C.frame(card, {
		LayoutOrder = 2,
		BackgroundTransparency = 0.55,
		BackgroundColor3 = Theme.Color.Steel,
		Size = UDim2.new(1, 0, 0, 3),
	})
	fill = C.frame(
		back,
		{ BackgroundTransparency = 0, BackgroundColor3 = Theme.Color.Amber, Size = UDim2.fromScale(0, 1) }
	)
	for i = 1, cfg.card.lines do
		lines[i] = text(2 + i, 13, Theme.Color.Text, false)
	end
	dist = text(20, 13, Theme.Color.Amber, true)
	how = text(21, 13, Color3.fromRGB(170, 215, 225), false)
end

-- the running part of the current step: 3/6, 45%
local function running(m: any): string
	if m.kind == "restore" or m.kind == "defend" then
		return string.format("  %d%%", math.floor(m.fraction * 100))
	elseif (m.n or 1) > 1 then
		return string.format("  %d/%d", m.count, m.n)
	end
	return ""
end

local function drawSteps(m: any)
	local def = Config.get("Missions")[m.id]
	local steps = L.steps(def and def.objectives or {}, m.index)
	local max = if touch() then cfg.card.linesTouch else cfg.card.lines
	local from, to = L.window(#steps, m.index, max)
	head.Text = Loc.t(m.nameKey) .. string.format("  ·  %d/%d", m.index, m.total)
	fill.Size = UDim2.fromScale(
		math.clamp((m.index - 1 + math.min(m.fraction or 0, 1)) / math.max(m.total, 1), 0, 1),
		1
	)
	for i, l in lines do
		local s = if i <= max then steps[from + i - 1] else nil
		l.Visible = s ~= nil and from + i - 1 <= to
		if s then
			local now = s.state == "now"
			l.Text = (if s.state == "done" then "✓ " elseif now then "▶ " else "·  ")
				.. order(s)
				.. (if now then running(m) else "")
			l.TextColor3 = if now
				then Theme.Color.Text
				elseif s.state == "done" then Theme.Color.Green
				else Theme.Color.TextDim
			l.TextTransparency = if s.state == "done" then 0.35 else 0
			l.TextSize = Theme.size(if now then 16 else 12)
			l.Font = Theme.font(now)
		end
	end
	local extra = ""
	if m.escortHp then
		extra = Loc.t("obj.escortHp", { npc = Loc.t(m.escortKey), hp = math.ceil(m.escortHp * 100) })
	end
	return extra
end

local function drawNext(name: string)
	head.Text = Loc.t("guide.card.next")
	fill.Size = UDim2.fromScale(0, 1)
	for i, l in lines do
		l.Visible = i == 1
	end
	lines[1].Text, lines[1].TextColor3, lines[1].TextTransparency = name, Theme.Color.Text, 0
	lines[1].TextSize, lines[1].Font = Theme.size(16), Theme.font(true)
end

------------------------------------------------------------------ arrows on the ground

local function makeTrail()
	for i = 1, cfg.trail.count do
		local m = Instance.new("Model")
		m.Name = "GuideArrow"
		for _, s in { -1, 1 } do
			local p = Instance.new("Part")
			p.Name = "Wing"
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
			p.Material, p.Color, p.Transparency = Enum.Material.Neon, Theme.Color.Amber, 0.35
			p.Size = Vector3.new(0.42, 0.06, 1.7)
			p.CFrame = CFrame.new(0.52 * s, 0, 0) * CFrame.Angles(0, math.rad(40 * s), 0)
			p.Parent = m
		end
		m.WorldPivot = CFrame.identity
		trail[i] = m
	end
end

local function hideTrail()
	for _, m in trail do
		m.Parent = nil
	end
end

local ray = RaycastParams.new()
local function floor(at: Vector3): Vector3
	local hit = Workspace:Raycast(at + Vector3.new(0, 5, 0), Vector3.new(0, -16, 0), ray)
	return if hit then hit.Position else at
end

-- a way around walls, a stretch at a time; straight ahead when none is found
local function search(from: Vector3, goal: Vector3)
	if searching then
		return
	end
	searching = true
	wayAt, wayFrom, wayTo = os.clock(), from, goal
	task.spawn(function()
		local flat = Vector3.new(goal.X - from.X, 0, goal.Z - from.Z)
		local stop = if flat.Magnitude > cfg.trail.look
			then floor(from + flat.Unit * cfg.trail.look + Vector3.new(0, 4, 0))
			else Vector3.new(goal.X, math.clamp(goal.Y, from.Y - 12, from.Y + 12), goal.Z)
		local path =
			PathfindingService:CreatePath({ AgentRadius = 2.2, AgentHeight = 5, AgentCanJump = true })
		local ok = pcall(path.ComputeAsync, path, from, stop)
		local points = { from }
		if ok and path.Status == Enum.PathStatus.Success then
			for _, w in path:GetWaypoints() do
				table.insert(points, w.Position)
			end
		else
			points[2] = stop
		end
		way = points
		searching = false
	end)
end

local function drawTrail(root: BasePart, goal: Vector3)
	local t = cfg.trail
	local feet = root.Position - Vector3.new(0, 2.8, 0)
	local now = os.clock()
	local moved = (feet - wayFrom).Magnitude > t.moved or (goal - wayTo).Magnitude > 6
	if #way == 0 or now - wayAt > t.every and moved then
		search(feet, goal)
	end
	if #way < 2 then
		hideTrail()
		return
	end
	-- skip the part already walked: start at the closest point of the way
	local from, best = 1, math.huge
	for i, p in way do
		local d = (p - feet).Magnitude
		if d < best then
			from, best = i, d
		end
	end
	local ahead = { feet }
	for i = math.min(from + 1, #way), #way do
		table.insert(ahead, way[i])
	end
	local points = L.along(ahead, t.first + (now * t.speed) % t.spacing, t.spacing, t.count)
	for i, m in trail do
		local p = points[i]
		if p then
			local at = floor(p.at) + Vector3.new(0, t.lift, 0)
			local dir = Vector3.new(p.dir.X, 0, p.dir.Z)
			m:PivotTo(CFrame.lookAt(at, at + (if dir.Magnitude > 0.01 then dir else Vector3.zAxis)))
			local fade = 0.2 + 0.65 * i / t.count
			for _, w in m:GetChildren() do
				(w :: BasePart).Transparency = fade
			end
			m.Parent = Workspace
		else
			m.Parent = nil
		end
	end
end

------------------------------------------------------------------ the last enemies

local function outline(m: any, root: BasePart)
	local want: { Model } = {}
	if m and table.find(cfg.fighting, m.kind) and (m.n or 1) - (m.count or 0) <= cfg.last.count then
		local list = {}
		for _, name in { "Zombies", "Humans" } do
			local f = Workspace:FindFirstChild(name)
			for _, z in f and f:GetChildren() or {} do
				if z:IsA("Model") and z:GetAttribute("State") ~= "Dead" and not z:GetAttribute("Friend") then
					local d = (z:GetPivot().Position - root.Position).Magnitude
					if d < cfg.last.range then
						table.insert(list, { z = z, d = d })
					end
				end
			end
		end
		table.sort(list, function(a, b)
			return a.d < b.d
		end)
		for i = 1, math.min(#list, cfg.last.mark) do
			table.insert(want, list[i].z)
		end
	end
	for i = 1, cfg.last.mark do
		local h = marks[i]
		if want[i] then
			if not h then
				h = Instance.new("Highlight")
				h.Name = "LastEnemy"
				h.FillTransparency, h.OutlineTransparency = 0.85, 0.1
				h.FillColor, h.OutlineColor = Theme.Color.Red, Theme.Color.Red
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.Parent = me:WaitForChild("PlayerGui")
				marks[i] = h
			end
			h.Adornee, h.Enabled = want[i], true
		elseif h then
			h.Adornee, h.Enabled = nil, false
		end
	end
end

------------------------------------------------------------------

function G:Start()
	local hud = me:WaitForChild("PlayerGui"):WaitForChild("HUD")
	makeCard(hud)
	makeTrail()
	local shownId = ""

	local function newStep(m: any)
		local id = m.id .. ":" .. m.index
		if id == stepId then
			return
		end
		local first = shownId ~= m.id
		shownId, stepId, stepSince, lastCount = m.id, id, os.clock(), 0
		task.spawn(function()
			-- after a film or another title, never over it
			local cam = Workspace.CurrentCamera
			repeat
				task.wait(cfg.title.repeatGap * 0.3)
			until not (cam and cam:GetAttribute("Cinematic")) or stepId ~= id
			if stepId ~= id then
				return
			end
			local def = Config.get("Missions")[m.id]
			local s = def and L.steps(def.objectives, m.index)[m.index]
			if s then
				Title.show(
					if first then Loc.t(m.nameKey) else order(s),
					if first then order(s) else Loc.t("guide.card.step", { n = m.index, total = m.total }),
					Theme.Color.Amber,
					cfg.title.seconds
				)
				audio.ui("notify")
			end
		end)
	end

	local slow = 1
	RunService.Heartbeat:Connect(Profile.wrap("C/MissionGuide", function(dt: number)
		slow += dt
		local cam = Workspace.CurrentCamera
		local char = me.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local film = cam ~= nil and cam:GetAttribute("Cinematic") == true
		local goal = mc.targets() :: Vector3?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local driving = hum ~= nil and hum.SeatPart ~= nil
		local m = mc.current()
		if
			root
			and goal
			and not film
			and not driving
			and not me:GetAttribute("Chapter") -- H2: a chapter has its own goal line
			and me:GetAttribute("Setting_guideTrail") ~= false
		then
			local flat = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z).Magnitude
			local floors = math.abs(goal.Y - root.Position.Y) > cfg.trail.climb
			if flat > cfg.trail.hide and not (floors and flat < cfg.here) then
				ray.FilterDescendantsInstances = { char :: any }
				drawTrail(root, goal)
			else
				hideTrail()
			end
		else
			hideTrail()
		end
		if slow < 0.25 then
			return
		end
		slow = 0
		local name = if m then "" else mc.nextName()
		-- E63: while a surprise runs near you its panel takes this place
		local busy = me:GetAttribute("SurpriseOn") == true
		card.Visible = not film and not busy and root ~= nil and (m ~= nil or name ~= "")
		if not root or not card.Visible then
			outline(nil, root :: any)
			return
		end
		local meters: number? = nil
		if goal then
			meters = math.floor(Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z).Magnitude)
		end
		local k = keys()
		local extra = ""
		if m then
			newStep(m)
			if m.count ~= lastCount or m.kind == "defend" or m.kind == "restore" then
				lastCount, stepSince = m.count, os.clock()
			end
			extra = drawSteps(m)
			local topic = L.topic(m.kind, m.objId)
			how.Text = Loc.t(
				L.advice(cfg, topic, {
					meters = meters,
					driving = driving,
					below = mc.below(),
					idle = os.clock() - stepSince,
				}),
				k
			)
		else
			stepId, shownId = "", ""
			drawNext(name)
			how.Text = Loc.t(
				if not meters
					then "how.next.board"
					elseif meters > cfg.far and not driving then "how.next.far"
					else "how.next",
				k
			)
		end
		outline(m, root)
		local where = if meters and goal
			then string.format("◆ %d m · %s", meters, Loc.t(mc.heading(root.Position, goal))) .. (if meters
					> cfg.far
				then "\n" .. mc.worldLabel(goal.X, goal.Z)
				else "")
			else ""
		if m and m.endsAt then
			local left = math.max(0, m.endsAt - Workspace:GetServerTimeNow())
			where ..= string.format("  ·  %s %d:%02d", Loc.t("obj.timeLeft"), left // 60, left % 60)
		end
		dist.Text = if extra ~= "" then where .. "\n" .. extra else where
		dist.Visible = dist.Text ~= ""
		local width = if touch() then cfg.card.widthTouch else cfg.card.width
		if card.Size.X.Offset ~= width then
			card.Size = UDim2.fromOffset(width, 0)
		end
		-- beside the minimap; without it, in its corner (the health bars and thumbsticks keep the lower left)
		local gui = me.PlayerGui:FindFirstChild("Minimap") :: ScreenGui?
		local map = gui and gui.Enabled and gui:FindFirstChild("Minimap") :: GuiObject?
		local x = 16
		if map and map.Visible then
			x += math.floor(map.AbsoluteSize.X) + cfg.card.gap
		end
		if card.Position.X.Offset ~= x then
			card.Position = UDim2.fromOffset(x, cfg.card.top)
		end
	end))
end

return G
