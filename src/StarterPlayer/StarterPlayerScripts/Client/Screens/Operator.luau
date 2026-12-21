--!strict
-- Phase E12: Operator (character) screen. Your operator in 3D with name, ending title, class, level and XP, then
-- Records (combat/travel stats), Progress (collectibles, achievements, endings, gear) and Reputation.
-- Read-only: everything comes from ProfileState (server data); nothing here changes the profile.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Config = require(Shared.Config)
local Net = require(Shared.Net.Client)
local Interface = require(Shared.Logic.Interface)
local Progression = require(Shared.Logic.Progression)

-- a copy of your character for the preview, with every script removed (a LocalScript inside PlayerGui would run)
local function operatorModel(): Model?
	local ch = Players.LocalPlayer.Character
	if not ch then
		return nil
	end
	local was = ch.Archivable
	ch.Archivable = true
	local m = ch:Clone()
	ch.Archivable = was
	if not m then
		return nil
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") or d:IsA("Tool") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	return m
end

local function valueRow(parent: Instance, i: number, label: string, value: string, color: Color3?)
	local row = C.row(parent, Theme.size(32), { LayoutOrder = i })
	C.label(row, label, { Size = UDim2.new(0.62, 0, 1, 0), LayoutOrder = C.order(1) })
	C.label(row, value, {
		Size = UDim2.new(0.34, 0, 1, 0),
		LayoutOrder = C.order(2),
		TextColor3 = color or Theme.Color.Amber,
		Font = Theme.font(true),
	})
end

return function(ctx: any)
	local profile = Net.invoke("ProfileState")
	if not profile then
		C.label(ctx.root, Loc.t("common.loading"), { Size = UDim2.fromScale(1, 1) })
		return
	end
	local cfg = Config.get("Interface").operator
	local me = Players.LocalPlayer

	-- left: operator card
	local card = C.panel(ctx.root, {
		Size = UDim2.new(0.36, -8, 1, 0),
		Position = UDim2.fromScale(Loc.isRtl() and 0.64 or 0, 0),
	})
	C.viewport(card, operatorModel(), {
		props = { Size = UDim2.new(1, -16, 1, -150), Position = UDim2.fromOffset(8, 8) },
		spin = cfg.spin,
		zoom = 1.15,
		yaw = math.rad(180),
	})
	local info = C.frame(card, { Position = UDim2.new(0, 12, 1, -138), Size = UDim2.new(1, -24, 0, 130) })
	local l = Instance.new("UIListLayout")
	l.Padding, l.SortOrder = UDim.new(0, 2), Enum.SortOrder.LayoutOrder
	l.Parent = info
	C.heading(info, me.DisplayName, { LayoutOrder = 1 })
	local ending = profile.story and profile.story.ending
	C.label(
		info,
		(ending and ending ~= "") and Loc.t("title." .. ending) or Loc.t("op.noTitle"),
		{ Size = UDim2.new(1, 0, 0, Theme.size(22)), LayoutOrder = 2, TextColor3 = Theme.Color.Glow }
	)
	local class = profile.skills and profile.skills.class or "Assault"
	C.label(
		info,
		Loc.t("op.classLevel", { class = Loc.t("class." .. class), n = profile.level }),
		{ Size = UDim2.new(1, 0, 0, Theme.size(22)), LayoutOrder = 3 }
	)
	local need = Progression.xpForLevel(Config.get("Progression"), profile.level)
	local frac = need == math.huge and 1 or (profile.xp / need)
	C.progress(info, frac, Theme.Color.Amber, { LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 10) })
	C.label(
		info,
		need == math.huge and Loc.t("op.maxLevel") or Loc.t("op.xp", { xp = profile.xp, need = need }),
		{
			Size = UDim2.new(1, 0, 0, Theme.size(20)),
			LayoutOrder = 5,
			TextColor3 = Theme.Color.TextDim,
			TextSize = Theme.size(15),
		}
	)

	-- right: tabs
	local right = C.frame(ctx.root, {
		Size = UDim2.new(0.64, -8, 1, 0),
		Position = UDim2.new(Loc.isRtl() and 0 or 0.36, Loc.isRtl() and 0 or 8, 0, 0),
	})
	local stats = profile.stats or {}
	C.tabs(right, {
		{
			label = Loc.t("op.records"),
			build = function(c: Frame)
				local list = C.list(c, { Size = UDim2.fromScale(1, 1) })
				local i = 0
				for _, key in cfg.stats do
					i += 1
					local v = Interface.statValue(key, stats, cfg)
					if key == "distanceDriven" or key == "distanceFlown" then
						v = Loc.t("op.km", { v = v })
					end
					valueRow(list, i, Loc.t("op.stat." .. key), v)
				end
				valueRow(
					list,
					i + 1,
					Loc.t("op.kd"),
					Interface.kd(stats.kills or 0, stats.deaths or 0),
					Theme.Color.Glow
				)
			end,
		},
		{
			label = Loc.t("op.progress"),
			build = function(c: Frame)
				local list = C.list(c, { Size = UDim2.fromScale(1, 1) })
				local story = Config.get("Story")
				local got = Interface.collectibles(
					profile.story and profile.story.collected,
					story.collectibles,
					cfg.collectibleKinds
				)
				local i = 0
				for _, kind in cfg.collectibleKinds do
					i += 1
					local g = got[kind]
					valueRow(
						list,
						i,
						Loc.t("op.collect." .. kind),
						Loc.t("op.of", { n = g.have, total = g.total })
					)
				end
				local achTotal = #Config.get("Achievements").list
				valueRow(
					list,
					i + 1,
					Loc.t("op.achievements"),
					Loc.t("op.of", { n = Interface.count(profile.achievements), total = achTotal })
				)
				valueRow(
					list,
					i + 2,
					Loc.t("op.endings"),
					Loc.t(
						"op.of",
						{ n = Interface.count(profile.story and profile.story.endings), total = 3 }
					)
				)
				local wear = profile.cosmetic or {}
				local cos = Config.get("Market").cosmetics
				for j, slot in { "helmet", "vest" } do
					local id = wear[slot]
					local name = (id and id ~= "" and cos[id]) and Loc.t(cos[id].nameKey) or Loc.t("op.none")
					valueRow(list, i + 2 + j, Loc.t("op.wear." .. slot), name, Theme.text())
				end
			end,
		},
		{
			label = Loc.t("op.reputation"),
			build = function(c: Frame)
				local list = C.list(c, { Size = UDim2.fromScale(1, 1) })
				local i = 0
				for _, faction in { "Command", "Armory", "Garage", "Medical", "Pilots" } do
					i += 1
					valueRow(
						list,
						i,
						Loc.t("rep." .. faction),
						tostring(profile.reputation and profile.reputation[faction] or 0)
					)
				end
				C.button(list, Loc.t("op.openBarracks"), function()
					ctx.open("Barracks")
				end, { Size = UDim2.new(0.5, 0, 0, Theme.size(40)), LayoutOrder = i + 1 })
			end,
		},
	})
end
