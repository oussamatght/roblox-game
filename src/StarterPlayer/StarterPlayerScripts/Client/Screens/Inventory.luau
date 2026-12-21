--!strict
-- Inventory: items (use / give to a nearby player), weapons per slot, attachments for the held weapon, squad, stats.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local Players = game:GetService("Players")

return function(ctx: any)
	local profile = Net.invoke("ProfileState")
	if not profile then
		return
	end
	local weapons, atts = Config.get("Weapons"), Config.get("Attachments")
	local slotOf = function(w: any)
		return w.category == "melee" and "melee" or (w.category == "pistol" and "secondary" or "primary")
	end
	local R = require(script.Parent.Parent.ControllerRegistry)
	local itemsCfg = Config.get("Items")
	local giveRange = Config.get("Balance").survival.giveRange
	local USABLE =
		{ heal = true, armor = true, buff = true, bandage = true, food = true, water = true, battery = true }
	-- nearest other player within hand-over range (server re-checks)
	local function nearestPlayer(): Player?
		local me = Players.LocalPlayer.Character
			and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local best, bd = nil, giveRange
		for _, p in Players:GetPlayers() do
			local r = p ~= Players.LocalPlayer
				and p.Character
				and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if me and r and (r.Position - me.Position).Magnitude <= bd then
				best, bd = p, (r.Position - me.Position).Magnitude
			end
		end
		return best
	end
	C.tabs(ctx.root, {
		{
			label = Loc.t("inv.items"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				local function render()
					for _, ch in list:GetChildren() do
						if ch:IsA("GuiObject") then
							ch:Destroy()
						end
					end
					local held = R.WeaponController and R.WeaponController.state.items or {}
					local ids = {}
					for id, n in held do
						if n > 0 and itemsCfg[id] then
							table.insert(ids, id)
						end
					end
					table.sort(ids)
					if #ids == 0 then
						C.label(
							list,
							Loc.t("inv.noItems"),
							{ Size = UDim2.new(1, 0, 0, 40), TextColor3 = Theme.Color.TextDim }
						)
					end
					local target = nearestPlayer()
					for i, id in ids do
						local it = itemsCfg[id]
						local row = C.row(list, Theme.size(46), { LayoutOrder = i })
						C.label(
							row,
							Loc.t(it.nameKey),
							{
								Size = UDim2.new(0.34, 0, 1, 0),
								LayoutOrder = C.order(1),
								Font = Theme.font(true),
							}
						)
						C.label(
							row,
							string.format("%d / %d  •  %.1f kg", held[id], it.stack, it.weight * held[id]),
							{
								Size = UDim2.new(0.26, 0, 1, 0),
								LayoutOrder = C.order(2),
								TextColor3 = Theme.Color.TextDim,
							}
						)
						if USABLE[it.kind] then
							C.button(row, Loc.t("inv.use"), function()
								Net.fire("UseItem", id)
								task.delay((it.time or 0.5) + 0.3, render)
							end, { Size = UDim2.fromOffset(90, 32), LayoutOrder = C.order(3) })
						end
						if target then
							C.button(row, Loc.t("inv.give", { name = target.DisplayName }), function()
								Net.fire("GiveItem", target, id)
								task.delay(0.4, render)
							end, { Size = UDim2.fromOffset(150, 32), LayoutOrder = C.order(4) })
						end
					end
				end
				render()
			end,
		},
		{
			label = Loc.t("inv.weapons"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				local owned = {}
				for id in profile.owned.weapons do
					table.insert(owned, id)
				end
				table.sort(owned)
				for i, id in owned do
					local w = weapons[id]
					local slot = slotOf(w)
					local row = C.row(list, Theme.size(50), { LayoutOrder = i })
					local equipped = profile.loadout[slot] == id
					C.label(
						row,
						Loc.t(w.nameKey),
						{
							Size = UDim2.new(0.35, 0, 1, 0),
							LayoutOrder = C.order(1),
							Font = Theme.font(true),
							TextSize = Theme.size(16),
							TextColor3 = equipped and Theme.Color.Amber or Theme.text(),
						}
					)
					C.label(
						row,
						string.format(
							"%s • DMG %d • %d RPM • %s",
							Loc.t("inv.slot." .. slot),
							w.damage * w.pellets,
							w.rpm,
							w.rarity
						),
						{
							Size = UDim2.new(0.4, 0, 1, 0),
							LayoutOrder = C.order(2),
							TextColor3 = Theme.Color.TextDim,
						}
					)
					if not equipped then
						C.button(row, Loc.t("common.equip"), function()
							if Net.invoke("Equip", slot, id) then
								ctx.close()
							end
						end, { Size = UDim2.fromOffset(110, 34), LayoutOrder = C.order(3) })
					end
				end
			end,
		},
		{
			label = Loc.t("inv.attachments"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				local held = profile.loadout.primary
				C.label(
					list,
					Loc.t(weapons[held].nameKey),
					{ Size = UDim2.new(1, 0, 0, 30), Font = Theme.font(true), TextColor3 = Theme.Color.Amber }
				)
				local i = 0
				for id, a in atts do
					i += 1
					local have = profile.unlocks["att_" .. id]
					local row = C.row(list, Theme.size(46), { LayoutOrder = i })
					C.label(
						row,
						Loc.t(a.nameKey) .. "  (" .. a.slot .. ")",
						{
							Size = UDim2.new(0.5, 0, 1, 0),
							LayoutOrder = C.order(1),
							TextColor3 = have and Theme.text() or Theme.Color.TextDim,
						}
					)
					if have then
						C.button(row, Loc.t("common.equip"), function()
							Net.fire("AttachmentEquip", held, a.slot, id)
						end, { Size = UDim2.fromOffset(110, 32), LayoutOrder = C.order(2) })
					else
						C.label(
							row,
							Loc.t("shop.locked"),
							{
								Size = UDim2.new(0.3, 0, 1, 0),
								LayoutOrder = C.order(2),
								TextColor3 = Theme.Color.Red,
							}
						)
					end
				end
			end,
		},
		{
			label = Loc.t("squad.title"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				C.button(list, Loc.t("squad.leave"), function()
					Net.fire("SquadLeave")
				end, { Size = UDim2.fromOffset(180, 34), LayoutOrder = 0 })
				for i, p in Players:GetPlayers() do
					if p ~= Players.LocalPlayer then
						local row = C.row(list, Theme.size(44), { LayoutOrder = i })
						C.label(
							row,
							p.DisplayName,
							{ Size = UDim2.new(0.6, 0, 1, 0), LayoutOrder = C.order(1) }
						)
						C.button(row, Loc.t("squad.invitebtn"), function()
							Net.fire("SquadInvite", p.UserId)
						end, { Size = UDim2.fromOffset(110, 32), LayoutOrder = C.order(2) })
					end
				end
			end,
		},
		{
			label = Loc.t("inv.stats"),
			build = function(content: Frame)
				local s = profile.stats
				local lines = {
					Loc.t("common.level", { level = profile.level }) .. "  (" .. profile.xp .. " XP)",
					"Kills: " .. s.kills,
					"Headshots: " .. s.headshots,
					"Revives: " .. s.revives,
					"Deaths: " .. s.deaths,
					"Missions: " .. s.missions,
				}
				C.label(
					content,
					table.concat(lines, "\n"),
					{
						Size = UDim2.fromScale(1, 1),
						TextYAlignment = Enum.TextYAlignment.Top,
						TextSize = Theme.size(20),
					}
				)
			end,
		},
	})
end
