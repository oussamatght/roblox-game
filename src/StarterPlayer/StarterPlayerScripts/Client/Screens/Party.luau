--!strict
-- Phase E33 multiplayer lobby (main menu "Squad up", Pause > Party).
-- No party: three mode cards, DUO (2) / SQUAD (4) / ELITE SQUAD (6). In a party: the slots of the mode (avatar,
-- name, leader, ready, reconnecting; Kick for the leader), "Waiting for a player" slots, and the actions: Ready,
-- Invite friends (Roblox invite), Invite players in this server, Find players / Cancel, Change mode, Start (leader,
-- everyone ready; a team smaller than the mode may start), Leave. Status: countdown, searching time, the world the
-- squad will launch into. All intent: PartyService checks every step.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)

local function controllers(): any
	return require(script.Parent.Parent.ControllerRegistry)
end

return function(ctx: any)
	local R = controllers()
	local pc, hud = R.PartyController, R.HUDController
	local pcfg = Config.get("Party")
	local me = Players.LocalPlayer
	local root: Frame = ctx.root
	local thumbs: { [number]: string } = {}
	local queuedAt: number? = nil

	local function say(ok: any, why: any)
		if not ok and why then
			hud.toast(Loc.t("party.err." .. tostring(why)), Theme.Color.Red)
		end
	end
	local function call(name: string, ...: any)
		local args = table.pack(...)
		task.spawn(function()
			local ok, why = Net.invoke(name, table.unpack(args, 1, args.n))
			say(ok, why)
		end)
	end

	local body = C.frame(root, { Size = UDim2.fromScale(1, 1) })
	local render: () -> ()

	local function clear()
		for _, ch in body:GetChildren() do
			ch:Destroy()
		end
	end

	-- avatar headshots come from Roblox (real thumbnails of the players, no asset ids invented)
	local function headshot(parent: Instance, userId: number, size: number)
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromOffset(size, size)
		img.BackgroundColor3 = Theme.Color.Black
		img.BackgroundTransparency = 0.3
		img.BorderSizePixel = 0
		img.LayoutOrder = 1
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = img
		img.Parent = parent
		if thumbs[userId] then
			img.Image = thumbs[userId]
		else
			task.spawn(function()
				local ok, url = pcall(
					Players.GetUserThumbnailAsync,
					Players,
					userId,
					Enum.ThumbnailType.HeadShot,
					Enum.ThumbnailSize.Size100x100
				)
				if ok and img.Parent then
					thumbs[userId] = url
					img.Image = url
				end
			end)
		end
	end

	local function modeCards()
		C.heading(body, Loc.t("party.choose"), { Size = UDim2.new(1, 0, 0, Theme.size(34)) })
		C.label(body, Loc.t("party.choose.d"), {
			Position = UDim2.fromOffset(0, Theme.size(36)),
			Size = UDim2.new(1, 0, 0, Theme.size(24)),
			TextColor3 = Theme.Color.TextDim,
		})
		local row = C.frame(body, {
			Position = UDim2.fromOffset(0, Theme.size(70)),
			Size = UDim2.new(1, 0, 1, -Theme.size(70)),
		})
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.Padding = UDim.new(0, 12)
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = row
		for i, mode in pcfg.order do
			local m = pcfg.modes[mode]
			local card = C.panel(row, { Size = UDim2.new(1 / #pcfg.order, -12, 1, -8), LayoutOrder = i })
			card.Name = "Mode_" .. mode
			C.heading(card, Loc.t(m.nameKey), {
				Position = UDim2.fromOffset(12, 10),
				Size = UDim2.new(1, -24, 0, Theme.size(30)),
				TextColor3 = Theme.Color.Amber,
			})
			-- one figure per slot
			local slots = C.frame(card, {
				Position = UDim2.new(0, 12, 0, Theme.size(48)),
				Size = UDim2.new(1, -24, 0, Theme.size(40)),
			})
			local sl = Instance.new("UIListLayout")
			sl.FillDirection = Enum.FillDirection.Horizontal
			sl.Padding = UDim.new(0, 4)
			sl.Parent = slots
			for _ = 1, m.size do
				C.label(slots, "●", {
					Size = UDim2.fromOffset(Theme.size(22), Theme.size(36)),
					TextColor3 = Theme.Color.Amber,
					TextSize = Theme.size(22),
				})
			end
			C.label(card, Loc.t(m.descKey), {
				Position = UDim2.new(0, 12, 0, Theme.size(94)),
				Size = UDim2.new(1, -24, 1, -Theme.size(160)),
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextColor3 = Theme.Color.TextDim,
			})
			local b = C.button(card, Loc.t("party.create", { n = m.size }), function()
				call("PartyCreate", mode)
			end, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -12),
				Size = UDim2.new(1, -24, 0, Theme.size(44)),
				BackgroundColor3 = Theme.Color.Amber:Lerp(Theme.Color.PanelLight, 0.35),
			})
			b.Name = "Create_" .. mode
		end
		C.focusFirst(row)
	end

	local function lobby(st: any)
		local leader = st.leader == me.UserId
		local mine = nil
		for _, m in st.members do
			if m.id == me.UserId then
				mine = m
			end
		end
		local mcfg = pcfg.modes[st.mode]
		-- header: mode, count, status
		local status = Loc.t("party.waiting")
		if st.countdownAt then
			status = Loc.t("party.countdown", { n = st.countdownLeft or "" })
		elseif st.queued then
			queuedAt = queuedAt or os.clock()
			local s = math.floor(os.clock() - queuedAt)
			status = Loc.t("party.searching", { t = string.format("%d:%02d", s // 60, s % 60) })
		else
			queuedAt = nil
		end
		C.heading(body, Loc.t(mcfg.nameKey) .. "   " .. #st.members .. " / " .. st.size, {
			Size = UDim2.new(0.6, 0, 0, Theme.size(34)),
			TextColor3 = Theme.Color.Amber,
		})
		local statusLabel = C.label(body, status, {
			Position = UDim2.new(0.6, 0, 0, 0),
			Size = UDim2.new(0.4, 0, 0, Theme.size(34)),
			TextXAlignment = if Loc.isRtl() then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
			TextColor3 = if st.countdownAt then Theme.Color.Green else Theme.Color.TextDim,
		})
		statusLabel.Name = "Status"
		-- slots grid
		local grid = C.frame(body, {
			Position = UDim2.fromOffset(0, Theme.size(40)),
			Size = UDim2.new(1, 0, 0.62, -Theme.size(40)),
		})
		local gl = Instance.new("UIGridLayout")
		local cols = if st.size <= 2 then 2 else 3
		local rows = math.ceil(st.size / cols)
		gl.CellSize = UDim2.new(1 / cols, -8, 1 / rows, -8)
		gl.CellPadding = UDim2.fromOffset(8, 8)
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.Parent = grid
		for i = 1, st.size do
			local m = st.members[i]
			local cell = C.panel(grid, { LayoutOrder = i })
			cell.Name = "Slot" .. i
			local inner =
				C.frame(cell, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 1, -16) })
			local il = Instance.new("UIListLayout")
			il.FillDirection = Enum.FillDirection.Horizontal
			il.VerticalAlignment = Enum.VerticalAlignment.Center
			il.Padding = UDim.new(0, 10)
			il.SortOrder = Enum.SortOrder.LayoutOrder
			il.Parent = inner
			if m then
				headshot(inner, m.id, Theme.size(48))
				local info =
					C.frame(inner, { Size = UDim2.new(1, -Theme.size(60) - 90, 1, 0), LayoutOrder = 2 })
				C.label(info, (if m.leader then "★ " else "") .. m.name, {
					Size = UDim2.new(1, 0, 0.5, 0),
					Font = Theme.font(true),
					TextColor3 = if m.leader then Theme.Color.Amber else Theme.text(),
					TextTruncate = Enum.TextTruncate.AtEnd,
				})
				local state = if not m.online
					then Loc.t("party.reconnecting")
					elseif m.ready then Loc.t("party.ready")
					else Loc.t("party.notready")
				C.label(info, state, {
					Position = UDim2.fromScale(0, 0.5),
					Size = UDim2.new(1, 0, 0.5, 0),
					TextColor3 = if not m.online
						then Theme.Color.TextDim
						elseif m.ready then Theme.Color.Green
						else Theme.Color.Red,
				})
				if leader and m.id ~= me.UserId then
					C.button(inner, Loc.t("party.kick"), function()
						call("PartyKick", m.id)
					end, {
						Size = UDim2.fromOffset(80, Theme.size(32)),
						LayoutOrder = 3,
						BackgroundColor3 = Theme.Color.Red,
					})
				end
			else
				C.label(inner, Loc.t("party.empty"), {
					Size = UDim2.new(1, 0, 1, 0),
					TextColor3 = Theme.Color.TextDim,
					TextXAlignment = Enum.TextXAlignment.Center,
				})
			end
		end
		-- actions
		local bar = C.frame(body, {
			Position = UDim2.new(0, 0, 0.62, 6),
			Size = UDim2.new(1, 0, 0.38, -6),
		})
		local bl = Instance.new("UIGridLayout")
		bl.CellSize = UDim2.new(0.25, -8, 0, Theme.size(42))
		bl.CellPadding = UDim2.fromOffset(8, 8)
		bl.SortOrder = Enum.SortOrder.LayoutOrder
		bl.Parent = bar
		local n = 0
		local function action(key: string, fn: () -> (), color: Color3?, name: string)
			n += 1
			local b = C.button(bar, Loc.t(key), fn, { LayoutOrder = n, BackgroundColor3 = color })
			b.Name = name
			return b
		end
		local ready = mine and mine.ready
		action(if ready then "party.unready" else "party.readyup", function()
			call("PartyReady", not ready)
		end, if ready then nil else Theme.Color.Green, "Ready")
		if leader then
			action("party.start", function()
				call("PartyStart")
			end, Theme.Color.Amber, "Start")
		end
		action("party.inviteFriends", function()
			pc.inviteFriends()
		end, nil, "InviteFriends")
		if leader then
			action(if st.queued then "party.cancelSearch" else "party.find", function()
				call("PartyQueue", not st.queued)
			end, nil, "Find")
		end
		-- players in this server who are not in the party yet
		for _, p in Players:GetPlayers() do
			local inParty = false
			for _, m in st.members do
				if m.id == p.UserId then
					inParty = true
				end
			end
			if not inParty and #st.members < st.size then
				action("party.invitePlayer", function()
					call("PartyInvite", p.UserId)
				end, nil, "Invite_" .. p.UserId).Text =
					Loc.t("party.invitePlayer", { name = p.DisplayName })
			end
		end
		if leader then
			for _, mode in pcfg.order do
				if mode ~= st.mode then
					action("party.switch", function()
						call("PartySetMode", mode)
					end, nil, "Switch_" .. mode).Text =
						Loc.t("party.switch", { mode = Loc.t(pcfg.modes[mode].nameKey) })
				end
			end
		end
		action("party.leave", function()
			call("PartyLeave")
		end, Theme.Color.Red, "Leave")
		C.focusFirst(bar)
	end

	render = function()
		clear()
		local st = pc.state
		if st then
			lobby(st)
		else
			modeCards()
		end
	end
	render()
	local conn = pc.Changed:Connect(function()
		if root.Parent then
			render()
		end
	end)
	-- live countdown / search timer
	task.spawn(function()
		while root.Parent do
			task.wait(1)
			local st = pc.state
			local label = body:FindFirstChild("Status", true) :: TextLabel?
			if st and label then
				if st.countdownAt then
					label.Text = Loc.t("party.countdown", { n = st.countdownLeft or "" })
				elseif st.queued and queuedAt then
					local s = math.floor(os.clock() - queuedAt)
					label.Text = Loc.t("party.searching", { t = string.format("%d:%02d", s // 60, s % 60) })
				end
			end
		end
		conn:Disconnect()
	end)
end
