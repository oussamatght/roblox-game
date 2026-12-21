--!strict
-- Command center: mission board (data from MissionService, Phase 6) + Fort Sentinel upgrade tree.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)

local function costText(cost: any): string
	local parts = {}
	for cur, n in cost do
		if n > 0 then
			table.insert(parts, n .. " " .. cur)
		end
	end
	return table.concat(parts, " / ")
end

local function clock(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d", sec // 60, sec % 60)
end

-- Phase E8: objective line for the briefing (same keys as the HUD tracker, before any progress).
local function objectiveLine(o: any): string
	local key = "obj." .. tostring(o.kind)
	if o.kind == "puzzle" then
		key = "obj.puzzle." .. tostring(o.objId)
	elseif o.kind == "interact" and type(o.objId) == "string" and string.sub(o.objId, 1, 7) == "Descend" then
		key = "obj.descend"
	end
	return Loc.t(
		key,
		{
			c = 0,
			n = o.n or 1,
			poi = o.poi or "",
			boss = o.boss and ("zombie." .. o.boss) or "",
			npc = o.npc or "",
		}
	)
end

-- Briefing: story line, objectives, rewards, rules; Accept starts the mission.
local function briefing(content: Frame, ctx: any, id: string, back: () -> ())
	content:ClearAllChildren()
	local b = Net.invoke("MissionBrief", id)
	if not b then
		back()
		return
	end
	local list = C.list(content, { Size = UDim2.new(1, 0, 1, -50) })
	local n = 0
	local function line(text: string, opts: { [string]: any }?)
		n += 1
		local o: { [string]: any } =
			{ Size = UDim2.new(1, 0, 0, Theme.size(24)), LayoutOrder = n, TextWrapped = true }
		for k, v in opts or {} do
			o[k] = v
		end
		return C.label(list, text, o)
	end
	line(
		Loc.t(b.nameKey) .. (b.main and ("  •  " .. Loc.t("brief.main")) or ""),
		{
			Font = Theme.font(true),
			TextSize = Theme.size(20),
			TextColor3 = Theme.Color.Amber,
			Size = UDim2.new(1, 0, 0, Theme.size(30)),
		}
	)
	line(Loc.t(b.descKey), { TextColor3 = Theme.Color.TextDim, Size = UDim2.new(1, 0, 0, Theme.size(40)) })
	if b.briefKey then
		line(
			Loc.t(b.speaker) .. ': "' .. Loc.t(b.briefKey) .. '"',
			{ Size = UDim2.new(1, 0, 0, Theme.size(48)), TextSize = Theme.size(14) }
		)
	end
	line(Loc.t("brief.objectives"), { Font = Theme.font(true) })
	for i, o in b.objectives do
		line(string.format("%d. %s", i, objectiveLine(o)), { TextSize = Theme.size(14) })
	end
	line(Loc.t("brief.rewards"), { Font = Theme.font(true) })
	local r = b.rewards
	local reward = string.format("%d $  •  %d XP", r.credits, r.xp)
		.. (r.tokens > 0 and string.format("  •  %d %s", r.tokens, Loc.t("brief.tokens")) or "")
	line(
		reward .. (b.repeated and not b.main and ("  (" .. Loc.t("brief.replay") .. ")") or ""),
		{ TextSize = Theme.size(14) }
	)
	line(Loc.t("brief.rules"), { Font = Theme.font(true) })
	line(
		Loc.t("brief.time", { t = b.timeLimit > 0 and clock(b.timeLimit) or Loc.t("brief.notime") }),
		{ TextSize = Theme.size(14) }
	)
	for _, f in b.fails do
		line("✕ " .. Loc.t("fail." .. f), { TextSize = Theme.size(14), TextColor3 = Theme.Color.Red })
	end
	local bar = C.frame(content, { Position = UDim2.new(0, 0, 1, -44), Size = UDim2.new(1, 0, 0, 40) })
	local l = Instance.new("UIListLayout")
	l.FillDirection, l.Padding = Enum.FillDirection.Horizontal, UDim.new(0, 8)
	l.HorizontalAlignment = Loc.isRtl() and Enum.HorizontalAlignment.Left or Enum.HorizontalAlignment.Right
	l.Parent = bar
	C.button(bar, Loc.t("dlg.back"), back, { Size = UDim2.fromOffset(120, 36) })
	if b.canStart then
		C.button(bar, Loc.t("mission.start"), function()
			Net.invoke("MissionStart", id)
			ctx.close()
		end, { Size = UDim2.fromOffset(140, 36) })
	else
		local why = b.reason == "cooldown" and Loc.t("brief.cooldown", { t = clock(b.replayIn or 0) })
			or Loc.t("mission.reason." .. tostring(b.reason))
		C.label(bar, why, { Size = UDim2.fromOffset(260, 36), TextColor3 = Theme.Color.Red })
	end
end

return function(ctx: any)
	local directBrief = type(ctx.args) == "table" and ctx.args.brief or nil
	C.tabs(ctx.root, {
		{
			label = Loc.t("mission.board"),
			build = function(content: Frame)
				local function board()
					content:ClearAllChildren()
					local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
					local state = Net.invoke("MissionList")
					if not state then
						C.label(list, Loc.t("mission.none"), { Size = UDim2.new(1, 0, 0, 40) })
						return
					end
					if state.retry then
						local row = C.row(list, Theme.size(52), { LayoutOrder = 0 })
						C.label(
							row,
							Loc.t("mission.retryRow", { name = state.retry.nameKey }),
							{
								Size = UDim2.new(0.62, 0, 1, 0),
								LayoutOrder = C.order(1),
								TextColor3 = Theme.Color.Red,
							}
						)
						C.button(row, Loc.t("mission.retry"), function()
							Net.invoke("MissionStart", state.retry.id)
							ctx.close()
						end, { Size = UDim2.fromOffset(120, 34), LayoutOrder = C.order(2) })
					end
					for i, m in state.available do
						local row = C.row(list, Theme.size(64), { LayoutOrder = i })
						local info =
							C.frame(row, { Size = UDim2.new(0.62, 0, 1, 0), LayoutOrder = C.order(1) })
						C.label(
							info,
							Loc.t(m.nameKey),
							{
								Size = UDim2.new(1, 0, 0.5, 0),
								Font = Theme.font(true),
								TextSize = Theme.size(16),
							}
						)
						local status = m.canStart and ""
							or ("  •  " .. Loc.t("mission.reason." .. tostring(m.reason)))
						C.label(
							info,
							Loc.t(m.descKey) .. "  •  " .. m.credits .. " $  •  Lv " .. m.level .. status,
							{
								Position = UDim2.fromScale(0, 0.5),
								Size = UDim2.new(1, 0, 0.5, 0),
								TextColor3 = Theme.Color.TextDim,
								TextSize = Theme.size(14),
							}
						)
						if m.active then
							C.button(row, Loc.t("mission.abandon"), function()
								Net.invoke("MissionAbandon", m.id)
								ctx.close()
							end, { Size = UDim2.fromOffset(120, 34), LayoutOrder = C.order(2) })
						else
							C.button(row, Loc.t("mission.brief"), function()
								briefing(content, ctx, m.id, board)
							end, { Size = UDim2.fromOffset(120, 34), LayoutOrder = C.order(2) })
						end
					end
				end
				if directBrief then
					briefing(content, ctx, directBrief, board)
					directBrief = nil
				else
					board()
				end
			end,
		},
		{
			label = Loc.t("up.title"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				local function render()
					list:ClearAllChildren()
					local l = Instance.new("UIListLayout")
					l.Padding, l.SortOrder = UDim.new(0, 6), Enum.SortOrder.LayoutOrder
					l.Parent = list
					local state = Net.invoke("BaseState")
					local ids = {}
					for id in state do
						table.insert(ids, id)
					end
					table.sort(ids)
					for i, id in ids do
						local u = state[id]
						local row = C.row(list, Theme.size(68), { LayoutOrder = i })
						local info =
							C.frame(row, { Size = UDim2.new(0.6, 0, 1, 0), LayoutOrder = C.order(1) })
						C.label(
							info,
							Loc.t(u.nameKey) .. string.format("  [%d/%d]", u.tier, u.max),
							{
								Size = UDim2.new(1, 0, 0.45, 0),
								Font = Theme.font(true),
								TextSize = Theme.size(16),
							}
						)
						C.label(
							info,
							Loc.t(u.descKey) .. (u.cost and ("  •  " .. costText(u.cost)) or ""),
							{
								Position = UDim2.fromScale(0, 0.45),
								Size = UDim2.new(1, 0, 0.55, 0),
								TextColor3 = Theme.Color.TextDim,
								TextSize = Theme.size(13),
							}
						)
						if u.canUpgrade then
							C.button(row, Loc.t("up.upgrade"), function()
								Net.invoke("BaseUpgrade", id)
								render()
							end, { Size = UDim2.fromOffset(120, 34), LayoutOrder = C.order(2) })
						else
							C.label(
								row,
								u.reason == "max" and Loc.t("up.max")
									or Loc.t("shop." .. (u.reason or "level")),
								{
									Size = UDim2.new(0.25, 0, 1, 0),
									LayoutOrder = C.order(2),
									TextColor3 = Theme.Color.Red,
								}
							)
						end
					end
				end
				render()
			end,
		},
	})
end
