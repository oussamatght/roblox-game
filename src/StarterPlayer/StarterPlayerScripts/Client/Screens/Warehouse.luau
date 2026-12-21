--!strict
-- Fort warehouse (Phase E3): Backpack (this session) <-> Warehouse (saved). Two columns of item rows with a 3D icon,
-- count and move buttons (1 / all). Capacity bar shows used slots. Moves are validated by StorageService.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local ItemModels = require(Shared.Models.ItemModels)
local MarketLogic = require(Shared.Logic.Market)

local REASON = {
	slots = "store.slots",
	full = "store.full",
	none = "give.none",
	range = "shop.range",
	owner = "trunk.notYours",
}

-- Phase E5: the same two-column screen serves a vehicle trunk when opened with args = { trunk = vehicleUid }
local function vehicleModel(uid: number): Model?
	local f = Workspace:FindFirstChild("Vehicles")
	for _, m in f and f:GetChildren() or {} do
		if m:IsA("Model") and m:GetAttribute("VehicleUid") == uid then
			return m
		end
	end
	return nil
end

return function(ctx: any)
	local trunkUid: number? = typeof(ctx.args) == "table" and ctx.args.trunk or nil
	local st = if trunkUid then Net.invoke("VehicleTrunkState", trunkUid) else Net.invoke("StorageState")
	if not st then
		C.label(ctx.root, Loc.t("shop.range"), { Size = UDim2.fromScale(1, 0.2) })
		return
	end
	local items = Config.get("Items")
	local market = Config.get("Market")
	local trader = market.traders.Warehouse
	-- capacity rules: the warehouse uses Market.storage, a trunk sends its own slots/stack multiplier
	local rules = if trunkUid then { storage = { slots = st.slots, stackMult = st.stackMult } } else market

	-- header: keeper portrait (or the vehicle) + line + capacity
	local HEADER = 96
	local header = C.frame(ctx.root, { Size = UDim2.new(1, -110, 0, HEADER) })
	if trunkUid then
		local live = vehicleModel(trunkUid)
		C.viewport(
			header,
			live and live:Clone() or nil,
			{ yaw = math.rad(210), zoom = 1.05, props = { Size = UDim2.fromOffset(HEADER, HEADER) } }
		)
	else
		local npc: Instance? = Workspace:FindFirstChild("World")
		for _, name in { "ZoneA", "Traders", "Npc_Trader_Warehouse" } do
			npc = npc and npc:FindFirstChild(name)
		end
		local portrait: Model? = npc and (npc :: Model):Clone() or nil
		local head = portrait and portrait:FindFirstChild("Head") :: BasePart?
		C.viewport(header, portrait, {
			focus = head and head.Position - Vector3.new(0, 0.7, 0),
			camOffset = head and (head.CFrame - head.Position) * CFrame.new(1.4, 0.5, -6.2),
			fov = 30,
			props = { Size = UDim2.fromOffset(HEADER, HEADER) },
		})
	end
	C.label(
		header,
		if trunkUid then Loc.t(st.nameKey) .. "  ·  " .. Loc.t("trunk.title") else Loc.t(trader.nameKey),
		{
			Position = UDim2.fromOffset(HEADER + 12, 2),
			Size = UDim2.new(0.4, 0, 0, Theme.size(28)),
			Font = Theme.font(true),
			TextSize = Theme.size(20),
			TextColor3 = Theme.Color.Amber,
		}
	)
	local line = MarketLogic.line(market, "Warehouse", "greet", math.floor(os.clock() * 1000))
	local greeting = if trunkUid
		then Loc.t("trunk.hint")
		elseif line then "“" .. Loc.t(line) .. "”"
		else ""
	local status = C.label(header, greeting, {
		Position = UDim2.fromOffset(HEADER + 12, Theme.size(32)),
		Size = UDim2.new(1, -(HEADER + 12), 0, Theme.size(24)),
		TextColor3 = Theme.Color.TextDim,
		TextSize = Theme.size(16),
	})
	local capLabel = C.label(header, "", {
		Position = UDim2.new(0, HEADER + 12, 1, -Theme.size(40)),
		Size = UDim2.new(0.5, 0, 0, Theme.size(20)),
		TextSize = Theme.size(15),
	})
	local capBar = C.progress(
		header,
		0,
		Theme.Color.Amber,
		{ Position = UDim2.new(0, HEADER + 12, 1, -14), Size = UDim2.new(0.5, 0, 0, 8) }
	)

	local TOP = HEADER + 12
	local cols = {}
	for i, key in { "store.backpack", if trunkUid then "trunk.title" else "store.warehouse" } do
		local col = C.panel(ctx.root, {
			Position = UDim2.new((i - 1) * 0.5, i == 1 and 0 or 6, 0, TOP),
			Size = UDim2.new(0.5, -6, 1, -TOP),
			BackgroundColor3 = Theme.Color.Bg,
		})
		C.heading(col, Loc.t(key), { Position = UDim2.fromOffset(12, 6), TextSize = Theme.size(18) })
		cols[i] = C.list(
			col,
			{ Position = UDim2.fromOffset(8, Theme.size(42)), Size = UDim2.new(1, -16, 1, -Theme.size(50)) }
		)
	end

	local render: () -> ()
	local function move(dir: string, id: string, n: number)
		local res = if trunkUid
			then Net.invoke("VehicleTrunkMove", trunkUid, dir, id, n)
			else Net.invoke("StorageMove", dir, id, n)
		if res then
			if res.state then
				st = res.state
			end
			status.Text = res.ok
					and Loc.t(
						dir == "in" and "store.stored" or "store.taken",
						{ n = n, item = Loc.t(items[id].nameKey) }
					)
				or Loc.t(REASON[res.reason or ""] or "shop.range")
			status.TextColor3 = res.ok and Theme.Color.Green or Theme.Color.Red
		end
		render()
	end

	local function rows(list: ScrollingFrame, src: { [string]: number }, dir: string)
		for _, ch in list:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		local ids = {}
		for id, n in src do
			if n > 0 and items[id] then
				table.insert(ids, id)
			end
		end
		table.sort(ids, function(a, b)
			return Loc.t(items[a].nameKey) < Loc.t(items[b].nameKey)
		end)
		if #ids == 0 then
			C.label(
				list,
				Loc.t(dir == "in" and "inv.noItems" or "store.empty"),
				{ Size = UDim2.new(1, 0, 0, 40), TextColor3 = Theme.Color.TextDim }
			)
		end
		for i, id in ids do
			local it, n = items[id], src[id]
			local row = C.row(list, Theme.size(58), { LayoutOrder = i })
			C.viewport(row, ItemModels.forItem("item", id), {
				zoom = 1.2,
				props = {
					Size = UDim2.fromOffset(Theme.size(48), Theme.size(48)),
					LayoutOrder = C.order(1),
				},
			})
			local cap = dir == "in" and it.stack or MarketLogic.storageCap(rules, it)
			C.label(row, Loc.t(it.nameKey), {
				Size = UDim2.new(0.28, 0, 1, 0),
				LayoutOrder = C.order(2),
				Font = Theme.font(true),
				TextSize = Theme.size(16),
				TextWrapped = false,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			C.label(row, string.format("%d / %d", n, cap), {
				Size = UDim2.new(0.13, 0, 1, 0),
				LayoutOrder = C.order(3),
				TextColor3 = Theme.Color.TextDim,
			})
			local arrow = dir == "in" and "→" or "←"
			C.button(row, arrow .. " 1", function()
				move(dir, id, 1)
			end, { Size = UDim2.fromOffset(Theme.size(64), 34), LayoutOrder = C.order(4) })
			if n > 1 then
				C.button(row, arrow .. " " .. Loc.t("store.all"), function()
					move(dir, id, math.min(n, 50))
				end, { Size = UDim2.fromOffset(Theme.size(84), 34), LayoutOrder = C.order(5) })
			end
		end
	end

	render = function()
		rows(cols[1], st.backpack, "in")
		rows(cols[2], st.storage, "out")
		local used = 0
		for _, n in st.storage do
			if n > 0 then
				used += 1
			end
		end
		capLabel.Text = Loc.t("store.capacity", { used = used, slots = st.slots })
		local fill = capBar:FindFirstChild("Fill") :: Frame?
		if fill then
			fill.Size = UDim2.fromScale(math.clamp(used / math.max(1, st.slots), 0, 1), 1)
			fill.BackgroundColor3 = used >= st.slots and Theme.Color.Red or Theme.Color.Amber
		end
	end
	render()
end
