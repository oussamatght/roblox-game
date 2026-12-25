--!strict
-- Phase H3: the five save slots as cards (New Game, Load Game). list = previews from the server (Logic/SaveSlots).
local Shared = script.Parent.Parent
local C = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)
local Loc = require(Shared.Localization)
local Slots = require(Shared.Logic.SaveSlots)
local SC = {}

local function when(at: number?): string
	if not at or at <= 0 then
		return Loc.t("save.never")
	end
	local ok, text = pcall(function()
		return DateTime.fromUnixTimestamp(at):FormatLocalTime("DD/MM/YYYY HH:mm", "en-us")
	end)
	return if ok then text else ""
end

-- buttons(card, preview) adds what can be done with the slot
function SC.build(
	parent: Instance,
	list: { any },
	current: number,
	buttons: (Frame, any) -> ()
): ScrollingFrame
	local box = C.list(parent, { Size = UDim2.fromScale(1, 1) })
	local rtl = Loc.isRtl()
	local left = if rtl then 268 else 62 -- where the words begin: after the number, or after the buttons in Arabic
	for i, v in list do
		local card = C.panel(box, {
			Name = "Slot" .. i,
			LayoutOrder = i,
			Size = UDim2.new(1, -10, 0, Theme.size(96)),
		})
		C.label(card, tostring(i), {
			Position = if rtl then UDim2.new(1, -54, 0, 0) else UDim2.fromOffset(14, 0),
			Size = UDim2.new(0, 40, 1, 0),
			TextSize = Theme.size(38),
			Font = Theme.font(true),
			TextColor3 = if i == current then Theme.Color.Amber else Theme.Color.TextDim,
		})
		local title, line, small = Loc.t("save.empty"), Loc.t("save.empty.d"), ""
		if v.unknown then
			title, line = Loc.t("save.unknown"), Loc.t("save.unknown.d")
		elseif not v.empty then
			title = Loc.t("ch." .. v.chapter .. ".card")
			line = if (v.progress or 0) >= 1
				then Loc.t("save.done", { worlds = v.worlds })
				else Loc.t("ch." .. v.chapter .. ".place") .. "  ·  " .. Loc.t(
					"save.step",
					{ n = v.step, total = v.steps }
				)
			small = Loc.t("save.line", {
				level = v.level,
				time = Slots.clock(v.time or 0),
				difficulty = Loc.t("save.d." .. v.difficulty),
				date = when(v.saved),
			})
		end
		C.label(card, title .. (if i == current and not v.empty then "   ●" else ""), {
			Position = UDim2.fromOffset(left, 6),
			Size = UDim2.new(1, -330, 0, Theme.size(28)),
			TextSize = Theme.size(20),
			Font = Theme.font(true),
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextWrapped = false,
		})
		C.label(card, line, {
			Position = UDim2.fromOffset(left, Theme.size(34)),
			Size = UDim2.new(1, -330, 0, Theme.size(24)),
			TextSize = Theme.size(16),
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextWrapped = false,
		})
		C.label(card, small, {
			Position = UDim2.fromOffset(left, Theme.size(58)),
			Size = UDim2.new(1, -330, 0, Theme.size(22)),
			TextSize = Theme.size(14),
			TextColor3 = Theme.Color.TextDim,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextWrapped = false,
		})
		if not v.empty and not v.unknown then
			C.progress(card, v.progress or 0, Theme.Color.Amber, {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, left, 1, -7),
				Size = UDim2.new(1, -330, 0, 4),
			})
		end
		local side = C.frame(card, {
			Name = "Side",
			AnchorPoint = Vector2.new(if rtl then 0 else 1, 0.5),
			Position = UDim2.new(if rtl then 0 else 1, if rtl then 12 else -12, 0.5, 0),
			Size = UDim2.new(0, 240, 0, Theme.size(44)),
		})
		local row = Instance.new("UIListLayout")
		row.FillDirection, row.Padding = Enum.FillDirection.Horizontal, UDim.new(0, 8)
		row.HorizontalAlignment = if rtl
			then Enum.HorizontalAlignment.Left
			else Enum.HorizontalAlignment.Right
		row.VerticalAlignment, row.SortOrder = Enum.VerticalAlignment.Center, Enum.SortOrder.LayoutOrder
		row.Parent = side
		buttons(side, v)
	end
	return box
end

return SC
