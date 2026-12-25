--!strict
-- Phase H2: the captain's safe. The code is checked by the server (ChapterCode).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)

return function(ctx: any)
	local typed, busy = "", false
	local box = C.frame(ctx.root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(280, 380),
	})
	local show = C.label(box, "- - - -", {
		Size = UDim2.new(1, 0, 0, 56),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 40,
		Font = Enum.Font.Code,
		TextColor3 = Color3.fromRGB(120, 230, 150),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(14, 24, 18),
	})
	local hint = C.label(box, Loc.t("ch.safe.hint"), {
		Position = UDim2.fromOffset(0, 334),
		Size = UDim2.new(1, 0, 0, 46),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Color.TextDim,
		TextSize = Theme.size(15),
	})
	local function draw()
		local out = {}
		for i = 1, 4 do
			out[i] = if i <= #typed then string.sub(typed, i, i) else "-"
		end
		show.Text = table.concat(out, " ")
	end
	local function press(k: string)
		if busy then
			return
		end
		if k == "C" then
			typed = ""
		elseif #typed < 4 then
			typed ..= k
		end
		draw()
		if #typed == 4 then
			busy = true
			local res = Net.invoke("ChapterCode", typed)
			if res and res.ok then
				ctx.close()
				return
			end
			if hint.Parent then
				hint.Text, hint.TextColor3 = Loc.t("ch.safe.wrong"), Theme.Color.Red
				task.wait(0.6)
				typed, busy = "", false
				draw()
			end
		end
	end
	for i, k in { "1", "2", "3", "4", "5", "6", "7", "8", "9", "C", "0" } do
		C.button(box, k, function()
			press(k)
		end, {
			Position = UDim2.fromOffset(((i - 1) % 3) * 95, 68 + math.floor((i - 1) / 3) * 66),
			Size = UDim2.fromOffset(88, 58),
			TextSize = 26,
			Font = Enum.Font.Code,
		})
	end
end
