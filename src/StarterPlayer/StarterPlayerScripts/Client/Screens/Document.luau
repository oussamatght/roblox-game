--!strict
-- Phase H2: a paper or a recording found in a chapter, written on paper. args = { chapter, doc }
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)

return function(ctx: any)
	local a = ctx.args or {}
	local key = "ch." .. tostring(a.chapter) .. ".doc." .. tostring(a.doc)
	local ink = Color3.fromRGB(44, 38, 32)
	local paper = C.panel(ctx.root, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.72, 1),
		BackgroundColor3 = Color3.fromRGB(218, 208, 182),
		BackgroundTransparency = 0,
	})
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(620, 2000)
	limit.Parent = paper
	local list = C.list(paper, { Position = UDim2.fromOffset(28, 20), Size = UDim2.new(1, -56, 1, -40) })
	C.label(list, Loc.t(key .. ".t"), {
		LayoutOrder = 1,
		Size = UDim2.new(1, -12, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextColor3 = Color3.fromRGB(110, 34, 26),
		TextSize = Theme.size(23),
		Font = Theme.font(true),
	})
	C.label(list, Loc.t(key), {
		LayoutOrder = 2,
		Size = UDim2.new(1, -12, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextColor3 = ink,
		TextSize = Theme.size(19),
		LineHeight = 1.18,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
end
