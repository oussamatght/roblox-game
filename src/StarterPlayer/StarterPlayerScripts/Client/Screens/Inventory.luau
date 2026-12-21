--!strict
-- Inventory: items (use / give to a nearby player), weapons per slot, the Gunsmith (attachments with stat bars, E30),
-- squad, stats.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local WeaponStats = require(Shared.Logic.WeaponStats)
local Config = require(Shared.Config)
local Players = game:GetService("Players")

return function(ctx: any)
	local profile = Net.invoke("ProfileState")
	if not profile then
		return
	end
	local weapons, atts = Config.get("Weapons"), Config.get("Attachments")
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
						C.label(row, Loc.t(it.nameKey), {
							Size = UDim2.new(0.34, 0, 1, 0),
							LayoutOrder = C.order(1),
							Font = Theme.font(true),
						})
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
			-- E36 (owner: "where do I see my ammo"): every ammo type you carry, its limit and the guns that use it
			label = Loc.t("inv.ammo"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				local ammoCfg = Config.get("Ammo")
				local reserves = Net.invoke("AmmoReserves") or {}
				local wc = R.WeaponController
				local users: { [string]: { string } } = {}
				for _, s in { "primary", "secondary", "melee", "slot4", "slot5", "slot6" } do
					local id = wc and wc.state.slots[s]
					local w = id and id ~= "" and weapons[id]
					if w and w.ammoType then
						users[w.ammoType] = users[w.ammoType] or {}
						table.insert(users[w.ammoType], Loc.t(w.nameKey))
					end
				end
				local ids = {}
				for id in ammoCfg do
					table.insert(ids, id)
				end
				-- ammo your guns use first, then the rest
				table.sort(ids, function(a, b)
					local ua, ub = users[a] ~= nil, users[b] ~= nil
					if ua ~= ub then
						return ua
					end
					return a < b
				end)
				for i, id in ids do
					local a = ammoCfg[id]
					local have = tonumber(reserves[id]) or 0
					local row = C.row(list, Theme.size(48), { LayoutOrder = i })
					C.label(row, Loc.t(a.nameKey), {
						Size = UDim2.new(0.28, 0, 1, 0),
						LayoutOrder = C.order(1),
						Font = Theme.font(true),
						TextColor3 = if users[id] then Theme.Color.Amber else Theme.Color.Text,
					})
					C.label(row, tostring(have) .. " / " .. tostring(a.maxReserve), {
						Size = UDim2.new(0.17, 0, 1, 0),
						LayoutOrder = C.order(2),
						TextColor3 = if have == 0 then Theme.Color.Red else Theme.Color.Text,
					})
					C.label(
						row,
						if users[id]
							then Loc.t("inv.ammo.usedBy", { list = table.concat(users[id], ", ") })
							else (if id == "fuel"
								then Loc.t("inv.ammo.fuel")
								else Loc.t("inv.ammo.unused")),
						{
							Size = UDim2.new(0.53, 0, 1, 0),
							LayoutOrder = C.order(3),
							TextWrapped = true,
							TextSize = Theme.size(15),
						}
					)
				end
				C.label(list, Loc.t("inv.ammo.buy"), {
					Size = UDim2.new(1, 0, 0, Theme.size(40)),
					LayoutOrder = #ids + 1,
					TextWrapped = true,
					TextColor3 = Theme.Color.Amber,
				})
				-- E41: vehicle supply crates in your stock; Carry puts one in your hands to load a vehicle
				local sup = Config.get("Supplies")
				local st = Net.invoke("SupplyState") or { have = {}, left = {} }
				local order = #ids + 2
				C.heading(list, Loc.t("inv.crates"), { LayoutOrder = order })
				local anyCrate = false
				for _, cid in sup.order do
					local c = sup.crates[cid]
					local n = st.have[cid] or 0
					if n > 0 then
						anyCrate = true
						order += 1
						local row = C.row(list, Theme.size(48), { LayoutOrder = order })
						local left = st.left and st.left[cid] or c.amount
						C.label(row, Loc.t(c.nameKey) .. "  ×" .. n, {
							Size = UDim2.new(0.4, 0, 1, 0),
							LayoutOrder = C.order(1),
							Font = Theme.font(true),
						})
						C.label(
							row,
							Loc.t("supply.inCrate", { n = left, unit = sup.kinds[c.kind].unitKey }),
							{
								Size = UDim2.new(0.3, 0, 1, 0),
								LayoutOrder = C.order(2),
								TextColor3 = Theme.Color.TextDim,
							}
						)
						local carryingThis = Players.LocalPlayer:GetAttribute("Carrying") == cid
						C.button(
							row,
							Loc.t(if carryingThis then "supply.putAway" else "supply.carry"),
							function()
								Net.invoke("SupplyCarry", if carryingThis then nil else cid)
								ctx.close()
							end,
							{ Size = UDim2.fromOffset(130, 34), LayoutOrder = C.order(3) }
						)
					end
				end
				if not anyCrate then
					C.label(list, Loc.t("inv.crates.none"), {
						Size = UDim2.new(1, 0, 0, Theme.size(40)),
						LayoutOrder = order + 1,
						TextWrapped = true,
						TextColor3 = Theme.Color.TextDim,
					})
				end
			end,
		},
		{
			label = Loc.t("inv.weapons"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				-- E32: the 6 slots you carry, each with Drop (works with mouse, touch and gamepad focus alike)
				local wc = R.WeaponController
				local carried = 0
				for n, s in { "primary", "secondary", "melee", "slot4", "slot5", "slot6" } do
					local cid = wc and wc.state.slots[s]
					local cw = cid and cid ~= "" and weapons[cid]
					if cw then
						carried += 1
						local row = C.row(list, Theme.size(44), { LayoutOrder = -100 + n })
						C.label(row, tostring(n) .. "  " .. Loc.t(cw.nameKey), {
							Size = UDim2.new(0.6, 0, 1, 0),
							LayoutOrder = C.order(1),
							Font = Theme.font(true),
							TextColor3 = Theme.Color.Amber,
						})
						C.button(row, Loc.t("inv.drop"), function()
							Net.fire("DropWeapon", s)
							ctx.close()
						end, {
							Size = UDim2.fromOffset(110, 34),
							LayoutOrder = C.order(2),
							BackgroundColor3 = Theme.Color.Red,
							Name = "Drop_" .. s,
						})
					end
				end
				if carried > 0 then
					C.label(list, Loc.t("inv.owned"), {
						Size = UDim2.new(1, 0, 0, Theme.size(26)),
						LayoutOrder = -1,
						TextColor3 = Theme.Color.TextDim,
					})
				end
				local owned = {}
				for id in profile.owned.weapons do
					table.insert(owned, id)
				end
				table.sort(owned)
				for i, id in owned do
					local w = weapons[id]
					local row = C.row(list, Theme.size(50), { LayoutOrder = i })
					-- E37: "carried" = in any of your 6 slots; Equip adds it to an empty slot, never replaces
					local carriedIn: number? = nil
					for n, s in { "primary", "secondary", "melee", "slot4", "slot5", "slot6" } do
						if wc and wc.state.slots[s] == id then
							carriedIn = n
						end
					end
					local equipped = carriedIn ~= nil
					C.label(row, Loc.t(w.nameKey), {
						Size = UDim2.new(0.35, 0, 1, 0),
						LayoutOrder = C.order(1),
						Font = Theme.font(true),
						TextSize = Theme.size(16),
						TextColor3 = equipped and Theme.Color.Amber or Theme.text(),
					})
					C.label(
						row,
						string.format(
							"%s • DMG %d • %d RPM • %s%s",
							if carriedIn
								then Loc.t("inv.carriedIn", { n = carriedIn })
								else Loc.t("inv.notCarried"),
							w.damage * w.pellets,
							w.rpm,
							w.rarity,
							(function()
								local ak = WeaponStats.ammoKey(w, Config.get("Ammo"))
								return if ak then " • " .. Loc.t(ak) else ""
							end)()
						),
						{
							Size = UDim2.new(0.4, 0, 1, 0),
							LayoutOrder = C.order(2),
							TextColor3 = Theme.Color.TextDim,
						}
					)
					if not equipped then
						C.button(row, Loc.t("common.equip"), function()
							if Net.invoke("Equip", "slot", id) then
								ctx.close()
							end
						end, { Size = UDim2.fromOffset(110, 34), LayoutOrder = C.order(3) })
					end
				end
			end,
		},
		{
			-- Phase E30 Gunsmith (owner: "I see the result if I fit a stabilizer"): pick any gun you carry, pick an
			-- attachment: the bars show the change (green = better, red = worse) before you fit it. The same numbers
			-- are used by the server for every shot. Fit / remove is checked and saved on the server.
			label = Loc.t("inv.attachments"),
			build = function(content: Frame)
				local Stats = require(Shared.Logic.Stats)
				local StatBars = require(Shared.UI.StatBars)
				local wc = R.WeaponController
				local selected: string? = nil
				local preview: { slot: string, id: string? }? = nil
				local left = C.list(content, { Size = UDim2.new(0.3, -6, 1, 0) })
				-- the bars stay in view at the top; only the attachment list below scrolls (and keeps its place)
				local right = C.frame(
					content,
					{ Position = UDim2.new(0.3, 6, 0, 0), Size = UDim2.new(0.7, -6, 0.6, -4) }
				)
				local rl = Instance.new("UIListLayout")
				rl.SortOrder = Enum.SortOrder.LayoutOrder
				rl.Padding = UDim.new(0, 2)
				rl.Parent = right
				local lower = C.list(
					content,
					{ Position = UDim2.new(0.3, 6, 0.6, 4), Size = UDim2.new(0.7, -6, 0.4, -4) }
				)
				local SLOTS = { "optic", "muzzle", "under", "mag", "light" }
				local render: () -> ()
				local function clear(f: Instance)
					for _, ch in f:GetChildren() do
						if ch:IsA("GuiObject") then
							ch:Destroy()
						end
					end
				end
				local function guns(): { string }
					local out = {}
					for _, slot in { "primary", "secondary", "slot4", "slot5", "slot6" } do
						local id = wc and wc.state.slots[slot]
						local w = id and id ~= "" and weapons[id]
						if
							w
							and w.kind ~= "melee"
							and w.category ~= "special"
							and not table.find(out, id)
						then
							table.insert(out, id)
						end
					end
					return out
				end
				render = function()
					local keep = lower.CanvasPosition
					clear(left)
					clear(right)
					clear(lower)
					task.defer(function()
						lower.CanvasPosition = keep
					end)
					local list = guns()
					if not selected or not table.find(list, selected) then
						selected = list[1]
					end
					for i, id in list do
						C.button(left, Loc.t(weapons[id].nameKey), function()
							selected, preview = id, nil
							render()
						end, {
							Size = UDim2.new(1, -6, 0, Theme.size(38)),
							LayoutOrder = i,
							BackgroundColor3 = if id == selected
								then Theme.Color.Amber
								else Theme.Color.PanelLight,
						})
					end
					if not selected then
						C.label(right, Loc.t("gunsmith.none"), { Size = UDim2.new(1, 0, 0, 40) })
						return
					end
					local w = weapons[selected]
					local fitted = (wc and wc.state.attachments[selected]) or {}
					local base = Stats.effective(w, fitted, atts)
					local after = nil
					if preview then
						local changed = table.clone(fitted)
						changed[preview.slot] = preview.id
						after = Stats.effective(w, changed, atts)
					end
					C.label(right, Loc.t(w.nameKey), {
						Size = UDim2.new(1, 0, 0, Theme.size(28)),
						Font = Theme.font(true),
						TextColor3 = Theme.Color.Amber,
						LayoutOrder = 1,
					})
					local hint = if preview
						then Loc.t(
							if preview.id then "gunsmith.preview" else "gunsmith.previewRemove",
							{ name = if preview.id then Loc.t(atts[preview.id].nameKey) else "" }
						)
						else Loc.t("gunsmith.hint")
					C.label(right, hint, {
						Size = UDim2.new(1, 0, 0, Theme.size(22)),
						TextSize = Theme.size(14),
						TextColor3 = Theme.Color.TextDim,
						LayoutOrder = 2,
					})
					StatBars.draw(right, base, after, { LayoutOrder = 3 })
					local order = 10
					for _, slot in SLOTS do
						order += 1
						local current = fitted[slot]
						local builtin = slot == "optic" and current == nil and w.builtinOptic or nil
						C.label(
							lower,
							Loc.t("gunsmith.slot." .. slot)
								.. (
									if builtin
										then "  ·  " .. Loc.t(
											"gunsmith.builtin",
											{ name = Loc.t(atts[builtin].nameKey) }
										)
										else ""
								),
							{
								Size = UDim2.new(1, 0, 0, Theme.size(24)),
								Font = Theme.font(true),
								TextSize = Theme.size(15),
								LayoutOrder = order,
							}
						)
						local ids = {}
						for id, a in atts do
							if a.slot == slot then
								table.insert(ids, id)
							end
						end
						table.sort(ids, function(a, b)
							return atts[a].level < atts[b].level
						end)
						for _, id in ids do
							order += 1
							local a = atts[id]
							local have = profile.unlocks["att_" .. id] == true
							local on = current == id
							local row = C.row(lower, Theme.size(40), { LayoutOrder = order })
							local mark = if on then "  (" .. Loc.t("gunsmith.fitted") .. ")" else ""
							C.button(row, Loc.t(a.nameKey) .. mark, function()
								preview = { slot = slot, id = id }
								render()
							end, {
								Size = UDim2.new(0.5, 0, 1, -8),
								LayoutOrder = C.order(1),
								BackgroundColor3 = if preview and preview.id == id
									then Theme.Color.Steel
									else Theme.Color.PanelLight,
							})
							if not have then
								C.label(row, Loc.t("gunsmith.locked", { level = a.level }), {
									Size = UDim2.new(0.45, 0, 1, 0),
									LayoutOrder = C.order(2),
									TextColor3 = Theme.Color.Red,
									TextSize = Theme.size(14),
								})
							elseif on then
								C.button(row, Loc.t("gunsmith.remove"), function()
									Net.fire("AttachmentEquip", selected, slot, nil)
									preview = nil
									task.delay(0.35, render)
								end, { Size = UDim2.fromOffset(110, 30), LayoutOrder = C.order(2) })
							else
								C.button(row, Loc.t("gunsmith.fit"), function()
									Net.fire("AttachmentEquip", selected, slot, id)
									preview = nil
									task.delay(0.35, render)
								end, { Size = UDim2.fromOffset(110, 30), LayoutOrder = C.order(2) })
							end
						end
					end
				end
				render()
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
					Loc.t("op.stat.kills") .. ": " .. s.kills,
					Loc.t("op.stat.headshots") .. ": " .. s.headshots,
					Loc.t("op.stat.revives") .. ": " .. s.revives,
					Loc.t("op.stat.deaths") .. ": " .. s.deaths,
					Loc.t("op.stat.missions") .. ": " .. s.missions,
				}
				C.label(content, table.concat(lines, "\n"), {
					Size = UDim2.fromScale(1, 1),
					TextYAlignment = Enum.TextYAlignment.Top,
					TextSize = Theme.size(20),
				})
			end,
		},
	})
end
