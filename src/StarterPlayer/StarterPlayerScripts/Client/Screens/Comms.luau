--!strict
-- Fort communications room (Phase E4): Intel (radio-tier gated, from CommsService), supply beacon request,
-- plus the existing outpost travel list and tactical map (Travel screen tabs).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local Travel = require(script.Parent.Travel)

local REASON =
	{ tier = "comms.needTier", cooldown = "comms.cooldown", full = "store.full", range = "shop.range" }

local function zoneName(id: string?): string
	local z = id and Config.get("Zones")[id]
	return z and Loc.t(z.nameKey) or Loc.t("comms.unknown")
end

local function intelTab(content: Frame)
	local info = Net.invoke("CommsIntel")
	if not info then
		C.label(content, Loc.t("shop.range"), { Size = UDim2.fromScale(1, 0.2) })
		return
	end
	local list = C.list(content, { Size = UDim2.new(1, 0, 1, 0) })
	local order = 0
	local function line(text: string, color: Color3?, bold: boolean?)
		order += 1
		local row = C.row(list, Theme.size(bold and 34 or 30), { LayoutOrder = order })
		C.label(row, text, {
			Size = UDim2.fromScale(1, 1),
			TextColor3 = color or Theme.text(),
			Font = Theme.font(bold == true),
			TextWrapped = true,
		})
	end
	line(Loc.t("comms.tier", { n = info.tier }), Theme.Color.Amber, true)
	-- infected activity per zone
	if info.zones then
		line(Loc.t("comms.activity"), Theme.Color.Amber, true)
		local zones = Config.get("Zones")
		local ids = {}
		for id in zones do
			table.insert(ids, id)
		end
		table.sort(ids)
		for _, id in ids do
			local n = info.zones[id] or 0
			local level = n == 0 and "comms.act.none"
				or n < 8 and "comms.act.low"
				or n < 20 and "comms.act.mid"
				or "comms.act.high"
			line(
				"  " .. zoneName(id) .. ":  " .. Loc.t(level) .. "  (" .. n .. ")",
				n >= 20 and Theme.Color.Red or nil
			)
		end
		line(
			info.event
					and Loc.t(
						"comms.event",
						{ name = Loc.t(info.event.nameKey), zone = zoneName(info.event.zone) }
					)
				or Loc.t("comms.noEvent")
		)
		if info.siege ~= "" then
			line(Loc.t("comms.siege"), Theme.Color.Red, true)
		end
	else
		line(Loc.t("comms.locked", { n = info.intelTier }), Theme.Color.TextDim)
	end
	-- boss tracking
	if info.bosses then
		line(Loc.t("comms.bosses"), Theme.Color.Amber, true)
		if #info.bosses == 0 then
			line("  " .. Loc.t("comms.noBoss"))
		end
		for _, b in info.bosses do
			line(
				"  " .. Loc.t(b.nameKey) .. "  —  " .. zoneName(b.zone) .. "  (" .. b.hp .. "%)",
				Theme.Color.Red
			)
		end
	else
		line(Loc.t("comms.lockedBoss", { n = info.bossTier }), Theme.Color.TextDim)
	end
	-- supply beacon
	order += 1
	local row = C.row(list, Theme.size(48), { LayoutOrder = order })
	if info.dropIn == nil then
		C.label(
			row,
			Loc.t("comms.lockedDrop", { n = info.dropTier }),
			{ Size = UDim2.fromScale(1, 1), TextColor3 = Theme.Color.TextDim }
		)
	else
		local msg = C.label(
			row,
			info.dropIn > 0 and Loc.t("comms.cooldown", { s = info.dropIn }) or Loc.t("comms.dropReady"),
			{ Size = UDim2.new(0.6, 0, 1, 0), LayoutOrder = C.order(1) }
		)
		C.button(row, Loc.t("comms.drop"), function()
			local r = Net.invoke("CommsDrop")
			if r and r.ok then
				msg.Text = Loc.t("comms.dropOk")
				msg.TextColor3 = Theme.Color.Green
			else
				msg.Text = Loc.t(
					REASON[r and r.reason or ""] or "veh.failed",
					{ s = info.dropIn, n = info.dropTier }
				)
				msg.TextColor3 = Theme.Color.Red
			end
		end, { Size = UDim2.fromOffset(Theme.size(180), 36), LayoutOrder = C.order(2) })
	end
end

return function(ctx: any)
	C.tabs(ctx.root, {
		{
			label = Loc.t("comms.title"),
			build = function(content: Frame)
				intelTab(content)
			end,
		},
		{
			label = Loc.t("travel.title"),
			build = function(content: Frame)
				Travel({ root = content, close = ctx.close })
			end,
		},
	})
end
