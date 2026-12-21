--!strict
-- Barracks: class + skill trees, daily/weekly operations, faction reputation, and the loadout (Inventory).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local ShopLogic = require(Shared.Logic.Shops)
local Inventory = require(script.Parent.Inventory)

local REASON = {
	class = "skill.wrongclass",
	owned = "skill.owned",
	order = "skill.order",
	points = "skill.points.none",
	range = "shop.range",
	funds = "notify.insufficient",
}

local function status(label: TextLabel, ok: boolean, reason: string?)
	label.Text = ok and Loc.t("veh.ok") or Loc.t(REASON[reason or ""] or "veh.failed")
	label.TextColor3 = ok and Theme.Color.Green or Theme.Color.Red
end

local function skillsTab(content: Frame, rebuild: () -> ())
	local cfg = Config.get("Skills")
	local st = Net.invoke("SkillState")
	if not st then
		return
	end
	local msg = C.label(
		content,
		"",
		{ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 26) }
	)
	local list = C.list(content, { Size = UDim2.new(1, 0, 1, -30) })
	-- class picker
	local classes = {}
	for id in cfg.classes do
		table.insert(classes, id)
	end
	table.sort(classes)
	local top = C.row(list, Theme.size(44), { LayoutOrder = 0 })
	for i, id in classes do
		C.button(
			top,
			Loc.t(cfg.classes[id].nameKey),
			function()
				local ok, why = Net.invoke("SkillChoose", id)
				status(msg, ok == true, why)
				if ok then
					rebuild()
				end
			end,
			{
				Size = UDim2.fromOffset(110, 34),
				LayoutOrder = C.order(i),
				BackgroundColor3 = id == st.class and Theme.Color.Green or nil,
			}
		)
	end
	C.label(
		list,
		Loc.t("skill.points", { n = st.points }),
		{
			Size = UDim2.new(1, 0, 0, 28),
			LayoutOrder = 1,
			Font = Theme.font(true),
			TextColor3 = Theme.Color.Amber,
		}
	)
	local cls = cfg.classes[st.class]
	for b, branch in cls.branches do
		local row = C.row(list, Theme.size(50), { LayoutOrder = 1 + b })
		C.label(
			row,
			Loc.t("skill." .. branch.id),
			{ Size = UDim2.new(0.3, 0, 1, 0), LayoutOrder = C.order(1), Font = Theme.font(true) }
		)
		for t = 1, cfg.tiers do
			local node = st.class .. "." .. branch.id .. "." .. t
			local have = st.unlocked[node] == true
			local btn = C.button(
				row,
				have and "●" or tostring(cfg.nodes[node].cost),
				function()
					local ok, why = Net.invoke("SkillUnlock", node)
					status(msg, ok == true, why)
					if ok then
						rebuild()
					end
				end,
				{
					Size = UDim2.fromOffset(44, 34),
					LayoutOrder = C.order(1 + t),
					BackgroundColor3 = have and Theme.Color.Green or nil,
				}
			)
			C.tooltip(btn, function()
				return Loc.t(
					"skill." .. branch.id .. ".d",
					{ pct = math.abs(branch.value * t * (branch.kind == "mult" and 100 or 1)) }
				)
			end)
		end
	end
	C.button(list, Loc.t("skill.respec", { cost = cfg.respecCost }), function()
		local ok, why = Net.invoke("SkillRespec")
		status(msg, ok == true, why)
		if ok then
			rebuild()
		end
	end, { Size = UDim2.fromOffset(220, 34), LayoutOrder = 20 })
end

local function opsTab(content: Frame, rebuild: () -> ())
	local ops = Net.invoke("OpsState") or {}
	local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
	for i, op in ops do
		local row = C.row(list, Theme.size(56), { LayoutOrder = i })
		local title = Loc.t((op.weekly and "ops.weekly" or "ops.daily"))
			.. " · "
			.. Loc.t("ops." .. op.kind, { n = op.n, zone = op.zone and ("zone." .. op.zone) or "" })
		C.label(row, title, { Size = UDim2.new(0.45, 0, 1, 0), LayoutOrder = C.order(1) })
		C.progress(
			row,
			math.clamp(op.progress / op.n, 0, 1),
			Theme.Color.Amber,
			{ Size = UDim2.new(0.25, 0, 0, 10), LayoutOrder = C.order(2) }
		)
		if op.claimed then
			C.label(
				row,
				Loc.t("ops.claimed"),
				{ Size = UDim2.new(0.2, 0, 1, 0), LayoutOrder = C.order(3), TextColor3 = Theme.Color.TextDim }
			)
		elseif op.progress >= op.n then
			C.button(row, Loc.t("ops.claim"), function()
				if Net.invoke("OpClaim", op.id) then
					rebuild()
				end
			end, { Size = UDim2.fromOffset(110, 34), LayoutOrder = C.order(3) })
		else
			C.label(
				row,
				string.format("%d/%d · %d CR", math.floor(op.progress), op.n, op.credits),
				{ Size = UDim2.new(0.2, 0, 1, 0), LayoutOrder = C.order(3), TextColor3 = Theme.Color.TextDim }
			)
		end
	end
end

local function repTab(content: Frame)
	local profile = Net.invoke("ProfileState")
	local rep = Config.get("Reputation")
	local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
	for i, f in rep.factions do
		local pts = profile and profile.reputation[f] or 0
		local rank = profile and ShopLogic.repRank(profile, rep, f) or 0
		local nextT = rep.thresholds[rank + 1]
		local row = C.row(list, Theme.size(50), { LayoutOrder = i })
		C.label(
			row,
			Loc.t("rep." .. f) .. "  " .. Loc.t("rep.rank", { n = rank }),
			{ Size = UDim2.new(0.4, 0, 1, 0), LayoutOrder = C.order(1), Font = Theme.font(true) }
		)
		C.progress(
			row,
			nextT and pts / nextT or 1,
			Theme.Color.Green,
			{ Size = UDim2.new(0.35, 0, 0, 10), LayoutOrder = C.order(2) }
		)
		C.label(
			row,
			nextT and string.format("%d / %d", pts, nextT) or Loc.t("rep.max"),
			{ Size = UDim2.new(0.2, 0, 1, 0), LayoutOrder = C.order(3), TextColor3 = Theme.Color.TextDim }
		)
	end
end

local function achievementsTab(content: Frame)
	local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
	local rows = Net.invoke("AchievementList") or {}
	local done = 0
	for _, a in rows do
		if a.at then
			done += 1
		end
	end
	C.label(
		list,
		Loc.t("ach.progress", { c = done, n = #rows }),
		{
			Size = UDim2.new(1, 0, 0, 28),
			LayoutOrder = 0,
			Font = Theme.font(true),
			TextColor3 = Theme.Color.Amber,
		}
	)
	-- unlocked first, then by completion
	table.sort(rows, function(a, b)
		if (a.at ~= nil) ~= (b.at ~= nil) then
			return a.at ~= nil
		end
		return a.value / a.target > b.value / b.target
	end)
	for i, a in rows do
		local row = C.row(list, Theme.size(48), { LayoutOrder = i })
		C.label(
			row,
			Loc.t("ach." .. a.id),
			{
				Size = UDim2.new(0.3, 0, 1, 0),
				LayoutOrder = C.order(1),
				Font = Theme.font(true),
				TextColor3 = a.at and Theme.Color.Amber or Theme.text(),
			}
		)
		C.label(
			row,
			Loc.t("ach." .. a.id .. ".d"),
			{ Size = UDim2.new(0.38, 0, 1, 0), LayoutOrder = C.order(2), TextColor3 = Theme.Color.TextDim }
		)
		C.progress(
			row,
			a.value / a.target,
			a.at and Theme.Color.Green or Theme.Color.Amber,
			{ Size = UDim2.new(0.18, 0, 0, 10), LayoutOrder = C.order(3) }
		)
		C.label(
			row,
			a.credits .. " CR",
			{ Size = UDim2.new(0.1, 0, 1, 0), LayoutOrder = C.order(4), TextColor3 = Theme.Color.TextDim }
		)
	end
end

local function leaderboardTab(content: Frame, rebuild: () -> (), board: string)
	local cfg = Config.get("Leaderboards")
	local bar = C.row(content, Theme.size(40), { Size = UDim2.new(1, 0, 0, Theme.size(40)) })
	local ids = {}
	for id in cfg.boards do
		table.insert(ids, id)
	end
	table.sort(ids)
	local list = C.list(
		content,
		{ Position = UDim2.fromOffset(0, Theme.size(46)), Size = UDim2.new(1, 0, 1, -Theme.size(46)) }
	)
	local function show(id: string)
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local rows = Net.invoke("LeaderboardList", id) or {}
		if #rows == 0 then
			C.label(list, Loc.t("lb.empty"), { Size = UDim2.new(1, 0, 0, 30) })
		end
		for i, r in rows do
			local row = C.row(list, Theme.size(36), { LayoutOrder = i })
			C.label(
				row,
				string.format("#%d  %s", i, r.name),
				{
					Size = UDim2.new(0.6, 0, 1, 0),
					LayoutOrder = C.order(1),
					TextColor3 = i <= 3 and Theme.Color.Amber or Theme.text(),
				}
			)
			C.label(
				row,
				tostring(r.value),
				{ Size = UDim2.new(0.3, 0, 1, 0), LayoutOrder = C.order(2), Font = Theme.font(true) }
			)
		end
	end
	for i, id in ids do
		C.button(bar, Loc.t(cfg.boards[id].locKey), function()
			show(id)
		end, { Size = UDim2.fromOffset(Theme.size(120), 34), LayoutOrder = C.order(i) })
	end
	show(board)
end

return function(ctx: any)
	local function tab(builder: (Frame, () -> ()) -> ())
		return function(content: Frame)
			local function rebuild()
				for _, c in content:GetChildren() do
					c:Destroy()
				end
				builder(content, rebuild)
			end
			builder(content, rebuild)
		end
	end
	C.tabs(ctx.root, {
		{ label = Loc.t("barracks.skills"), build = tab(skillsTab) },
		{ label = Loc.t("barracks.ops"), build = tab(opsTab) },
		{
			label = Loc.t("barracks.rep"),
			build = function(content: Frame)
				repTab(content)
			end,
		},
		{
			label = Loc.t("barracks.ach"),
			build = function(content: Frame)
				achievementsTab(content)
			end,
		},
		{
			label = Loc.t("barracks.lb"),
			build = tab(function(content, rebuild)
				leaderboardTab(content, rebuild, "kills")
			end),
		},
		{
			label = Loc.t("barracks.loadout"),
			build = function(content: Frame)
				Inventory({ root = content, close = ctx.close })
			end,
		},
	})
end
