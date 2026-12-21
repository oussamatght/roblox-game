--!strict
-- Trader screen (Phase E3 redesign) used by Armory / Medical / Garage / Workshop / MessHall / Trader / Outfitter.
--   header : live 3D portrait of the shop's trader NPC, name + title, typed-out dialogue line, wallet chips
--   filters: category chips (+ Buy / Sell at traders that buy back)
--   grid   : cards with 3D previews (weapon prefabs, procedural item/gear models), price, state colour
--   detail : big spinning preview, description/stats, requirement, price and the action (buy / equip / wear / sell)
-- Everything is display only: catalog, purchase, sale and equip are validated on the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local ItemModels = require(Shared.Models.ItemModels)
local MarketLogic = require(Shared.Logic.Market)
local Voice = require(Shared.UI.Voice)
local StatBars = require(Shared.UI.StatBars)
local WeaponStats = require(Shared.Logic.WeaponStats)
local Stats = require(Shared.Logic.Stats)
local Players = game:GetService("Players")

local SHOP_FOR_INTERACT = {
	Armory = "Armory",
	Medical = "Medical",
	Garage = "Garage",
	Workshop = "Workshop",
	MessHall = "MessHall",
	Trader = "Trader",
	Outfitter = "Outfitter",
}
local REASON = {
	owned = "shop.owned",
	level = "shop.level",
	world = "shop.world",
	rep = "shop.rep",
	tier = "shop.tier",
	stock = "shop.stock",
	range = "shop.range",
	materials = "shop.materials",
	none = "give.none",
	worthless = "shop.worthless",
}
local FUNDS = { credits = "shop.noCredits", scrap = "shop.noScrap", tokens = "shop.noTokens" }
local GLYPH = { credits = "$", scrap = "⚙", tokens = "◆" }
local CAT_ORDER = { "weapon", "attachment", "ammo", "item", "craft", "meal", "vehicle", "cosmetic" }
local WEAPON_CLASSES = { "pistol", "assault", "smg", "shotgun", "sniper", "lmg", "special", "melee" }

local function reasonText(o: any): string
	if o.reason == "funds" then
		return Loc.t(FUNDS[o.currency] or "shop.funds")
	end
	return Loc.t(REASON[o.reason or ""] or "shop.locked")
end

local function priceText(currency: string, price: number): string
	return (GLYPH[currency] or "") .. tostring(price)
end

local function weaponSlot(w: any): string
	return w.category == "melee" and "melee" or (w.category == "pistol" and "secondary" or "primary")
end

-- 3D model for an offer (nil = glyph fallback)
local function previewModel(o: any): Model?
	if o.kind == "weapon" then
		local folder = ReplicatedStorage:FindFirstChild("Prefabs")
		local pf = folder and folder:FindFirstChild("Weapons") and folder.Weapons:FindFirstChild(o.id)
		return pf and (pf :: Model):Clone() or nil
	elseif o.kind == "cosmetic" then
		return ItemModels.forItem("cosmetic", o.id, Config.get("Market").cosmetics[o.id])
	elseif o.kind == "craft" then
		local r = Config.get("Shops").recipes[o.id]
		local g = r and r.gives
		if g and g.kind == "item" then
			return ItemModels.forItem("item", g.id)
		end
		return ItemModels.forItem(g and g.kind == "ammo" and "ammo" or "attachment", "craft")
	elseif o.kind == "item" or o.kind == "sell" then
		return ItemModels.forItem("item", o.id)
	end
	return ItemModels.forItem(o.kind, o.id)
end

local function describe(o: any): { string }
	local out = {}
	if o.kind == "weapon" then
		local w = Config.get("Weapons")[o.id]
		table.insert(out, Loc.t("inv.slot." .. weaponSlot(w)) .. "  •  " .. tostring(w.rarity or ""))
		table.insert(
			out,
			Loc.t("shop.stats", {
				dmg = w.damage * (w.pellets or 1),
				rpm = w.rpm or 0,
				mag = w.mag or 0,
				range = w.range or 0,
			})
		)
		local ak = WeaponStats.ammoKey(w, Config.get("Ammo"))
		if ak then
			table.insert(out, Loc.t("weapon.uses", { ammo = Loc.t(ak) }))
		end
	elseif o.kind == "item" or o.kind == "sell" then
		local it = Config.get("Items")[o.id]
		if it then
			local key = "desc." .. it.kind
			if Loc.has(key) then
				table.insert(
					out,
					Loc.t(key, {
						n = it.heal or it.armor or it.regen or it.staminaMult or it.speed or it.charge or 0,
						s = it.duration or 0,
					})
				)
			end
			table.insert(out, Loc.t("shop.stack", { n = it.stack, w = it.weight }))
		end
	elseif o.kind == "ammo" then
		table.insert(out, Loc.t("desc.ammo", { n = o.amount or 0 }))
	elseif o.kind == "attachment" then
		local a = Config.get("Attachments")[o.id]
		table.insert(out, Loc.t("desc.attachment", { slot = a and a.slot or "" }))
	elseif o.kind == "meal" then
		local m = Config.get("Shops").meals[o.id]
		if m and m.descKey then
			table.insert(out, Loc.t(m.descKey))
		end
	elseif o.kind == "craft" then
		local r = Config.get("Shops").recipes[o.id]
		local g = r.gives
		local name = g.kind == "item" and Loc.t(Config.get("Items")[g.id].nameKey) or Loc.t(r.nameKey)
		table.insert(out, Loc.t("desc.craft", { n = g.amount, item = name }))
		for mat, n in r.materials or {} do
			table.insert(out, string.format("+ %d %s", n, Loc.t(Config.get("Items")[mat].nameKey)))
		end
	elseif o.kind == "cosmetic" then
		table.insert(out, Loc.t("desc.cosmetic"))
	elseif o.kind == "vehicle" then
		table.insert(out, Loc.t("desc.vehicle"))
	end
	return out
end

local function typeText(l: TextLabel, text: string)
	-- typed-out dialogue (short: at most 1.4 s)
	l.Text = text
	l.MaxVisibleGraphemes = 0
	local n = utf8.len(text) or #text
	local tw = TweenService:Create(
		l,
		TweenInfo.new(math.min(1.4, n * 0.022), Enum.EasingStyle.Linear),
		{ MaxVisibleGraphemes = n }
	)
	tw:Play()
	tw.Completed:Connect(function()
		l.MaxVisibleGraphemes = -1
	end)
end

return function(ctx: any)
	local shopId = SHOP_FOR_INTERACT[ctx.args] or "Armory"
	local cat = Net.invoke("ShopCatalog", shopId)
	if not cat then
		C.label(ctx.root, Loc.t("shop.range"), { Size = UDim2.fromScale(1, 0.2) })
		return
	end
	local market = Config.get("Market")
	local trader = market.traders[shopId]
	local root = ctx.root
	local anchor: Instance = ctx.gui or root

	---------------------------------------------------------------- header: portrait, name, dialogue, wallet
	local cam = Workspace.CurrentCamera
	local HEADER = (cam and cam.ViewportSize.Y < 700) and 72 or 96
	local header = C.frame(root, { Size = UDim2.new(1, -110, 0, HEADER) }) -- leave room for the Close button
	local portraitModel: Model? = nil
	local npc: Instance? = Workspace:FindFirstChild("World")
	for _, name in { "ZoneA", "Traders", "Npc_Trader_" .. shopId } do
		npc = npc and npc:FindFirstChild(name)
	end
	local focus, camOffset
	if npc then
		portraitModel = (npc :: Model):Clone()
		local head = (portraitModel :: Model):FindFirstChild("Head") :: BasePart?
		if head then
			focus = head.Position - Vector3.new(0, 0.7, 0)
			camOffset = (head.CFrame - head.Position) * CFrame.new(1.4, 0.5, -6.2) -- chest-up, slight 3/4 from the front
		end
	end
	C.viewport(header, portraitModel, {
		focus = focus,
		camOffset = camOffset,
		fov = 30,
		props = { Size = UDim2.fromOffset(HEADER, HEADER) },
	})
	local who =
		C.frame(header, { Position = UDim2.fromOffset(HEADER + 12, 2), Size = UDim2.new(0.3, 0, 1, -4) })
	C.label(who, trader and Loc.t(trader.nameKey) or shopId, {
		Size = UDim2.new(1, 0, 0, Theme.size(28)),
		Font = Theme.font(true),
		TextSize = Theme.size(20),
		TextColor3 = Theme.Color.Amber,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	C.label(who, trader and Loc.t(trader.titleKey) or "", {
		Position = UDim2.fromOffset(0, Theme.size(30)),
		Size = UDim2.new(1, 0, 0, Theme.size(20)),
		TextSize = Theme.size(15),
		TextColor3 = Theme.Color.TextDim,
	})
	-- wallet sits at the right end of the filter row (below the header) so it never collides with the title
	local wallet = C.frame(root, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, HEADER + 14),
		Size = UDim2.new(0.4, 0, 0, Theme.size(26)),
	})
	local wl = Instance.new("UIListLayout")
	wl.FillDirection, wl.Padding, wl.SortOrder =
		Enum.FillDirection.Horizontal, UDim.new(0, 6), Enum.SortOrder.LayoutOrder
	wl.HorizontalAlignment = Enum.HorizontalAlignment.Right -- rtl-ok: wallet chips hug the header corner
	wl.Parent = wallet
	local chips = {
		credits = C.chip(wallet, "", Theme.Color.Amber, { LayoutOrder = 1 }),
		scrap = C.chip(wallet, "", Theme.Color.TextDim, { LayoutOrder = 2 }),
		tokens = C.chip(wallet, "", Theme.Color.Glow, { LayoutOrder = 3 }),
	}
	local function refreshWallet()
		chips.credits.Text = "$ " .. tostring(cat.credits)
		chips.scrap.Text = "⚙ " .. tostring(cat.scrap)
		chips.tokens.Text = "◆ " .. tostring(cat.tokens or 0)
	end
	refreshWallet()
	-- speech bubble
	local bubble = C.panel(header, {
		Position = UDim2.new(0.3, HEADER + 24, 0, 6),
		Size = UDim2.new(0.7, -(HEADER + 24), 1, -12),
		BackgroundColor3 = Theme.Color.Bg,
	})
	local tail = C.frame(bubble, {
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Color.Bg,
		Size = UDim2.fromOffset(12, 12),
		Position = UDim2.new(0, -6, 0.5, -6),
		Rotation = 45,
	})
	tail.ZIndex = 0
	local speech = C.label(bubble, "", {
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -28, 1, -16),
		TextSize = Theme.size(17),
		Font = Theme.font(false),
		TextYAlignment = Enum.TextYAlignment.Center,
	})
	speech.TextColor3 = Theme.text()
	local seed = math.floor(os.clock() * 1000)
	local function say(kind: string)
		local key = MarketLogic.line(market, shopId, kind, seed)
		seed += 1
		if key then
			typeText(speech, "“" .. Loc.t(key) .. "”")
			Voice.say(key) -- E15b: the trader speaks
		end
	end
	say("greet")

	---------------------------------------------------------------- filter chips
	local TOP = HEADER + 10
	-- Phase E15: the chip row scrolls sideways (the Armory adds a chip per weapon class)
	local bar = Instance.new("ScrollingFrame")
	bar.BackgroundTransparency, bar.BorderSizePixel = 1, 0
	bar.Position, bar.Size = UDim2.fromOffset(0, TOP), UDim2.new(0.6, 0, 0, 40)
	bar.CanvasSize, bar.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.X
	bar.ScrollingDirection, bar.ScrollBarThickness = Enum.ScrollingDirection.X, 4
	bar.ScrollBarImageColor3 = Theme.Color.Amber
	bar.Parent = root
	local bl = Instance.new("UIListLayout")
	bl.FillDirection, bl.Padding, bl.SortOrder =
		Enum.FillDirection.Horizontal, UDim.new(0, 6), Enum.SortOrder.LayoutOrder
	bl.HorizontalAlignment = Loc.isRtl() and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left
	bl.Parent = bar

	---------------------------------------------------------------- grid + detail
	local BODY = TOP + 44
	local grid = C.list(root, {
		Position = UDim2.fromOffset(0, BODY),
		Size = UDim2.new(0.6, -8, 1, -BODY),
		ScrollBarImageColor3 = Theme.Color.Amber,
	})
	grid:FindFirstChildOfClass("UIListLayout"):Destroy()
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(1 / 3, -8, 0, Theme.size(172))
	gl.CellPadding = UDim2.fromOffset(8, 8)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	local function fitGrid()
		local w = grid.AbsoluteSize.X - 14
		local cols = w >= 760 and 4 or (w >= 420 and 3 or 2)
		local cellW = math.floor(w / cols) - 8
		local cellH = math.clamp(math.floor(cellW * 1.08), 120, Theme.size(190))
		gl.CellSize = UDim2.fromOffset(cellW, cellH)
	end
	grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitGrid)
	task.defer(fitGrid)
	local gpad = Instance.new("UIPadding")
	gpad.PaddingTop, gpad.PaddingLeft, gpad.PaddingRight = UDim.new(0, 4), UDim.new(0, 4), UDim.new(0, 10)
	gpad.Parent = grid
	local detail = C.panel(root, {
		Position = UDim2.new(0.6, 4, 0, BODY),
		Size = UDim2.new(0.4, -4, 1, -BODY),
		BackgroundColor3 = Theme.Color.Bg,
	})

	local mode = "buy" -- or "sell"
	local filter = "all"
	local selectedId: string? = nil
	local cards: { [string]: TextButton } = {}
	local render: () -> ()

	local function reload()
		local fresh = Net.invoke("ShopCatalog", shopId)
		if fresh then
			cat = fresh
			refreshWallet()
		end
		render()
	end

	local function doBuy(o: any)
		local function completeBuy(res: any)
			if res and res.ok then
				say("buy")
			else
				if res and res.reason == "funds" then
					say("poor")
				end
				if not (res and res.needsReplacement) then
					speech.Text =
						Loc.t(res and (REASON[res.reason or ""] or FUNDS[o.currency]) or "shop.range")
					speech.MaxVisibleGraphemes = -1
				end
			end
			reload()
		end
		local function purchase(slot: string?)
			local res = Net.invoke("ShopBuy", shopId, o.id, slot)
			if res and res.needsReplacement then
				local buttons = {}
				for _, choice in res.choices do
					local weaponId = choice.weaponId
					local weaponCfg = weaponId and Config.get("Weapons")[weaponId]
					local label = tostring(choice.index)
						.. ": "
						.. (weaponCfg and Loc.t(weaponCfg.nameKey) or "—")
					table.insert(buttons, {
						text = label,
						onClick = function()
							completeBuy(Net.invoke("ShopBuy", shopId, o.id, choice.slot))
						end,
					})
				end
				table.insert(buttons, { text = Loc.t("common.cancel"), onClick = function() end })
				C.modal(
					anchor:FindFirstAncestorOfClass("ScreenGui") or anchor,
					Loc.t("shop.replaceTitle"),
					Loc.t("shop.replaceBody"),
					buttons
				)
				return
			end
			completeBuy(res)
		end
		local function go()
			purchase(nil)
		end
		if MarketLogic.needsConfirm(market, o.price, false) then
			C.confirm(
				anchor,
				Loc.t("shop.confirmTitle"),
				Loc.t("shop.confirmBuy", { item = Loc.t(o.nameKey), price = priceText(o.currency, o.price) }),
				go
			)
		else
			go()
		end
	end

	local function doSell(o: any, n: number)
		C.confirm(
			anchor,
			Loc.t("shop.confirmTitle"),
			Loc.t("shop.confirmSell", { n = n, item = Loc.t(o.nameKey), price = "$" .. tostring(o.each * n) }),
			function()
				local res = Net.invoke("ShopSell", shopId, o.id, n)
				if res and res.ok then
					say("sell")
				else
					speech.Text = Loc.t(REASON[res and res.reason or ""] or "shop.range")
					speech.MaxVisibleGraphemes = -1
				end
				reload()
			end
		)
	end

	local function showDetail(o: any?)
		for _, ch in detail:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		if not o then
			C.label(detail, Loc.t("shop.pick"), {
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Theme.Color.TextDim,
			})
			return
		end
		local pad = 12
		local model = previewModel(o)
		-- preview takes ~46% of the pane but always leaves room for the action bar (short screens: preview + action only)
		local paneH = detail.AbsoluteSize.Y
		-- weapons and attachments get a smaller preview so the stat bars (E30) fit without scrolling
		local share = if o.kind == "weapon" or o.kind == "attachment" then 0.26 else 0.46
		local vpPx = math.floor(math.clamp(paneH * share, 56, math.max(56, paneH - 2 * pad - 62)))
		local vpH = UDim2.new(1, -pad * 2, 0, vpPx)
		local holder = C.viewport(detail, model, {
			spin = 0.6,
			yaw = math.rad(o.kind == "cosmetic" and 200 or 90),
			pitch = math.rad(12),
			zoom = o.kind == "weapon" and 0.85 or 1.1,
			props = { Position = UDim2.fromOffset(pad, pad), Size = vpH },
		})
		if not model then
			C.label(holder, o.kind == "vehicle" and "🚙" or "◆", {
				Size = UDim2.fromScale(1, 1),
				TextScaled = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Theme.Color.Steel,
			})
		end
		local info = C.list(detail, {
			Position = UDim2.new(0, pad, 0, pad + vpPx + 6),
			Size = UDim2.new(1, -pad * 2, 1, -(pad * 2 + vpPx + 6 + 62)),
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = Theme.Color.Amber,
		})
		local il = info:FindFirstChildOfClass("UIListLayout") :: UIListLayout
		il.Padding = UDim.new(0, 4)
		C.label(info, Loc.t(o.nameKey), {
			Size = UDim2.new(1, 0, 0, Theme.size(28)),
			Font = Theme.font(true),
			TextSize = Theme.size(19),
			TextColor3 = Theme.Color.Amber,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = 1,
		})
		for i, line in describe(o) do
			C.label(info, line, {
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				TextSize = Theme.size(16),
				TextColor3 = Theme.Color.TextDim,
				LayoutOrder = 1 + i,
			})
		end
		-- Phase E30 (owner: "add a bar when I buy a weapon to see all its advantages"): the weapon's strengths as bars;
		-- an attachment shows what it changes on the gun you hold (green better, red worse)
		if o.kind == "weapon" and Config.get("Weapons")[o.id] then
			StatBars.draw(
				info,
				Stats.effective(Config.get("Weapons")[o.id], nil, Config.get("Attachments")),
				nil,
				{ LayoutOrder = 30 }
			)
		elseif o.kind == "attachment" and Config.get("Attachments")[o.id] then
			local me = Players.LocalPlayer
			local held = me:GetAttribute("HeldWeapon")
			local w = typeof(held) == "string" and Config.get("Weapons")[held]
			if w and w.kind ~= "melee" then
				local fitted: { [string]: string } = {}
				local enc = me:GetAttribute("HeldAttachments")
				for _, pair in string.split(typeof(enc) == "string" and enc or "", ";") do
					local kv = string.split(pair, "=")
					if #kv == 2 then
						fitted[kv[1]] = kv[2]
					end
				end
				local with = table.clone(fitted)
				with[Config.get("Attachments")[o.id].slot] = o.id
				C.label(info, Loc.t("gunsmith.onheld", { name = Loc.t(w.nameKey) }), {
					Size = UDim2.new(1, 0, 0, Theme.size(20)),
					TextSize = Theme.size(14),
					TextColor3 = Theme.Color.TextDim,
					LayoutOrder = 29,
				})
				StatBars.draw(
					info,
					Stats.effective(w, fitted, Config.get("Attachments")),
					Stats.effective(w, with, Config.get("Attachments")),
					{ LayoutOrder = 30 }
				)
			end
		end
		if o.level and o.level > 1 then
			C.chip(
				info,
				Loc.t("common.level", { level = o.level }),
				(cat.level or 1) >= o.level and Theme.Color.Green or Theme.Color.Red,
				{ LayoutOrder = 50 }
			)
		end
		-- action bar
		local act = C.frame(
			detail,
			{ Position = UDim2.new(0, pad, 1, -(pad + 48)), Size = UDim2.new(1, -pad * 2, 0, 48) }
		)
		local al = Instance.new("UIListLayout")
		al.FillDirection, al.Padding, al.VerticalAlignment =
			Enum.FillDirection.Horizontal, UDim.new(0, 8), Enum.VerticalAlignment.Center
		-- action buttons sit at the reading end (right in LTR, left in Arabic)
		al.HorizontalAlignment = Loc.isRtl() and Enum.HorizontalAlignment.Left
			or Enum.HorizontalAlignment.Right
		al.Parent = act
		local big = {
			Size = UDim2.fromOffset(Theme.size(150), 44),
			Font = Theme.font(true),
			TextSize = Theme.size(18),
		}
		if o.kind == "sell" then
			C.label(act, "$" .. tostring(o.each) .. " " .. Loc.t("shop.each"), {
				Size = UDim2.new(0.3, 0, 1, 0),
				Font = Theme.font(true),
				TextColor3 = Theme.Color.Green,
				TextSize = Theme.size(20),
			})
			C.button(act, Loc.t("shop.sell1"), function()
				doSell(o, 1)
			end, big)
			if o.count > 1 then
				C.button(act, Loc.t("shop.sellAll", { n = o.count }), function()
					doSell(o, o.count)
				end, big)
			end
			return
		end
		C.label(act, priceText(o.currency, o.price), {
			Size = UDim2.new(0.34, 0, 1, 0),
			Font = Theme.font(true),
			TextSize = Theme.size(24),
			TextColor3 = o.reason == "funds" and Theme.Color.Red or Theme.Color.Amber,
		})
		if o.kind == "weapon" and o.owned then
			C.button(act, Loc.t("common.equip"), function()
				local w = Config.get("Weapons")[o.id]
				Net.invoke("Equip", weaponSlot(w), o.id)
				say("buy")
			end, big)
		elseif o.kind == "cosmetic" and o.owned then
			local slot = Config.get("Market").cosmetics[o.id].slot
			local wearing = cat.cosmetic and cat.cosmetic[slot] == o.id
			C.button(act, Loc.t(wearing and "shop.remove" or "shop.wear"), function()
				if Net.invoke("CosmeticEquip", slot, wearing and "" or o.id) then
					reload()
				end
			end, big)
		elseif o.canBuy then
			local b = C.button(act, Loc.t("common.buy"), function()
				doBuy(o)
			end, big)
			b.BackgroundColor3 = Theme.Color.Amber:Lerp(Theme.Color.PanelLight, 0.55)
		else
			C.label(act, reasonText(o), {
				Size = UDim2.new(0.6, 0, 1, 0),
				TextColor3 = Theme.Color.Red,
				Font = Theme.font(true),
				TextSize = Theme.size(16),
				TextXAlignment = Loc.isRtl() and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right,
			})
		end
	end

	local function card(o: any, i: number)
		local stateColor = (o.owned and Theme.Color.Green)
			or ((o.canBuy or o.kind == "sell") and Theme.Color.Amber)
			or Theme.Color.Red
		local b = Instance.new("TextButton")
		b.Text, b.AutoButtonColor, b.Selectable, b.LayoutOrder = "", false, true, i
		b.BackgroundColor3, b.BackgroundTransparency = Theme.Color.Panel, 0.05
		local corner = Instance.new("UICorner")
		corner.CornerRadius = Theme.Radius
		corner.Parent = b
		local stroke = Instance.new("UIStroke")
		stroke.Color, stroke.Thickness, stroke.Transparency, stroke.ApplyStrokeMode =
			Theme.Color.Amber, 2, 1, Enum.ApplyStrokeMode.Border
		stroke.Parent = b
		b.Parent = grid
		local model = previewModel(o)
		local vh = C.viewport(b, model, {
			yaw = math.rad(o.kind == "weapon" and 90 or (o.kind == "cosmetic" and 205 or 35)),
			zoom = o.kind == "weapon" and 0.8 or 1.15,
			props = {
				Position = UDim2.fromOffset(6, 6),
				Size = UDim2.new(1, -12, 1, -Theme.size(62)),
				Active = false,
			},
		})
		if not model then
			C.label(vh, o.kind == "vehicle" and "🚙" or "◆", {
				Size = UDim2.fromScale(1, 1),
				TextScaled = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Theme.Color.Steel,
			})
		end
		-- state stripe
		C.frame(b, {
			BackgroundTransparency = 0,
			BackgroundColor3 = stateColor,
			Size = UDim2.new(1, -12, 0, 3),
			Position = UDim2.new(0, 6, 1, -Theme.size(56)),
		})
		C.label(b, Loc.t(o.nameKey), {
			Position = UDim2.new(0, 8, 1, -Theme.size(50)),
			Size = UDim2.new(1, -16, 0, Theme.size(22)),
			Font = Theme.font(true),
			TextSize = Theme.size(14),
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		local sub = o.kind == "sell" and ("x" .. o.count .. "   $" .. o.each)
			or (o.owned and Loc.t("shop.owned"))
			or priceText(o.currency, o.price)
		C.label(b, sub, {
			Position = UDim2.new(0, 8, 1, -Theme.size(26)),
			Size = UDim2.new(1, -16, 0, Theme.size(20)),
			TextSize = Theme.size(15),
			TextColor3 = stateColor,
			Font = Theme.font(true),
		})
		local function hover(on: boolean)
			TweenService:Create(stroke, Theme.Tween, { Transparency = (on or selectedId == o.id) and 0 or 1 })
				:Play()
			TweenService
				:Create(
					b,
					Theme.Tween,
					{ BackgroundColor3 = on and Theme.Color.PanelLight or Theme.Color.Panel }
				)
				:Play()
		end
		b.MouseEnter:Connect(function()
			hover(true)
		end)
		b.MouseLeave:Connect(function()
			hover(false)
		end)
		local function pick()
			local prev = selectedId and cards[selectedId]
			selectedId = o.id
			if prev and prev ~= b then
				local s = prev:FindFirstChildOfClass("UIStroke")
				if s then
					s.Transparency = 1
				end
			end
			stroke.Transparency = 0
			showDetail(o)
		end
		b.SelectionGained:Connect(function()
			hover(true)
			pick() -- gamepad: moving over a card previews it
		end)
		b.SelectionLost:Connect(function()
			hover(false)
		end)
		b.Activated:Connect(pick)
		cards[o.id] = b
		if selectedId == o.id then
			stroke.Transparency = 0
			showDetail(o)
		end
	end

	local function list(): { any }
		if mode == "sell" then
			local out = {}
			for _, s in cat.sellable or {} do
				table.insert(
					out,
					{ id = s.id, kind = "sell", nameKey = s.nameKey, count = s.count, each = s.each }
				)
			end
			return out
		end
		local out = {}
		local weapons = Config.get("Weapons")
		local wcat = string.match(filter, "^w:(.+)$")
		for _, o in cat.offers do
			if wcat then
				local w = o.kind == "weapon" and weapons[o.id]
				if w and w.category == wcat then
					table.insert(out, o)
				end
			elseif filter == "all" or o.kind == filter then
				table.insert(out, o)
			end
		end
		return out
	end

	local function buildBar()
		for _, ch in bar:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		local present = {}
		for _, o in cat.offers do
			present[o.kind] = true
		end
		local entries = {}
		if cat.sellable then
			table.insert(entries, {
				id = "mode_buy",
				label = Loc.t("shop.modeBuy"),
				on = mode == "buy",
				fn = function()
					mode = "buy"
				end,
			})
			table.insert(entries, {
				id = "mode_sell",
				label = Loc.t("shop.modeSell"),
				on = mode == "sell",
				fn = function()
					mode = "sell"
				end,
			})
		end
		local kinds = 0
		for _, k in CAT_ORDER do
			if present[k] then
				kinds += 1
			end
		end
		if mode == "buy" and kinds > 1 then
			table.insert(entries, {
				id = "all",
				label = Loc.t("shop.cat.all"),
				on = filter == "all",
				fn = function()
					filter = "all"
				end,
			})
			for _, k in CAT_ORDER do
				if present[k] then
					table.insert(entries, {
						id = k,
						label = Loc.t("shop.cat." .. k),
						on = filter == k,
						fn = function()
							filter = k
						end,
					})
				end
			end
		end
		-- Phase E15: weapon classes (Pistols, Snipers, Shotguns, Assault rifles, ...) once weapons are shown
		if
			mode == "buy"
			and present.weapon
			and (filter == "weapon" or string.sub(filter, 1, 2) == "w:" or kinds == 1)
		then
			local weapons = Config.get("Weapons")
			local have = {}
			for _, o in cat.offers do
				local w = o.kind == "weapon" and weapons[o.id]
				if w then
					have[w.category] = true
				end
			end
			for _, wc in WEAPON_CLASSES do
				if have[wc] then
					table.insert(entries, {
						id = "w:" .. wc,
						label = "› " .. Loc.t("shop.wcat." .. wc),
						on = filter == "w:" .. wc,
						fn = function()
							filter = "w:" .. wc
						end,
					})
				end
			end
		end
		for i, e in entries do
			local b = C.button(bar, e.label, function()
				e.fn()
				selectedId = nil
				render()
			end, {
				Size = UDim2.fromOffset(0, 32),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = C.order(i),
				TextSize = Theme.size(15),
			})
			local p = Instance.new("UIPadding")
			p.PaddingLeft, p.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
			p.Parent = b
			if e.on then
				b.TextColor3 = Theme.Color.Amber
				local s = b:FindFirstChildOfClass("UIStroke")
				if s then
					s.Transparency = 0.2
				end
			end
		end
		if shopId == "Medical" then
			C.button(
				bar,
				Loc.t("shop.heal"),
				function()
					if Net.invoke("HealStation") then
						say("buy")
					end
				end,
				{ Size = UDim2.fromOffset(Theme.size(220), 32), LayoutOrder = 999, TextSize = Theme.size(15) }
			)
		end
	end

	render = function()
		buildBar()
		for _, ch in grid:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		table.clear(cards)
		local items = list()
		local found = false
		for i, o in items do
			card(o, i)
			found = found or o.id == selectedId
		end
		if not found then
			selectedId = nil
			showDetail(nil)
		end
		if #items == 0 then
			C.label(
				grid,
				Loc.t(mode == "sell" and "shop.nothingToSell" or "shop.empty"),
				{ Size = UDim2.new(1, 0, 0, 40), TextColor3 = Theme.Color.TextDim }
			)
		end
	end
	render()
	-- open with the first card selected so the detail pane is never empty
	local first = list()[1]
	if first then
		selectedId = first.id
		render()
	end
end
