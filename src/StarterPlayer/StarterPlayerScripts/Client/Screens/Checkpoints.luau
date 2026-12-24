--!strict
-- Phase E65: the checkpoint flags of all worlds (opened by holding the prompt of a flag). Four per world: found ones
-- have a Travel button, the others only say what kind of place they stand at. The server checks every trip again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)

return function(ctx: any)
	local flags = Net.invoke("CheckpointList") or {}
	local zones = Config.get("Zones")
	local zoneOf: { [number]: string } = {}
	for _, s in Config.get("Wonders").sites do
		zoneOf[s.world] = s.zone
	end
	local found = 0
	local byWorld: { [number]: { any } } = {}
	for _, f in flags do
		found += f.found and 1 or 0
		byWorld[f.world] = byWorld[f.world] or {}
		table.insert(byWorld[f.world], f)
	end
	C.heading(ctx.root, Loc.t("checkpoint.title", { n = found, total = #flags }), {
		Size = UDim2.new(1, -110, 0, Theme.size(30)),
	})
	local msg = C.label(ctx.root, Loc.t("checkpoint.hint"), {
		Position = UDim2.fromOffset(0, Theme.size(32)),
		Size = UDim2.new(1, 0, 0, Theme.size(40)),
		TextWrapped = true,
		TextColor3 = Theme.Color.TextDim,
	})
	local top = Theme.size(76)
	local list = C.list(ctx.root, {
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -top),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	})
	local rowH = Theme.size(92)
	for w, group in byWorld do
		local open = group[1].open
		local row = C.panel(list, { Size = UDim2.new(1, -8, 0, rowH), LayoutOrder = w })
		row.Name = "World" .. w
		C.label(row, string.format("%02d  %s", w, Loc.t(zones[zoneOf[w]].nameKey)), {
			Position = UDim2.fromOffset(12, 4),
			Size = UDim2.new(1, -24, 0, Theme.size(26)),
			Font = Theme.font(true),
			TextColor3 = open and Theme.text() or Theme.Color.TextDim,
		})
		for i, f in group do
			local here = ctx.args == f.id
			local go = f.found and open and not here
			local col = if Loc.isRtl() then #group - i else i - 1
			local b = C.button(
				row,
				Loc.t(f.nameKey) .. (if here then "  ◉" elseif f.found then "" else "  ?"),
				function()
					if not go then
						msg.Text = Loc.t(if here then "checkpoint.err.here" else "checkpoint.err.unfound")
						msg.TextColor3 = Theme.Color.Amber
						return
					end
					local res = Net.invoke("CheckpointTravel", f.id)
					if res and res.ok then
						ctx.close()
					else
						msg.Text = Loc.t("checkpoint.err." .. (res and res.reason or "cooldown"))
						msg.TextColor3 = Theme.Color.Red
					end
				end,
				{
					Position = UDim2.new(col / #group, 10, 0, Theme.size(36)),
					Size = UDim2.new(1 / #group, -18, 0, Theme.size(44)),
					TextWrapped = true,
					TextSize = Theme.size(14),
				}
			)
			b.Name = "Flag_" .. f.kind
			b.TextColor3 = if here
				then Theme.Color.Amber
				elseif go then Theme.Color.Green
				else Theme.Color.TextDim
		end
	end
end
