--!strict
-- Campaign world catalog (Phase E20, E23): the 20 worlds in order with their status, recommended level, main-mission
-- progress, infected, the weapons / attachments each world unlocks, and two buttons: Travel (teleport to an unlocked
-- world) and Trial (its Proving Ground). Everything is decided by the server; this screen never unlocks anything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local Registry = require(script.Parent.Parent.ControllerRegistry)

local function say(ok: boolean, why: string?)
	if not ok then
		Registry.HUDController.toast(Loc.t(why or "travel.err.unknown"), Theme.Color.Red)
	end
end

return function(ctx: any)
	local res = Net.invoke("WorldProgressionRequest") or {}
	local worlds = res.worlds or {}
	local eco = Config.get("Ecosystems").worlds
	local weapons, atts = Config.get("Weapons"), Config.get("Attachments")
	local list =
		C.list(ctx.root, { Size = UDim2.fromScale(1, 1), AutomaticCanvasSize = Enum.AutomaticSize.Y })
	local hint = C.label(
		list,
		Loc.t(if res.travelAnywhere then "travel.anywhere" else "travel.points"),
		{ Size = UDim2.new(1, -8, 0, Theme.size(40)), LayoutOrder = -1, TextWrapped = true }
	)
	hint.TextColor3 = Theme.Color.Amber
	local fort = C.button(list, Loc.t("travel.fort"), function()
		local ok, why = Net.invoke("WorldTravel", 0)
		if ok then
			ctx.close()
		end
		say(ok, why and (if string.find(why, ".", 1, true) then why else "travel.err." .. why))
	end, { Size = UDim2.new(0, 260, 0, Theme.size(36)), LayoutOrder = 0 })
	fort.Name = "TravelFort"
	local rowH = Theme.size(124)
	for i, world in worlds do
		local e = eco[world.id]
		local open = world.unlocked or world.completed
		local row = C.panel(list, { Size = UDim2.new(1, -8, 0, rowH), LayoutOrder = i })
		local strip = C.frame(row, {
			Size = UDim2.new(0, 5, 1, 0),
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.fromRGB(e.glow[1], e.glow[2], e.glow[3]),
		})
		strip.BorderSizePixel = 0
		C.label(row, string.format("%02d  %s", world.id, Loc.t(world.nameKey)), {
			Position = UDim2.fromOffset(16, 4),
			Size = UDim2.new(0.6, 0, 0, Theme.size(26)),
			Font = Theme.font(true),
			TextSize = Theme.size(18),
			TextColor3 = open and Theme.text() or Theme.Color.TextDim,
		})
		-- recommended level · main missions done / needed (or "boss in the Proving Ground") · region or trial
		local progress = if world.missionsNeed > 0
			then Loc.t("world.missions", { done = world.missionsDone, need = world.missionsNeed })
			else Loc.t("world.trialOnly")
		C.label(row, Loc.t("world.level", { level = world.level }) .. "  ·  " .. progress, {
			Position = UDim2.fromOffset(16, Theme.size(28)),
			Size = UDim2.new(1, -210, 0, Theme.size(20)),
			TextSize = Theme.size(13),
			TextColor3 = Theme.Color.TextDim,
		})
		local names = {}
		for _, c in e.creatures do
			if c.signature then
				table.insert(names, Loc.t("zombie." .. c.id))
			end
		end
		table.insert(names, Loc.t("zombie." .. e.boss))
		C.label(row, Loc.t("world.infected") .. "  " .. table.concat(names, "  ·  "), {
			Position = UDim2.fromOffset(16, Theme.size(50)),
			Size = UDim2.new(1, -210, 0, Theme.size(22)),
			TextSize = Theme.size(13),
			TextColor3 = Theme.Color.Red,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		local gear = {}
		for _, id in world.weapons do
			local w = weapons[id]
			table.insert(gear, w and Loc.t(w.nameKey) or id)
		end
		for _, id in world.attachments do
			local a = atts[id]
			table.insert(gear, a and Loc.t(a.nameKey) or id)
		end
		C.label(
			row,
			Loc.t("world.unlocks") .. "  " .. (if #gear > 0 then table.concat(gear, "  ·  ") else "—"),
			{
				Position = UDim2.fromOffset(16, Theme.size(74)),
				Size = UDim2.new(1, -210, 0, Theme.size(40)),
				TextSize = Theme.size(13),
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextColor3 = Theme.Color.Amber,
			}
		)
		local status = if world.completed then "done" elseif open then "open" else "locked"
		C.label(row, Loc.t("world.status." .. status), {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 6),
			Size = UDim2.fromOffset(170, Theme.size(24)),
			TextXAlignment = if Loc.isRtl() then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
			TextSize = Theme.size(13),
			TextColor3 = if world.completed
				then Theme.Color.Green
				elseif open then Theme.Color.Amber
				else Theme.Color.TextDim,
		})
		if open then
			local travel = C.button(row, Loc.t("travel.go"), function()
				local ok, why = Net.invoke("WorldTravel", world.id)
				if ok then
					ctx.close()
				end
				say(ok, why and (if string.find(why, ".", 1, true) then why else "travel.err." .. why))
			end, {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -12, 1, -Theme.size(52)),
				Size = UDim2.fromOffset(170, Theme.size(36)),
			})
			travel.Name = "Travel" .. world.id
			C.button(row, Loc.t("trial.enter"), function()
				local ok, why = Net.invoke("TrialEnter", world.id)
				if ok then
					ctx.close()
				end
				say(ok, why or "trial.locked")
			end, {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -12, 1, -8),
				Size = UDim2.fromOffset(170, Theme.size(36)),
			})
		end
	end
end
