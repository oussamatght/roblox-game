--!strict
-- Garage: buy vehicles (shop), deploy owned vehicles to a bay, full service, Old Margaret restoration.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local ShopScreen = require(script.Parent.ShopScreen)
local SupplyLogic = require(Shared.Logic.Supplies)
local ItemModels = require(Shared.Models.ItemModels)

local REASON = {
	owned = "shop.owned",
	tier = "shop.tier",
	range = "shop.range",
	busy = "veh.busy",
	stock = "veh.nobay",
	parts = "veh.needparts",
	funds = "notify.insufficient",
	license = "veh.license",
	test = "test.off",
	full = "veh.full",
	crates = "veh.rearm.crates",
}

-- Phase E5 paint tab: one row per owned vehicle, a swatch per paint job (owned ✓, current outlined, price on hover)
local function paintTab(content: Frame, vcfg: any)
	local profile = Net.invoke("ProfileState")
	local paints = Net.invoke("VehiclePaintState") or {}
	local list = C.list(content, { Size = UDim2.new(1, 0, 1, -30) })
	local status = C.label(
		content,
		"",
		{ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 26) }
	)
	local render: () -> ()
	local function choose(id: string, p: any)
		local entry = paints[id]
		local owned = p.price == 0 or (entry and entry.owned[p.id])
		local function apply()
			local res = Net.invoke("VehiclePaint", id, p.id)
			if res and res.ok then
				paints = res.paints or paints
				status.Text, status.TextColor3 =
					Loc.t("paint.applied", { paint = Loc.t(p.nameKey) }), Theme.Color.Green
			else
				status.Text, status.TextColor3 =
					Loc.t(REASON[res and res.reason or ""] or "veh.failed"), Theme.Color.Red
			end
			render()
		end
		if owned then
			apply()
		else
			local price = p.currency == "tokens" and Loc.t("paint.priceTokens", { n = p.price })
				or Loc.t("paint.price", { n = p.price })
			C.confirm(
				content,
				Loc.t("paint.title"),
				Loc.t(
					"paint.confirm",
					{ paint = Loc.t(p.nameKey), veh = Loc.t(vcfg.vehicles[id].nameKey), price = price }
				),
				apply
			)
		end
	end
	render = function()
		for _, ch in list:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		local ids = {}
		for id in vcfg.vehicles do
			if profile and profile.owned.vehicles[id] then
				table.insert(ids, id)
			end
		end
		table.sort(ids)
		if #ids == 0 then
			C.label(list, Loc.t("garage.none"), { Size = UDim2.new(1, 0, 0, 30) })
		end
		for i, id in ids do
			local v = vcfg.vehicles[id]
			local entry = paints[id]
			local row = C.row(list, Theme.size(52), { LayoutOrder = i })
			C.label(row, Loc.t(v.nameKey), {
				Size = UDim2.new(0.24, 0, 1, 0),
				LayoutOrder = C.order(1),
				Font = Theme.font(true),
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextWrapped = false,
			})
			for k, p in vcfg.paints do
				local current = (entry and entry.current or "factory") == p.id
				local owned = p.price == 0 or (entry and entry.owned[p.id]) == true
				local sw = Instance.new("TextButton")
				sw.Name = "Swatch_" .. p.id
				sw.Size = UDim2.fromOffset(Theme.size(38), Theme.size(38))
				sw.LayoutOrder = C.order(1 + k)
				sw.AutoButtonColor = true
				sw.BackgroundColor3 = p.color and Color3.fromRGB(p.color[1], p.color[2], p.color[3])
					or Theme.Color.PanelLight
				sw.Text = owned and (p.color and "✓" or "F") or ""
				sw.TextColor3 = Theme.Color.Text
				sw.TextStrokeTransparency = 0.3
				sw.Font = Theme.font(true)
				sw.TextSize = Theme.size(16)
				sw.Selectable = true
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0, 6)
				corner.Parent = sw
				local stroke = Instance.new("UIStroke")
				stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				stroke.Color, stroke.Thickness =
					current and Theme.Color.Amber or Theme.Color.Black, current and 3 or 1
				stroke.Parent = sw
				sw.Activated:Connect(function()
					choose(id, p)
				end)
				C.tooltip(sw, function()
					local price = p.price == 0 and ""
						or (
							owned and Loc.t("paint.owned")
							or (
								p.currency == "tokens" and Loc.t("paint.priceTokens", { n = p.price })
								or Loc.t("paint.price", { n = p.price })
							)
						)
					return Loc.t(p.nameKey) .. (price ~= "" and ("  ·  " .. price) or "")
				end)
				sw.Parent = row
			end
		end
	end
	render()
end

local function result(status: TextLabel, ok: boolean, reason: string?)
	status.Text = ok and Loc.t("veh.ok") or Loc.t(REASON[reason or ""] or "veh.failed")
	status.TextColor3 = ok and Theme.Color.Green or Theme.Color.Red
end

-- E41 AMMO & FUEL tab: every vehicle supply crate with its picture, what it fills, which vehicles take it, how much
-- one holds, the price and your stock. Buying puts crates in your stock; "Carry" puts one in your hands.
local SUPPLY_REASON = {
	range = "supply.why.range",
	full = "supply.why.full",
	funds = "notify.insufficient",
	none = "supply.carry.none",
	seated = "supply.carry.seated",
	dead = "supply.carry.dead",
}

local function suppliesTab(content: Frame, vcfg: any)
	local sup = Config.get("Supplies")
	local state = Net.invoke("SupplyState") or { have = {}, left = {} }
	C.label(content, Loc.t("supply.intro"), {
		Size = UDim2.new(1, 0, 0, Theme.size(40)),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Theme.Color.Amber,
	})
	local list = C.list(
		content,
		{ Position = UDim2.fromOffset(0, Theme.size(44)), Size = UDim2.new(1, 0, 1, -Theme.size(44) - 30) }
	)
	local status = C.label(content, "", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 26),
	})
	local haveLabels: { [string]: TextLabel } = {}
	local function haveText(id: string): string
		local c = sup.crates[id]
		local n = state.have[id] or 0
		local left = state.left and state.left[id] or c.amount
		return Loc.t("supply.have", { n = n, max = c.stack })
			.. (if n > 0 and left < c.amount then "  " .. Loc.t("supply.opened", { n = left }) else "")
	end
	local function refresh(res: any?)
		state = Net.invoke("SupplyState") or state
		for id, l in haveLabels do
			l.Text = haveText(id)
		end
		if res then
			status.Text = if res.ok
				then Loc.t("veh.ok")
				else Loc.t(SUPPLY_REASON[res.why or ""] or "veh.failed")
			status.TextColor3 = if res.ok then Theme.Color.Green else Theme.Color.Red
		end
	end
	for i, id in sup.order do
		local c = sup.crates[id]
		local kind = sup.kinds[c.kind]
		local names = {}
		for _, vid in SupplyLogic.vehiclesFor(vcfg.vehicles, vcfg.gunnery, c.kind) do
			table.insert(names, Loc.t(vcfg.vehicles[vid].nameKey))
		end
		local row = C.row(list, Theme.size(118), { LayoutOrder = i })
		C.viewport(row, ItemModels.forItem("supply", id), {
			props = { Size = UDim2.fromOffset(Theme.size(96), Theme.size(96)), LayoutOrder = C.order(1) },
		})
		local info =
			C.frame(row, { Size = UDim2.new(1, -Theme.size(96) - 150, 1, -8), LayoutOrder = C.order(2) })
		C.label(info, Loc.t(c.nameKey) .. "  ·  " .. Loc.t(kind.nameKey), {
			Size = UDim2.new(1, 0, 0, 22),
			Font = Theme.font(true),
		})
		C.label(info, Loc.t(c.descKey), {
			Position = UDim2.fromOffset(0, 22),
			Size = UDim2.new(1, 0, 0, 20),
			TextColor3 = Theme.Color.TextDim,
			TextWrapped = true,
		})
		C.label(info, Loc.t("supply.for", { list = table.concat(names, ", ") }), {
			Position = UDim2.fromOffset(0, 44),
			Size = UDim2.new(1, 0, 0, 36),
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		C.label(info, Loc.t("supply.gives", { n = c.amount, unit = kind.unitKey, price = c.price }), {
			Position = UDim2.fromOffset(0, 82),
			Size = UDim2.new(0.55, 0, 0, 20),
			TextColor3 = Theme.Color.Amber,
		})
		haveLabels[id] = C.label(info, haveText(id), {
			Position = UDim2.new(0.55, 0, 0, 82),
			Size = UDim2.new(0.45, 0, 0, 20),
			TextColor3 = Theme.Color.TextDim,
		})
		local btns = C.frame(row, { Size = UDim2.fromOffset(130, Theme.size(96)), LayoutOrder = C.order(3) })
		C.button(btns, Loc.t("supply.buy"), function()
			refresh(Net.invoke("SupplyBuy", id, 1))
		end, { Size = UDim2.new(1, 0, 0, Theme.size(40)) })
		C.button(btns, Loc.t("supply.carry"), function()
			local res = Net.invoke("SupplyCarry", id)
			refresh(res)
			if res and res.ok then
				status.Text, status.TextColor3 = Loc.t("supply.carrying"), Theme.Color.Green
			end
		end, { Position = UDim2.fromOffset(0, Theme.size(48)), Size = UDim2.new(1, 0, 0, Theme.size(40)) })
	end
end

-- TEST FLEET tab: free test drives (only listed when the server enables it, i.e. in Studio by default)
local function testTab(content: Frame, vcfg: any, list: { string }, close: () -> ())
	C.label(content, Loc.t("test.desc"), {
		Size = UDim2.new(1, 0, 0, Theme.size(40)),
		TextColor3 = Theme.Color.Amber,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local body = C.list(
		content,
		{ Position = UDim2.fromOffset(0, Theme.size(44)), Size = UDim2.new(1, 0, 1, -Theme.size(44) - 30) }
	)
	local status = C.label(
		content,
		"",
		{ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 26) }
	)
	for i, id in list do
		local v = vcfg.vehicles[id]
		local row = C.row(body, Theme.size(52), { LayoutOrder = i })
		C.label(
			row,
			Loc.t(v.nameKey),
			{ Size = UDim2.new(0.34, 0, 1, 0), LayoutOrder = C.order(1), Font = Theme.font(true) }
		)
		C.label(
			row,
			Loc.t("test.class." .. v.class)
				.. "  ·  "
				.. string.format(
					"%s %d · %d %s",
					Loc.t("veh.seats"),
					#v.seats,
					v.maxSpeed,
					Loc.t("veh.speed")
				),
			{ Size = UDim2.new(0.38, 0, 1, 0), LayoutOrder = C.order(2), TextColor3 = Theme.Color.TextDim }
		)
		C.button(row, Loc.t("test.drive"), function()
			local ok, reason = Net.invoke("VehicleTestDrive", id)
			result(status, ok == true, reason)
			if ok then
				task.delay(0.4, close)
			end
		end, { Size = UDim2.fromOffset(Theme.size(150), 34), LayoutOrder = C.order(3) })
	end
end

return function(ctx: any)
	local vcfg = Config.get("Vehicles")
	local testList = Net.invoke("VehicleTestFleet")
	local tabs = {
		{
			label = Loc.t("garage.buy"),
			build = function(content: Frame)
				ShopScreen({ root = content, args = "Garage", close = ctx.close })
			end,
		},
		{
			label = Loc.t("garage.supplies"),
			build = function(content: Frame)
				suppliesTab(content, vcfg)
			end,
		},
		{
			label = Loc.t("garage.pool"),
			build = function(content: Frame)
				local profile = Net.invoke("ProfileState")
				local list = C.list(content, { Size = UDim2.new(1, 0, 1, -30) })
				local status = C.label(content, "", {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(1, 0, 0, 26),
				})
				local i = 0
				for id, v in vcfg.vehicles do
					if profile and profile.owned.vehicles[id] then
						i += 1
						local row = C.row(list, Theme.size(52), { LayoutOrder = i })
						C.label(row, Loc.t(v.nameKey), {
							Size = UDim2.new(0.4, 0, 1, 0),
							LayoutOrder = C.order(1),
							Font = Theme.font(true),
						})
						C.label(
							row,
							string.format(
								"%s %d · %d %s",
								Loc.t("veh.seats"),
								#v.seats,
								v.maxSpeed,
								Loc.t("veh.speed")
							),
							{
								Size = UDim2.new(0.3, 0, 1, 0),
								LayoutOrder = C.order(2),
								TextColor3 = Theme.Color.TextDim,
							}
						)
						C.button(row, Loc.t("garage.deploy"), function()
							local ok, reason = Net.invoke("VehicleSpawn", id)
							result(status, ok == true, reason)
							if ok then
								ctx.close()
							end
						end, { Size = UDim2.fromOffset(120, 34), LayoutOrder = C.order(3) })
					end
				end
				if i == 0 then
					C.label(list, Loc.t("garage.none"), { Size = UDim2.new(1, 0, 0, 30) })
				end
			end,
		},
		{
			label = Loc.t("garage.paint"),
			build = function(content: Frame)
				paintTab(content, vcfg)
			end,
		},
		{
			label = Loc.t("garage.service"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.new(1, 0, 1, -30) })
				local status = C.label(content, "", {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(1, 0, 0, 26),
				})
				-- E41: with crates on, fuel and ammo are not sold here (Ammo & Fuel tab); the service is repairs
				local whats = if Config.get("Supplies").carry.serviceRearm
					then { "garage", "rearm", "refuel", "resupply", "repair" }
					else { "garage", "repair" }
				for i, what in whats do
					local row = C.row(list, Theme.size(48), { LayoutOrder = i })
					C.label(
						row,
						Loc.t("veh.svc." .. what),
						{ Size = UDim2.new(0.65, 0, 1, 0), LayoutOrder = C.order(1) }
					)
					C.button(row, Loc.t("common.ok"), function()
						local ok, reason = Net.invoke("VehicleService", what)
						result(status, ok == true, reason)
					end, { Size = UDim2.fromOffset(120, 34), LayoutOrder = C.order(2) })
				end
			end,
		},
		{
			label = Loc.t("garage.restore"),
			build = function(content: Frame)
				local profile = Net.invoke("ProfileState")
				local r = vcfg.restore.MARGARET
				local found = 0
				for _, pid in r.partIds do
					if profile and profile.story.collected[pid] then
						found += 1
					end
				end
				C.heading(content, Loc.t("veh.MARGARET"))
				C.label(
					content,
					Loc.t(
						"garage.restore.d",
						{ found = found, need = r.parts, scrap = r.scrap, tokens = r.tokens }
					),
					{
						Position = UDim2.fromOffset(0, 40),
						Size = UDim2.new(1, 0, 0, 80),
						TextWrapped = true,
						TextYAlignment = Enum.TextYAlignment.Top,
					}
				)
				local status = C.label(
					content,
					"",
					{ Position = UDim2.fromOffset(0, 170), Size = UDim2.new(1, 0, 0, 26) }
				)
				if profile and profile.owned.vehicles.MARGARET then
					status.Text = Loc.t("shop.owned")
				else
					C.button(content, Loc.t("garage.restorebtn"), function()
						local ok, reason = Net.invoke("VehicleRestore", "MARGARET")
						result(status, ok == true, reason)
					end, { Position = UDim2.fromOffset(0, 126), Size = UDim2.fromOffset(200, 38) })
				end
			end,
		},
	}
	if testList and #testList > 0 then
		table.insert(tabs, {
			label = Loc.t("test.title"),
			build = function(content: Frame)
				testTab(content, vcfg, testList, ctx.close)
			end,
		})
	end
	C.tabs(ctx.root, tabs)
end
