--!strict
-- Firing range terminal (Phase E4): start a timed drill (Range upgrade tier 1) or the elite drill (tier 2: faster
-- targets, headshots x4). The drill itself runs in the world; FortHUDController shows its timer and score.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)

local REASON = { tier = "drill.needTier", range = "shop.range", busy = "drill.busy" }

return function(ctx: any)
	local d = Config.get("FortDefense").drill
	local tier = Players.LocalPlayer:GetAttribute("Base_range") or 0
	C.heading(ctx.root, Loc.t("drill.title"), { Size = UDim2.new(1, -110, 0, 34) })
	local body = C.list(ctx.root, { Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 1, -44) })
	local order = 0
	local function text(s: string, color: Color3?)
		order += 1
		local row = C.row(body, Theme.size(30), { LayoutOrder = order })
		C.label(
			row,
			s,
			{ Size = UDim2.fromScale(1, 1), TextColor3 = color or Theme.text(), TextWrapped = true }
		)
	end
	text(Loc.t("drill.desc", { s = d.seconds, min = d.minScore, xp = d.rewardXp, credits = d.rewardCredits }))
	text(
		Loc.t("drill.score", { n = Players.LocalPlayer:GetAttribute("RangeScore") or 0 }),
		Theme.Color.TextDim
	)
	order += 1
	local msg = C.label(
		body,
		"",
		{ Size = UDim2.new(1, 0, 0, Theme.size(28)), LayoutOrder = 100, TextColor3 = Theme.Color.Red }
	)
	for i, elite in { false, true } do
		local need = elite and d.eliteTier or 1
		local row = C.row(body, Theme.size(52), { LayoutOrder = order + i })
		C.label(row, Loc.t(elite and "drill.elite" or "drill.standard"), {
			Size = UDim2.new(0.55, 0, 1, 0),
			LayoutOrder = C.order(1),
			Font = Theme.font(true),
			TextColor3 = tier >= need and Theme.text() or Theme.Color.TextDim,
		})
		if tier >= need then
			C.button(row, Loc.t("drill.start"), function()
				local r = Net.invoke("RangeDrill", elite)
				if r and r.ok then
					ctx.close()
				else
					msg.Text = Loc.t(REASON[r and r.reason or ""] or "veh.failed", { n = need })
				end
			end, { Size = UDim2.fromOffset(Theme.size(150), 36), LayoutOrder = C.order(2) })
		else
			C.label(
				row,
				Loc.t("drill.needTier", { n = need }),
				{ Size = UDim2.new(0.4, 0, 1, 0), LayoutOrder = C.order(2), TextColor3 = Theme.Color.Red }
			)
		end
	end
end
