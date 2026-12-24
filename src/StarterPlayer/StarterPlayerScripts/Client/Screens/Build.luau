--!strict
-- Phase E61: the Build screen of one plot (opened at its board). Free plot: a card per structure with its 3D model, what
-- it does, its price and what is missing. Standing: the building now and one level up, side by side. Wreck: rebuild it
-- or clear the ground. The server checks everything again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local L = require(Shared.Logic.FortBuild)
local Structures = require(Shared.Models.FortStructures)

local cfg = Config.get("FortBuild")

-- the numbers of one level in words
local function effect(kind: string, level: number): string
	local d = cfg.kinds[kind]
	local a, y = d.attack, d.yields
	local args: { [string]: any } = {}
	if a then
		args.dmg = L.at(a.damage, level)
		args.s = L.at(a.every, level)
		args.n = a.links and L.at(a.links, level)
		args.range = a.range
	elseif y then
		args.n = L.at(y.cap, level)
		args.s = L.at(y.every, level)
	elseif kind == "power" then
		args.n = math.floor(L.at(d.boost, level) * 100 + 0.5)
	elseif kind == "crew" then
		args.s = L.at(d.workEvery, level)
	elseif kind == "kennel" then
		args.s = L.at(d.warn, level)
	elseif kind == "hall" then
		args.n = math.floor(L.at(d.morale, level) * 100 + 0.5)
		args.m = L.at(d.statues, level)
	end
	return Loc.t("fort.fx." .. kind, args)
end

local function price(c: { credits: number, scrap: number }): string
	return Loc.t("fort.price", { credits = c.credits, scrap = c.scrap })
end

local function view(parent: Instance, kind: string, level: number, p: { [string]: any }, wreck: boolean?)
	local m = Structures.build(kind, level)
	if wreck then
		Structures.wreck(m, 5)
	end
	return C.viewport(
		parent,
		m,
		{ spin = 0.35, zoom = 0.82, yaw = math.rad(212), pitch = math.rad(20), props = p }
	)
end

return function(ctx: any)
	local id: string = ctx.args
	local root: Frame = ctx.root
	local render: () -> ()
	local note = ""

	local function act(what: string, kind: string?, stay: boolean?)
		local r = Net.invoke("FortBuildAct", id, what, kind)
		if r and r.ok and not stay then
			ctx.close() -- off to the hammer
			return
		end
		note = if r and r.ok then "" else Loc.t("fort.no." .. (r and r.reason or "plot"))
		render()
	end

	render = function()
		for _, x in root:GetChildren() do
			if x:IsA("GuiObject") then
				x:Destroy()
			end
		end
		local s = Net.invoke("FortBuildState", id)
		if not s then
			return
		end
		local rec = s.rec
		C.heading(root, if rec then Loc.t("fort.k." .. rec.k) else Loc.t("fort.choose." .. s.type), {
			Size = UDim2.new(0.62, 0, 0, Theme.size(32)),
		})
		C.label(root, Loc.t("fort.purse", { credits = s.credits, scrap = s.scrap }), {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0.36, 0, 0, Theme.size(32)),
			TextXAlignment = Loc.isRtl() and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right,
			TextColor3 = Theme.Color.Text,
		})
		local hint = if note ~= ""
			then note
			elseif not rec then Loc.t("fort.hint." .. s.type)
			elseif not s.mine then Loc.t("fort.ownedBy", { name = s.owner or "" })
			else Loc.t("fort.hint." .. s.state)
		C.label(root, hint, {
			Position = UDim2.fromOffset(0, Theme.size(32)),
			Size = UDim2.new(1, 0, 0, Theme.size(24)),
			TextSize = Theme.size(15),
			TextColor3 = if note ~= "" then Theme.Color.Red else Theme.Color.TextDim,
		})
		local top = Theme.size(62)
		local body = C.frame(root, { Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 1, -top) })

		if not rec then
			-- cards
			local list = C.list(body, { Size = UDim2.fromScale(1, 1) });
			(list:FindFirstChildOfClass("UIListLayout") :: Instance):Destroy()
			local g = Instance.new("UIGridLayout")
			g.CellSize = UDim2.new(1 / 3, -10, 0, Theme.size(292))
			g.CellPadding = UDim2.fromOffset(8, 8)
			g.SortOrder = Enum.SortOrder.LayoutOrder
			g.Parent = list
			local n = 0
			for _, kind in cfg.order do
				local d = cfg.kinds[kind]
				if d.type ~= s.type then
					continue
				end
				n += 1
				local card = C.panel(list, { LayoutOrder = n })
				view(
					card,
					kind,
					1,
					{ Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, Theme.size(126)) }
				)
				local y = Theme.size(136)
				C.label(card, Loc.t("fort.k." .. kind), {
					Position = UDim2.fromOffset(8, y),
					Size = UDim2.new(1, -16, 0, Theme.size(24)),
					Font = Theme.font(true),
					TextSize = Theme.size(15),
					TextColor3 = Theme.Color.Amber,
				})
				C.label(card, Loc.t("fort.d." .. kind) .. " " .. effect(kind, 1), {
					Position = UDim2.fromOffset(8, y + Theme.size(24)),
					Size = UDim2.new(1, -16, 0, Theme.size(66)),
					TextSize = Theme.size(13),
					TextYAlignment = Enum.TextYAlignment.Top,
				})
				local cost = L.cost(cfg, kind, 1)
				local ok, why = L.canPlace(cfg, id, kind, s.level, s.present)
				if ok and (s.credits < cost.credits or s.scrap < cost.scrap) then
					ok, why = false, "funds"
				end
				C.label(card, price(cost), {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 8, 1, -Theme.size(42)),
					Size = UDim2.new(1, -16, 0, Theme.size(20)),
					TextSize = Theme.size(13),
					TextColor3 = if why == "funds" then Theme.Color.Red else Theme.Color.TextDim,
				})
				local place = {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 8, 1, -6),
					Size = UDim2.new(1, -16, 0, Theme.size(34)),
				}
				if ok then
					C.button(card, Loc.t("fort.build"), function()
						act("build", kind)
					end, place)
				else
					local l = C.label(
						card,
						Loc.t("fort.no." .. (why or "plot"), {
							n = d.level,
							name = d.needs and Loc.t("fort.k." .. d.needs) or "",
						}),
						place
					)
					l.TextColor3, l.TextSize = Theme.Color.Red, Theme.size(13)
				end
			end
			return
		end

		local foot = Theme.size(52)
		local wide = s.state == "standing" and rec.l < cfg.maxLevel
		local function side(level: number, x: number, w: number, title: string, wreck: boolean?)
			local f = C.panel(body, { Position = UDim2.new(x, 4, 0, 0), Size = UDim2.new(w, -8, 1, -foot) })
			view(
				f,
				rec.k,
				level,
				{ Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -Theme.size(92)) },
				wreck
			)
			C.label(f, title, {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 10, 1, -Theme.size(54)),
				Size = UDim2.new(1, -20, 0, Theme.size(26)),
				Font = Theme.font(true),
				TextSize = Theme.size(15),
				TextColor3 = Theme.Color.Amber,
			})
			C.label(f, if wreck then "" else effect(rec.k, level), {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 10, 1, -6),
				Size = UDim2.new(1, -20, 0, Theme.size(46)),
				TextSize = Theme.size(14),
				TextYAlignment = Enum.TextYAlignment.Top,
			})
		end
		if s.state == "wreck" then
			side(rec.l, 0, 0.5, Loc.t("fort.now.wreck"), true)
			side(rec.l, 0.5, 0.5, Loc.t("fort.again", { n = rec.l }))
		elseif wide then
			side(rec.l, 0, 0.5, Loc.t("fort.now", { n = rec.l, p = math.floor(rec.h * 100 + 0.5) }))
			side(rec.l + 1, 0.5, 0.5, Loc.t("fort.next", { n = rec.l + 1 }))
		else
			side(rec.l, 0, 1, Loc.t("fort.now", { n = rec.l, p = math.floor(rec.h * 100 + 0.5) }))
		end

		local bar = C.frame(body, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, foot - 8),
		})
		local l = Instance.new("UIListLayout")
		l.FillDirection, l.Padding = Enum.FillDirection.Horizontal, UDim.new(0, 8)
		l.VerticalAlignment, l.SortOrder = Enum.VerticalAlignment.Center, Enum.SortOrder.LayoutOrder
		l.HorizontalAlignment = Loc.isRtl() and Enum.HorizontalAlignment.Left
			or Enum.HorizontalAlignment.Right
		l.Parent = bar
		local function button(text: string, order: number, w: number, fn: () -> (), color: Color3?)
			local b = C.button(bar, text, fn, {
				Size = UDim2.fromOffset(Theme.size(w), Theme.size(38)),
				LayoutOrder = C.order(order),
				TextSize = Theme.size(15),
			})
			if color then
				b.TextColor3 = color
			end
		end
		if s.state == "wreck" then
			button(Loc.t("fort.rebuild") .. "  ·  " .. price(L.rebuildCost(cfg, rec)), 3, 330, function()
				act("rebuild")
			end, Theme.Color.Amber)
		end
		if s.mine then
			local back = L.refund(cfg, rec)
			button(Loc.t(s.state == "wreck" and "fort.clear" or "fort.remove"), 1, 170, function()
				C.confirm(ctx.gui, Loc.t("fort.k." .. rec.k), Loc.t("fort.removeAsk", back), function()
					act("remove", nil, true)
				end)
			end, Theme.Color.Red)
			if s.ready > 0 then
				button(Loc.t("fort.collect") .. "  ·  " .. s.ready, 2, 170, function()
					act("collect", nil, true)
				end, Theme.Color.Green)
			end
			if wide then
				button(
					Loc.t("fort.upgrade") .. "  ·  " .. price(L.cost(cfg, rec.k, rec.l + 1)),
					3,
					330,
					function()
						act("upgrade")
					end,
					Theme.Color.Amber
				)
			end
		end
	end
	render()
end
