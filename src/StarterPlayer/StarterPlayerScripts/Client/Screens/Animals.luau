--!strict
-- Phase E71: the animals of the eighteen worlds: which ones are yours, how fast, high and strong they are, a button to
-- call one of yours or to travel to a world whose animal you have not tamed yet (the server checks both).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)

return function(ctx: any)
	local mine = Net.invoke("AnimalBook") or {}
	local cfg = Config.get("Animals")
	local n = 0
	for _, id in cfg.order do
		n += if mine[id] then 1 else 0
	end
	C.heading(ctx.root, Loc.t("animal.title", { n = n, total = #cfg.order }), {
		Size = UDim2.new(1, -110, 0, Theme.size(30)),
	})
	local msg = C.label(ctx.root, Loc.t("animal.how"), {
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
	if Players.LocalPlayer:GetAttribute("Mount") then
		C.button(list, Loc.t("animal.off"), function()
			Net.fire("Mount", false)
			ctx.close()
		end, { Size = UDim2.new(1, -8, 0, Theme.size(40)), LayoutOrder = -1 }).Name =
			"Off"
	end
	for i, id in cfg.order do
		local k, have = cfg.kinds[id], mine[id] == true
		local row = C.panel(list, { Size = UDim2.new(1, -8, 0, Theme.size(58)), LayoutOrder = i })
		row.Name = "Row" .. id
		local name = C.label(
			row,
			(if have then "★ " else "")
				.. Loc.t("animal." .. id)
				.. "   ·   "
				.. Loc.t("animal.home", { n = k.world }),
			{
				Position = UDim2.new(if rtl then 0.2 else 0, 12, 0, 4),
				Size = UDim2.new(0.8, -24, 0, Theme.size(26)),
				Font = Theme.font(true),
			}
		)
		name.TextColor3 = if have then Theme.Color.Amber else Theme.text()
		C.label(row, Loc.t("animal.stats", { speed = k.speed, jump = k.jump, ram = k.ram }), {
			Position = UDim2.new(if rtl then 0.2 else 0, 12, 0, Theme.size(29)),
			Size = UDim2.new(0.8, -24, 0, Theme.size(24)),
			TextColor3 = Theme.Color.TextDim,
		})
		local b = C.button(row, Loc.t(if have then "animal.call" else "explorer.go"), function()
			if have then
				Net.fire("Mount", id)
				ctx.close()
				return
			end
			local ok, why = Net.invoke("WorldTravel", k.world)
			if ok then
				ctx.close()
			else
				local key = why or "cooldown"
				msg.Text = Loc.t(if string.find(key, ".", 1, true) then key else "travel.err." .. key)
				msg.TextColor3 = Theme.Color.Red
			end
		end, {
			AnchorPoint = Vector2.new(if rtl then 0 else 1, 0.5),
			Position = UDim2.new(if rtl then 0 else 1, if rtl then 10 else -10, 0.5, 0),
			Size = UDim2.new(0.17, 0, 0, Theme.size(38)),
		})
		b.Name = "Do"
	end
end
