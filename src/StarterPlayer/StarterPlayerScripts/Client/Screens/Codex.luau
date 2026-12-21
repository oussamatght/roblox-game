--!strict
-- Codex: Characters, Locations, Infected, Documents, Audio Logs, Timeline. Collected items come from the profile.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)

return function(ctx: any)
	local profile = Net.invoke("ProfileState")
	local collected = profile and profile.story.collected or {}
	local codex = Config.get("Codex")
	local tabs = {}
	for _, cat in { "characters", "locations", "infected", "documents", "audiologs", "timeline" } do
		table.insert(tabs, {
			label = Loc.t("codex." .. cat),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				for i, e in codex[cat] do
					local unlocked = e.always or collected[e.id] == true
					local row = C.panel(
						list,
						{ Size = UDim2.new(1, -8, 0, Theme.size(unlocked and 74 or 40)), LayoutOrder = i }
					)
					C.label(
						row,
						unlocked and Loc.t(e.titleKey) or Loc.t("codex.locked"),
						{
							Position = UDim2.fromOffset(10, 4),
							Size = UDim2.new(1, -20, 0, 26),
							Font = Theme.font(true),
							TextSize = Theme.size(16),
							TextColor3 = unlocked and Theme.Color.Amber or Theme.Color.TextDim,
						}
					)
					if unlocked then
						C.label(
							row,
							Loc.t(e.textKey),
							{
								Position = UDim2.fromOffset(10, 30),
								Size = UDim2.new(1, -20, 1, -34),
								TextSize = Theme.size(14),
								TextColor3 = Theme.Color.TextDim,
							}
						)
					end
				end
			end,
		})
	end
	C.tabs(ctx.root, tabs)
end
