--!strict
-- Phase E30: weapon stat bars (Logic/WeaponStats) for the shop card and the Gunsmith. With a comparison, the part of a
-- bar an attachment adds is drawn green and the part it takes away red, so fitting a stabilizer shows its effect.
local Shared = script.Parent.Parent
local Loc = require(Shared.Localization)
local WeaponStats = require(Shared.Logic.WeaponStats)
local Theme = require(script.Parent.Theme)
local C = require(script.Parent.Components)

local SB = {}

local GAIN = Color3.fromRGB(110, 210, 90)
local LOSS = Color3.fromRGB(220, 70, 60)

local function row(parent: Instance, order: number, key: string, value: number, after: number?, text: string)
	local h = Theme.size(22)
	local r = C.frame(parent, { Size = UDim2.new(1, 0, 0, h), LayoutOrder = order, Name = "Stat_" .. key })
	C.label(r, Loc.t("stat." .. key), {
		Size = UDim2.new(0.27, 0, 1, 0),
		TextSize = Theme.size(15),
		TextColor3 = Theme.Color.TextDim,
	})
	local back = C.frame(r, {
		Position = UDim2.new(0.28, 0, 0.5, -4),
		Size = UDim2.new(0.4, 0, 0, 8),
		BackgroundTransparency = 0.35,
		BackgroundColor3 = Theme.Color.Black,
	})
	local a = after or value
	local base = math.min(value, a)
	C.frame(back, {
		Size = UDim2.fromScale(base, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Color.Amber,
		Name = "Base",
	})
	if after and math.abs(a - value) > 0.004 then
		local gain = a > value
		C.frame(back, {
			Position = UDim2.fromScale(base, 0),
			Size = UDim2.fromScale(math.abs(a - value), 1),
			BackgroundTransparency = 0,
			BackgroundColor3 = if gain then GAIN else LOSS,
			Name = if gain then "Gain" else "Loss",
		})
	end
	local delta = if after and math.abs(a - value) > 0.004
		then (if a > value then "  ▲" else "  ▼")
		else ""
	C.label(r, text .. delta, {
		Position = UDim2.new(0.7, 0, 0, 0),
		Size = UDim2.new(0.3, 0, 1, 0),
		TextSize = Theme.size(14),
		TextColor3 = if delta == "" then Theme.text() elseif a > value then GAIN else LOSS,
	})
end

-- draws the bars of `weapon` (effective stats) into `parent` (a frame; a vertical list is added). `after` = the
-- same weapon with a change (an attachment) to compare. Returns the holder frame.
function SB.draw(parent: Instance, weapon: any, after: any?, p: { [string]: any }?): Frame
	local holder = C.frame(parent, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
	for k, v in p or {} do
		(holder :: any)[k] = v
	end
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 2)
	list.Parent = holder
	if after then
		for i, b in WeaponStats.compare(weapon, after) do
			row(holder, i, b.key, b.value, b.after, b.text)
		end
	else
		for i, b in WeaponStats.bars(weapon) do
			row(holder, i, b.key, b.value, nil, b.text)
		end
	end
	return holder
end

return SB
