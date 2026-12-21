--!strict
-- Roadside parking terminal (Phase E5): call one of your road vehicles (Config `parking = true`) to a free bay of this
-- lot. Same server path as the Garage deploy (VehicleService "VehicleSpawn"), which checks ownership, the lot range
-- and a free bay, and recycles your previous vehicle if nobody is inside it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)

local REASON = {
	owned = "shop.owned",
	range = "parking.range",
	busy = "veh.busy",
	stock = "parking.full",
	tier = "shop.tier",
}

return function(ctx: any)
	local vcfg = Config.get("Vehicles")
	local profile = Net.invoke("ProfileState")
	C.heading(ctx.root, Loc.t("parking.title"), { Size = UDim2.new(1, -110, 0, 34) })
	C.label(ctx.root, Loc.t("parking.desc"), {
		Position = UDim2.fromOffset(0, 38),
		Size = UDim2.new(1, 0, 0, Theme.size(44)),
		TextColor3 = Theme.Color.TextDim,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local top = 38 + Theme.size(48)
	local list =
		C.list(ctx.root, { Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 1, -top - 30) })
	local status = C.label(
		ctx.root,
		"",
		{ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 26) }
	)
	local ids = {}
	for id, v in vcfg.vehicles do
		if v.parking then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		return vcfg.vehicles[a].price < vcfg.vehicles[b].price
	end)
	for i, id in ids do
		local v = vcfg.vehicles[id]
		local owned = profile and profile.owned.vehicles[id] == true
		local row = C.row(list, Theme.size(52), { LayoutOrder = i })
		C.label(row, Loc.t(v.nameKey), {
			Size = UDim2.new(0.32, 0, 1, 0),
			LayoutOrder = C.order(1),
			Font = Theme.font(true),
			TextColor3 = owned and Theme.text() or Theme.Color.TextDim,
		})
		C.label(
			row,
			string.format(
				"%s %d · %d %s%s",
				Loc.t("veh.seats"),
				#v.seats,
				v.maxSpeed,
				Loc.t("veh.speed"),
				v.trunk and ("  ·  " .. Loc.t("trunk.slots", { n = v.trunk })) or ""
			),
			{ Size = UDim2.new(0.38, 0, 1, 0), LayoutOrder = C.order(2), TextColor3 = Theme.Color.TextDim }
		)
		if owned then
			C.button(row, Loc.t("parking.call"), function()
				local ok, reason = Net.invoke("VehicleSpawn", id)
				status.Text = ok and Loc.t("parking.called", { veh = Loc.t(v.nameKey) })
					or Loc.t(REASON[reason or ""] or "veh.failed")
				status.TextColor3 = ok and Theme.Color.Green or Theme.Color.Red
				if ok then
					task.delay(0.8, ctx.close)
				end
			end, { Size = UDim2.fromOffset(Theme.size(150), 34), LayoutOrder = C.order(3) })
		else
			C.label(
				row,
				Loc.t("parking.buyAtGarage"),
				{ Size = UDim2.new(0.26, 0, 1, 0), LayoutOrder = C.order(3), TextColor3 = Theme.Color.Amber }
			)
		end
	end
end
