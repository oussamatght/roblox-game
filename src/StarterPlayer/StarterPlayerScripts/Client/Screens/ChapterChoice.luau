--!strict
-- Phase H2: what happens to Ines. Only the host's answer counts (ChapterChoice).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)

return function(ctx: any)
	local box = C.frame(ctx.root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.new(0.8, 0, 0, Theme.size(330)),
	})
	C.label(box, Loc.t("ch.Station.ask"), {
		Size = UDim2.new(1, 0, 0, Theme.size(110)),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(20),
	})
	for i, k in { "take", "leave" } do
		local b = C.button(box, "", function()
			local res = Net.invoke("ChapterChoice", k == "take")
			if res and res.ok then
				ctx.close()
			end
		end, {
			Name = k,
			Position = UDim2.new((i - 1) * 0.51, 0, 0, Theme.size(120)),
			Size = UDim2.new(0.49, 0, 0, Theme.size(190)),
		})
		C.label(b, Loc.t("ch.Station.ask." .. k), {
			Position = UDim2.fromOffset(12, 10),
			Size = UDim2.new(1, -24, 0, Theme.size(40)),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = Theme.size(21),
			TextColor3 = Theme.Color.Amber,
			Font = Theme.font(true),
		})
		C.label(b, Loc.t("ch.Station.ask." .. k .. ".d"), {
			Position = UDim2.fromOffset(14, Theme.size(56)),
			Size = UDim2.new(1, -28, 1, -Theme.size(64)),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextSize = Theme.size(16),
			TextColor3 = Theme.Color.TextDim,
		})
	end
end
