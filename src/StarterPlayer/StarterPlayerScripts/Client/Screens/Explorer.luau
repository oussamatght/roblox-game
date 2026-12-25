--!strict
-- Phase E70: the Explorer's Book: one row per world with the eight stamps of its second land. Tapping a stamp says how to
-- get it; "Go" travels to the world (the server checks it like the Worlds screen).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Explorer)

return function(ctx: any)
	local book = Net.invoke("ExplorerBook") or {}
	local cfg = Config.get("Explorer")
	local sites = Config.get("Frontiers").sites
	local got = 0
	for _, s in sites do
		got += Logic.count(cfg, book[s.id] or {})
	end
	C.heading(ctx.root, Loc.t("explorer.title", { n = got, total = #sites * #cfg.stamps }), {
		Size = UDim2.new(1, -110, 0, Theme.size(30)),
	})
	local msg = C.label(ctx.root, Loc.t("explorer.hint", { credits = cfg.page.credits }), {
		Position = UDim2.fromOffset(0, Theme.size(32)),
		Size = UDim2.new(1, 0, 0, Theme.size(40)),
		TextWrapped = true,
		TextColor3 = Theme.Color.TextDim,
	})
	local top = Theme.size(76)
	local list = C.list(ctx.root, {
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -top),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	})
	local rtl = Loc.isRtl()
	for _, s in sites do
		local mine = book[s.id] or {}
		local n = Logic.count(cfg, mine)
		local full = n == #cfg.stamps
		local row = C.panel(list, { Size = UDim2.new(1, -8, 0, Theme.size(92)), LayoutOrder = s.world })
		row.Name = "Page" .. s.world
		local title = C.label(
			row,
			string.format(
				"%02d  %s   %s",
				s.world,
				Loc.t("frontier." .. s.art),
				if full then "★ " .. Loc.t("explorer.full") else n .. " / " .. #cfg.stamps
			),
			{
				Position = UDim2.new(if rtl then 0.12 else 0, 12, 0, 4),
				Size = UDim2.new(0.88, -24, 0, Theme.size(28)),
				Font = Theme.font(true),
			}
		)
		title.TextColor3 = if full then Theme.Color.Amber else Theme.text()
		local go = C.button(row, Loc.t("explorer.go"), function()
			local ok, why = Net.invoke("WorldTravel", s.world)
			if ok then
				ctx.close()
			else
				local key = why or "cooldown"
				msg.Text = Loc.t(if string.find(key, ".", 1, true) then key else "travel.err." .. key)
				msg.TextColor3 = Theme.Color.Red
			end
		end, {
			AnchorPoint = Vector2.new(if rtl then 0 else 1, 0),
			Position = UDim2.new(if rtl then 0 else 1, if rtl then 10 else -10, 0, 5),
			Size = UDim2.new(0.1, 0, 0, Theme.size(28)),
		})
		go.Name = "Go"
		for i, kind in cfg.stamps do
			local have = mine[kind] == true
			local col = if rtl then #cfg.stamps - i else i - 1
			local b = C.button(row, (if have then "✔ " else "") .. Loc.t("stamp." .. kind), function()
				msg.Text = Loc.t("stamp." .. kind)
					.. ": "
					.. Loc.t(if have then "explorer.done" else "stamp." .. kind .. ".d")
				msg.TextColor3 = if have then Theme.Color.Green else Theme.Color.Amber
			end, {
				Position = UDim2.new(col / #cfg.stamps, 8, 0, Theme.size(40)),
				Size = UDim2.new(1 / #cfg.stamps, -12, 0, Theme.size(42)),
				TextWrapped = true,
				TextSize = Theme.size(13),
			})
			b.Name = "Stamp_" .. kind
			b.TextColor3 = if have then Theme.Color.Green else Theme.Color.TextDim
		end
	end
end
