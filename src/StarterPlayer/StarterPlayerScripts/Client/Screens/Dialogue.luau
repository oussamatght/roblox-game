--!strict
-- Phase E8: conversation with a Fort NPC. args = node from DialogueService { npc, nameKey, line, args, choices, mission }.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Voice = require(Shared.UI.Voice)

local function render(ctx: any, node: any)
	ctx.root:ClearAllChildren()
	if not node then
		Voice.stop()
		ctx.close()
		return
	end
	Voice.say(node.line, { speaker = node.npc, args = node.args }) -- E15b: NPCs speak their line
	C.heading(ctx.root, Loc.t(node.nameKey), { Size = UDim2.new(1, 0, 0, 36) })
	C.label(ctx.root, Loc.t(node.line, node.args), {
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 0.45, -44),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = Theme.size(18),
	})
	local list = C.list(ctx.root, { Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(1, 0.5) })
	local order = 0
	if node.mission then
		order += 1
		C.button(list, Loc.t("dlg.brief"), function()
			ctx.open("Missions", { brief = node.mission })
		end, { Size = UDim2.new(1, 0, 0, Theme.size(40)), LayoutOrder = order })
	end
	for i, key in node.choices do
		order += 1
		C.button(list, Loc.t(key), function()
			render(ctx, Net.invoke("DialogueChoose", i))
		end, { Size = UDim2.new(1, 0, 0, Theme.size(40)), LayoutOrder = order })
	end
end

return function(ctx: any)
	render(ctx, ctx.args)
end
