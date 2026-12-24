--!strict
-- Phase E24 Story menu (Pause > Story): every film of the campaign, in order. A film you have seen can be replayed
-- (in the Fort; the server checks it); one you have not seen shows as locked. Prologue, then per world: the chapter
-- film, the boss's entrance, the boss's death and the victory film.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local Registry = require(script.Parent.Parent.ControllerRegistry)

return function(ctx: any)
	local seen = Net.invoke("StoryFilms") or {}
	local eco = Config.get("Ecosystems").worlds
	local list =
		C.list(ctx.root, { Size = UDim2.fromScale(1, 1), AutomaticCanvasSize = Enum.AutomaticSize.Y })
	local hint = C.label(list, Loc.t("story.hint"), {
		Size = UDim2.new(1, -8, 0, Theme.size(30)),
		LayoutOrder = 0,
		TextWrapped = true,
	})
	hint.TextColor3 = Theme.Color.Amber
	local function play(key: string)
		local res = Net.invoke("StoryReplay", key)
		if res and res.ok then
			ctx.close()
		else
			Registry.HUDController.toast(Loc.t((res and res.reason) or "story.err.busy"), Theme.Color.Red)
		end
	end
	local function row(order: number, titleText: string, films: { { string } })
		local r = C.panel(list, { Size = UDim2.new(1, -8, 0, Theme.size(78)), LayoutOrder = order })
		C.label(r, titleText, {
			Position = UDim2.fromOffset(14, 4),
			Size = UDim2.new(1, -28, 0, Theme.size(26)),
			Font = Theme.font(true),
			TextSize = Theme.size(17),
		})
		for i, f in films do
			local key, label = f[1], f[2]
			local ok = key == "intro" or seen[key] == true
			local b = C.button(r, if ok then "▶ " .. Loc.t(label) else "🔒 " .. Loc.t(label), function()
				if ok then
					play(key)
				end
			end, {
				Position = UDim2.new((i - 1) * 0.25, 14, 0, Theme.size(34)),
				Size = UDim2.new(0.25, -18, 0, Theme.size(34)),
			})
			b.Name = "Film_" .. key
			if not ok then
				b.TextColor3 = Theme.Color.TextDim
			end
		end
	end
	row(1, Loc.t("story.prologue"), { { "intro", "story.film.intro" } })
	-- E54: the manga films, four to a row
	local order = Config.get("Manga").order
	for i = 1, #order, 4 do
		local films = {}
		for j = i, math.min(i + 3, #order) do
			table.insert(films, { "manga_" .. order[j], "manga.t." .. order[j] })
		end
		row(2, Loc.t("story.manga"), films)
	end
	local camp = Config.get("Campaign")
	for n = 1, camp.finalWorld do -- E29: the game ends at world 18, whose last boss is the final boss
		local w = eco[n]
		local boss = if n == camp.finalWorld then camp.finalBoss else w.boss
		row(n + 2, string.format("%02d  %s", n, Loc.t(w.nameKey)), {
			{ "world_" .. n, "story.film.chapter" },
			{ "boss_" .. boss, "story.film.boss" },
			{ "down_" .. boss, "story.film.down" },
			{ "victory_" .. n, "story.film.victory" },
		})
	end
end
