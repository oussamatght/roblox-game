--!strict
-- Phase E35 "How to play" (production brief: a clear guide for new players). The owner asked earlier for no forced
-- tutorial, so this is a guide you open (main menu, Pause, first-deploy hint), never a blocking step-by-step.
-- Topics and their lines live in the language files (guide.<topic>.<n>); the controls tab shows the keys of the
-- device in use, from Config/Controls via InputController.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)

-- topic -> number of lines (guide.<topic>.1 .. n)
local TOPICS = {
	{ id = "move", lines = 4 },
	{ id = "weapons", lines = 5 },
	{ id = "ammo", lines = 4 },
	{ id = "missions", lines = 4 },
	{ id = "worlds", lines = 4 },
	{ id = "squad", lines = 5 },
	{ id = "vehicles", lines = 5 }, -- E38 (owner: "how do I buy vehicles and give them ammo")
}

return function(ctx: any)
	local tabs = {}
	for _, topic in TOPICS do
		table.insert(tabs, {
			label = Loc.t("guide." .. topic.id),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				C.heading(list, Loc.t("guide." .. topic.id .. ".title"), {
					Size = UDim2.new(1, 0, 0, Theme.size(34)),
					TextColor3 = Theme.Color.Amber,
					LayoutOrder = 0,
				})
				for i = 1, topic.lines do
					local row = C.panel(list, { Size = UDim2.new(1, -8, 0, 0), LayoutOrder = i })
					row.AutomaticSize = Enum.AutomaticSize.Y
					local pad = Instance.new("UIPadding")
					pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
					pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
					pad.Parent = row
					C.label(row, "•  " .. Loc.t("guide." .. topic.id .. "." .. i), {
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						TextWrapped = true,
						TextSize = Theme.size(17),
					})
				end
				if topic.id == "move" then
					C.button(list, Loc.t("guide.controls"), function()
						ctx.open("Pause")
					end, { Size = UDim2.new(0.5, 0, 0, Theme.size(40)), LayoutOrder = 99 })
				end
				if topic.id == "squad" then
					C.button(list, Loc.t("pause.open.Party"), function()
						ctx.open("Party")
					end, {
						Size = UDim2.new(0.5, 0, 0, Theme.size(40)),
						LayoutOrder = 99,
						BackgroundColor3 = Theme.Color.Amber:Lerp(Theme.Color.PanelLight, 0.35),
					})
				end
			end,
		})
	end
	C.tabs(ctx.root, tabs)
end
