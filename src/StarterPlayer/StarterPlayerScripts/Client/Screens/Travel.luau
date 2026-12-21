--!strict
-- Radio Room / outpost flagpole: tactical map + fast travel to secured outposts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Map = require(script.Parent.Map)

local REASON =
	{ locked = "outpost.locked", busy = "travel.busy", combat = "travel.combat", range = "travel.range" }

return function(ctx: any)
	C.tabs(ctx.root, {
		{
			label = Loc.t("travel.title"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.new(1, 0, 1, -30) })
				local msg = C.label(
					content,
					"",
					{
						AnchorPoint = Vector2.new(0, 1),
						Position = UDim2.fromScale(0, 1),
						Size = UDim2.new(1, 0, 0, 26),
						TextColor3 = Theme.Color.Red,
					}
				)
				for i, o in Net.invoke("OutpostList") or {} do
					local row = C.row(list, Theme.size(50), { LayoutOrder = i })
					C.label(
						row,
						Loc.t(o.locKey),
						{
							Size = UDim2.new(0.55, 0, 1, 0),
							LayoutOrder = C.order(1),
							Font = Theme.font(true),
							TextColor3 = o.unlocked and Theme.text() or Theme.Color.TextDim,
						}
					)
					if o.unlocked then
						C.button(row, Loc.t("travel.go"), function()
							local ok, why = Net.invoke("Travel", o.id)
							if ok then
								ctx.close()
							else
								msg.Text = Loc.t(REASON[why or ""] or "veh.failed")
							end
						end, { Size = UDim2.fromOffset(120, 34), LayoutOrder = C.order(2) })
					else
						C.label(
							row,
							Loc.t("outpost.locked"),
							{
								Size = UDim2.new(0.35, 0, 1, 0),
								LayoutOrder = C.order(2),
								TextColor3 = Theme.Color.Red,
							}
						)
					end
				end
			end,
		},
		{
			label = Loc.t("map.title"),
			build = function(content: Frame)
				Map({ root = content, close = ctx.close })
			end,
		},
	})
end
