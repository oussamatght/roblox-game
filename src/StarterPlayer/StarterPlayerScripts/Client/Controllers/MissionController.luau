--!strict
-- Objective tracker + 3D waypoint for the active mission, world-event marker and timer.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Theme = require(Shared.UI.Theme)
local Config = require(Shared.Config)
local MapData = require(Shared.Logic.MapData)
local Pois = require(Shared.Logic.Pois)

local MC = {}
MC.Deps = { "HUDController" }
local hud: any
local mission: any = nil
local event: any = nil
-- Phase E24 guide: the campaign's next step when no mission runs (from WorldProgressionService.nextStep)
local nextStep: any = nil
local nextPos: Vector3? = nil
local nextText = ""

function MC:Init(all)
	hud = all.HUDController
end

local function objectiveText(m: any): string
	if not m then
		return ""
	end
	local k = m.kind
	local args = {
		c = m.count,
		n = m.n or 1,
		poi = m.poi or "",
		boss = m.boss and ("zombie." .. m.boss) or "",
		npc = m.escortKey or "",
	}
	local key = "obj." .. tostring(k)
	if k == "puzzle" then
		key = "obj.puzzle." .. tostring(m.objId)
	elseif k == "interact" and type(m.objId) == "string" and string.sub(m.objId, 1, 7) == "Descend" then
		key = "obj.descend"
	end
	local text = Loc.t(key, args)
	if k == "restore" or k == "defend" then
		text ..= string.format("  %d%%", math.floor(m.fraction * 100))
	end
	if m.escortHp then
		text ..= "\n" .. Loc.t("obj.escortHp", { npc = m.escortKey, hp = math.ceil(m.escortHp * 100) })
	end
	if m.endsAt then
		local left = math.max(0, m.endsAt - Workspace:GetServerTimeNow())
		text ..= string.format("\n%s %d:%02d", Loc.t("obj.timeLeft"), left // 60, left % 60)
	end
	return Loc.t(m.nameKey) .. string.format(" (%d/%d)\n", m.index, m.total) .. text
end

local function beacon(name: string, color: Color3): (BasePart, TextLabel)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.new(1, 1, 1)
	local g = Instance.new("BillboardGui")
	g.Size, g.AlwaysOnTop, g.LightInfluence = UDim2.fromOffset(160, 44), true, 0
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	t.TextColor3, t.TextStrokeTransparency, t.Font, t.TextSize = color, 0.3, Theme.font(true), 16
	t.Parent = g
	g.Parent = p
	return p, t
end

-- Phase E8 debrief: a banner (not a blocking screen) with the result, reason and rewards.
local banner: Frame? = nil
local function showResult(r: any)
	if banner then
		banner:Destroy()
	end
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("MissionResult") :: ScreenGui?
	if not gui then
		local g = Instance.new("ScreenGui")
		g.Name, g.ResetOnSpawn, g.DisplayOrder = "MissionResult", false, 15
		g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		gui = g
	end
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Position, f.Size =
		Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.12), UDim2.fromOffset(460, 112)
	f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel = Theme.Color.Black, 0.25, 0
	local corner = Instance.new("UICorner")
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = r.ok and Theme.Color.Amber or Theme.Color.Red, 2
	stroke.Parent = f
	local function text(y: number, h: number, t: string, size: number, color: Color3, bold: boolean)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency, l.Position, l.Size = 1, UDim2.fromOffset(12, y), UDim2.new(1, -24, 0, h)
		l.Font, l.TextSize, l.TextColor3, l.Text, l.TextWrapped = Theme.font(bold), size, color, t, true
		l.Parent = f
	end
	text(
		8,
		30,
		Loc.t(r.ok and "result.complete" or "result.failed") .. "  •  " .. Loc.t(r.nameKey),
		20,
		r.ok and Theme.Color.Amber or Theme.Color.Red,
		true
	)
	if r.ok then
		local line = Loc.t("result.rewards", { credits = r.credits, xp = r.xp })
			.. ((r.tokens or 0) > 0 and ("  •  +" .. r.tokens .. " " .. Loc.t("brief.tokens")) or "")
		text(
			42,
			24,
			line .. (r.repeated and ("  (" .. Loc.t("brief.replay") .. ")") or ""),
			15,
			Theme.Color.Text,
			false
		)
	else
		text(42, 24, Loc.t("fail.why." .. tostring(r.reason)), 15, Theme.Color.Text, false)
	end
	local hint = r.ok and "" or Loc.t(r.canRetry and "result.retryHint" or "result.leaderHint")
	text(
		70,
		34,
		string.format("%s %d:%02d   %s", Loc.t("result.time"), (r.time or 0) // 60, (r.time or 0) % 60, hint),
		13,
		Theme.Color.TextDim,
		false
	)
	f.Parent = gui
	banner = f
	task.delay(9, function()
		if banner == f then
			f:Destroy()
			banner = nil
		end
	end)
end

-- Phase E15 MISSION GUIDE (owner: "make the mission guide the player, he sees where the mission is"):
--   * a light beam rising from the objective, visible across the map
--   * a guide line under the compass: "◆ World 1 · Greywood City · 340 m · NE" (which world to go to, how far, where)
--   * an arrow on the screen edge pointing at the objective while it is behind you or off screen
-- E44: numbers in Config/Campaign.beams.guide
local function guideCfg(): any
	return Config.get("Campaign").beams.guide
end

local function worldLabel(x: number, z: number): string
	local id = MapData.zoneAt(x, z)
	local zc = id and Config.get("Zones")[id]
	if not zc then
		return Loc.t("guide.between")
	end
	local w = if (zc.world or 0) == 0 then Loc.t("zone.hub") else Loc.t("zone.world", { n = zc.world })
	return w .. " · " .. Loc.t(zc.nameKey)
end
MC.worldLabel = worldLabel

local function makeGuide(): (Part, ScreenGui, TextLabel, TextLabel)
	local beam = Instance.new("Part")
	beam.Name = "MissionBeam"
	beam.Shape = Enum.PartType.Cylinder
	beam.Anchored, beam.CanCollide, beam.CanQuery, beam.CanTouch, beam.CastShadow =
		true, false, false, false, false
	beam.Material, beam.Color, beam.Transparency = Enum.Material.Neon, Theme.Color.Amber, 0.55
	beam.Size = Vector3.new(guideCfg().height, guideCfg().width, guideCfg().width)
	local g = Instance.new("ScreenGui")
	g.Name, g.ResetOnSpawn, g.DisplayOrder, g.IgnoreGuiInset = "MissionGuide", false, 3, true
	local line = Instance.new("TextLabel")
	line.Name = "GuideLine"
	-- E45: a share of the screen width (it ran off phone screens at 760 px), long text ends in "…"
	line.AnchorPoint, line.Position, line.Size =
		Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 112), UDim2.new(0.5, 0, 0, 26)
	line.TextTruncate = Enum.TextTruncate.AtEnd
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(760, 26)
	cap.Parent = line
	line.BackgroundColor3, line.BackgroundTransparency = Theme.Color.Black, 0.35
	line.TextColor3, line.Font, line.TextSize = Theme.Color.Amber, Theme.font(true), 16
	line.Visible = false
	local corner = Instance.new("UICorner")
	corner.Parent = line
	line.Parent = g
	local arrow = Instance.new("TextLabel")
	arrow.Name = "EdgeArrow"
	arrow.AnchorPoint, arrow.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(64, 64)
	arrow.BackgroundTransparency, arrow.Text = 1, "▲"
	arrow.TextColor3, arrow.TextStrokeTransparency, arrow.Font, arrow.TextSize =
		Theme.Color.Amber, 0.2, Theme.font(true), 44
	arrow.Visible = false
	local dist = Instance.new("TextLabel")
	dist.Name = "Dist"
	dist.AnchorPoint, dist.Position, dist.Size =
		Vector2.new(0.5, 0), UDim2.new(0.5, 0, 1, 2), UDim2.fromOffset(90, 18)
	dist.BackgroundTransparency, dist.TextColor3, dist.TextStrokeTransparency = 1, Theme.Color.Amber, 0.3
	dist.Font, dist.TextSize = Theme.font(true), 14
	dist.Parent = arrow
	arrow.Parent = g
	return beam, g, line, arrow
end

-- first place of a mission's objectives (its POI or interactable)
local function firstPlace(objectives: { any }): Vector3?
	for _, o in objectives do
		local name = o.poi or (o.kind == "interact" and o.id) or nil
		if type(name) == "string" then
			local ok, p = pcall(Pois.get, name)
			if ok and typeof(p) == "Vector3" then
				return p
			end
		end
	end
	return nil
end

-- E44: true when the step shown is a world's boss fight (the boss objective itself, or the boss mission / lair
-- as the campaign's next step): the beam turns red and is marked as the boss
local function hasBoss(def: any): boolean
	for _, o in def and def.objectives or {} do
		if o.kind == "boss" then
			return true
		end
	end
	return false
end

function MC.bossStage(): boolean
	if mission then
		return mission.kind == "boss" or mission.kind == "slay" or mission.kind == "hunt"
	end
	local n = nextStep
	if not n then
		return false
	end
	return n.kind == "boss" or (n.kind == "mission" and hasBoss(Config.get("Missions")[n.id]))
end

-- E24: where the next step is and how the guide line names it
local function resolveNext()
	nextPos, nextText = nil, ""
	local n = nextStep
	if not n then
		return
	end
	if n.kind == "mission" then
		local def = Config.get("Missions")[n.id]
		if def then
			nextPos = firstPlace(def.objectives)
			nextText = Loc.t("guide.next.mission", { name = Loc.t(def.nameKey) })
		end
	elseif n.kind == "boss" then
		for _, m in MapData.extras() do
			if m.kind == "boss" and m.id == "boss_" .. tostring(n.boss) then
				nextPos = Vector3.new(m.x, 0, m.z)
			end
		end
		nextText = Loc.t("guide.next.boss", { boss = Loc.t("zombie." .. tostring(n.boss)) })
	elseif n.kind == "checkpoint" then
		-- E42: after a mission, the world's checkpoint flag (save your place there)
		if typeof(n.pos) == "Vector3" then
			nextPos = n.pos
		end
		nextText = Loc.t("guide.next.checkpoint", { n = n.world })
	elseif n.kind == "trial" then
		nextText = Loc.t(
			"guide.next.trial",
			{ n = n.world, name = Loc.t(Config.get("Ecosystems").worlds[n.world].nameKey) }
		)
	end
end

-- Phase E14: current mission target and world-event position for the minimap / full map (nil when none).
-- E24: with no mission running, the campaign's next step is the target.
-- E43: while you are above ground, a target in the underground is reached through its region's entrance
local function viaEntrance(target: any): any
	local root = Players.LocalPlayer.Character
		and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if
		mission
		and typeof(mission.via) == "Vector3"
		and typeof(target) == "Vector3"
		and root
		and root.Position.Y > target.Y + 100
	then
		return mission.via
	end
	return target
end

function MC.targets(): (Vector3?, Vector3?)
	local m = mission and viaEntrance(mission.target)
	if not mission then
		m = nextPos
	end
	local e = event and event.pos
	return (typeof(m) == "Vector3" and m or nil), (typeof(e) == "Vector3" and e or nil)
end

function MC:Start()
	local wp, wpText = beacon("MissionWaypoint", Theme.Color.Amber)
	local beam, guideGui, guideLine, edgeArrow = makeGuide()
	local bc = Config.get("Campaign").beams.colors.boss
	local bossColor = Color3.fromRGB(bc[1], bc[2], bc[3])
	guideGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local ev, evText = beacon("EventWaypoint", Theme.Color.Red)
	-- Phase E14: targets are mirrored to local attributes on the player (client-only, not replicated) so the map
	-- screen can read them without a controller reference
	local function publish()
		local m, e = MC.targets()
		Players.LocalPlayer:SetAttribute("MapMissionTarget", m)
		Players.LocalPlayer:SetAttribute("MapEventTarget", e)
	end
	Net.on("MissionState", function(m)
		mission = m
		publish()
		hud.setObjective(objectiveText(m))
	end)
	Net.on("MissionResult", showResult)
	-- E24: the campaign's next step (pushed on join, mission completion and world completion)
	local function onProgress(p: any)
		nextStep = p and p.next
		resolveNext()
		publish()
	end
	Net.on("WorldProgressionChanged", onProgress)
	task.spawn(function()
		onProgress(Net.invoke("WorldProgressionRequest"))
	end)
	Loc.Changed:Connect(resolveNext)
	Net.on("EventState", function(e)
		event = e
		publish()
		if e then
			hud.toast(Loc.t(e.nameKey), Theme.Color.Red)
		end
	end)
	Loc.Changed:Connect(function()
		hud.setObjective(objectiveText(mission))
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if mission and mission.endsAt then
				hud.setObjective(objectiveText(mission))
			end
		end
	end)
	RunService.RenderStepped:Connect(Profile.wrap("C/Mission", function()
		local root = Players.LocalPlayer.Character
			and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local target = mission and viaEntrance(mission.target)
		local guideNext = not mission and nextStep ~= nil
		if guideNext then
			target = nextPos
		end
		local cam = Workspace.CurrentCamera
		if target and root and cam then
			local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
			local meters = math.floor(flat.Magnitude)
			wp.Position = Vector3.new(target.X, root.Position.Y + 6, target.Z)
			wp.Parent = Workspace
			wpText.Text = string.format("◆ %dm", meters)
			-- E15 guide: beam, guide line, edge arrow
			-- E44: red at the boss stage, wider far away, Settings → Objective beam
			local g = guideCfg()
			local boss = MC.bossStage()
			local tint = if boss then bossColor else Theme.Color.Amber
			wpText.TextColor3 = tint
			guideLine.TextColor3 = tint
			edgeArrow.TextColor3 = tint
			if boss then
				wpText.Text = string.format("☠ %s · %dm", Loc.t("guide.boss"), meters)
			end
			if meters > g.near and Players.LocalPlayer:GetAttribute("Setting_missionBeam") ~= false then
				local w = math.clamp(meters * g.perStud, g.width, g.maxWidth)
				beam.Size = Vector3.new(g.height, w, w)
				beam.Color = tint
				beam.CFrame = CFrame.new(target.X, g.height / 2, target.Z) * CFrame.Angles(0, 0, math.rad(90))
				beam.Parent = Workspace
			else
				beam.Parent = nil
			end
			guideLine.Text = string.format(
				"%s%s · %d m · %s",
				if guideNext then "▶ " .. nextText .. " · " elseif boss then "☠ " else "◆ ",
				-- E51: in the same world the name of the place says more than the name of the world
				if mission
						and mission.poi
						and MapData.zoneAt(target.X, target.Z)
							== MapData.zoneAt(root.Position.X, root.Position.Z)
					then Loc.t(mission.poi)
					else worldLabel(target.X, target.Z),
				meters,
				Loc.t(MapData.dirKey(root.Position.X, root.Position.Z, target.X, target.Z))
			)
			guideLine.Visible = not cam:GetAttribute("Cinematic")
			local aim = Vector3.new(target.X, root.Position.Y + 4, target.Z)
			local sp, onScreen = cam:WorldToViewportPoint(aim)
			local vp = cam.ViewportSize
			if onScreen and sp.Z > 0 then
				edgeArrow.Visible = false
			else
				-- direction on screen: project the target into camera space (behind = flipped to the bottom)
				local rel = cam.CFrame:PointToObjectSpace(aim)
				local dir = Vector2.new(rel.X, -rel.Y)
				if rel.Z > 0 then
					dir = Vector2.new(rel.X, math.abs(rel.Y) + 1)
				end
				if dir.Magnitude < 1e-3 then
					dir = Vector2.new(0, 1)
				end
				dir = dir.Unit
				local half = vp / 2 - Vector2.new(g.edgeInset, g.edgeInset)
				local k = math.min(
					half.X / math.max(math.abs(dir.X), 1e-3),
					half.Y / math.max(math.abs(dir.Y), 1e-3)
				)
				local pos = vp / 2 + dir * k
				edgeArrow.Position = UDim2.fromOffset(pos.X, pos.Y)
				edgeArrow.Rotation = math.deg(math.atan2(dir.X, -dir.Y))
				local d = edgeArrow:FindFirstChild("Dist") :: TextLabel
				d.Text = string.format("%d m", meters)
				d.Rotation = -edgeArrow.Rotation
				edgeArrow.Visible = true
			end
		else
			wp.Parent = nil
			beam.Parent = nil
			edgeArrow.Visible = false
			-- E24: a next step without a place (a trial) is still named
			guideLine.Text = "▶ " .. nextText
			guideLine.Visible = guideNext
				and nextText ~= ""
				and cam ~= nil
				and not cam:GetAttribute("Cinematic")
		end
		if event and event.pos and root then
			ev.Position = event.pos + Vector3.new(0, 8, 0)
			ev.Parent = Workspace
			local left = math.max(0, event.endsAt - Workspace:GetServerTimeNow())
			evText.Text = string.format("%s  %d:%02d", Loc.t(event.nameKey), left // 60, left % 60)
		else
			ev.Parent = nil
		end
	end))
end

return MC
