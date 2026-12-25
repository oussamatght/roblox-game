--!strict
-- Phase H5: the stories of friends and party members that can be joined now, in this server and in others
-- (StoryLinkService). A guest plays in the host's save; the own save only gets the own reward.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Registry = require(script.Parent.Parent.ControllerRegistry)

return function(ctx: any)
	local me = Players.LocalPlayer
	local rtl = Loc.isRtl()
	local words = if rtl then 190 else Theme.size(64) + 26 -- where the words of a card begin
	local body = C.frame(ctx.root, { Size = UDim2.fromScale(1, 1) })
	C.label(body, Loc.t("join.hint"), {
		Position = UDim2.fromOffset(if rtl then 390 else 0, 0),
		Size = UDim2.new(1, -400, 0, Theme.size(44)),
		TextColor3 = Theme.Color.TextDim,
		TextSize = Theme.size(16),
	})
	local area = C.frame(
		body,
		{ Position = UDim2.fromOffset(0, Theme.size(52)), Size = UDim2.new(1, 0, 1, -Theme.size(52)) }
	)
	local load: () -> ()
	C.button(body, Loc.t("join.invite"), function()
		pcall(function()
			SocialService:PromptGameInvite(me)
		end)
	end, {
		AnchorPoint = Vector2.new(if rtl then 0 else 1, 0),
		Position = UDim2.new(if rtl then 0 else 1, if rtl then 130 else -130, 0, 0),
		Size = UDim2.fromOffset(230, Theme.size(38)),
		TextColor3 = Theme.Color.Amber,
	})
	C.button(body, Loc.t("join.refresh"), function()
		load()
	end, {
		AnchorPoint = Vector2.new(if rtl then 0 else 1, 0),
		Position = UDim2.fromScale(if rtl then 0 else 1, 0),
		Size = UDim2.fromOffset(120, Theme.size(38)),
	})

	local function rows(list: { any })
		area:ClearAllChildren()
		if #list == 0 then
			C.label(area, Loc.t("join.none"), {
				Name = "None",
				Size = UDim2.new(1, 0, 0, Theme.size(120)),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Theme.Color.TextDim,
			})
			return
		end
		local box = C.list(area, { Size = UDim2.fromScale(1, 1) })
		for i, s in list do
			local card = C.panel(box, {
				Name = "Story" .. s.id,
				LayoutOrder = i,
				Size = UDim2.new(1, -10, 0, Theme.size(84)),
			})
			local img = Instance.new("ImageLabel")
			img.Size, img.Position =
				UDim2.fromOffset(Theme.size(64), Theme.size(64)), UDim2.fromOffset(12, 10)
			img.BackgroundColor3, img.BorderSizePixel = Theme.Color.Black, 0
			img.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", s.id)
			img.Parent = card
			C.label(card, s.name, {
				Position = UDim2.fromOffset(words, 8),
				Size = UDim2.new(1, -330, 0, Theme.size(26)),
				Font = Theme.font(true),
				TextSize = Theme.size(19),
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			C.label(
				card,
				Loc.t("ch." .. s.chapter .. ".card") .. "  ·  " .. Loc.t("ch." .. s.chapter .. ".place"),
				{
					Position = UDim2.fromOffset(words, Theme.size(34)),
					Size = UDim2.new(1, -330, 0, Theme.size(22)),
					TextSize = Theme.size(15),
					TextTruncate = Enum.TextTruncate.AtEnd,
					TextWrapped = false,
				}
			)
			C.label(
				card,
				Loc.t("join.line", {
					n = s.players,
					max = s.max,
					difficulty = Loc.t("save.d." .. s.difficulty),
					percent = math.floor(s.progress * 100 + 0.5),
					where = Loc.t(if s.here then "join.here" else "join.other"),
				}),
				{
					Position = UDim2.fromOffset(words, Theme.size(56)),
					Size = UDim2.new(1, -330, 0, Theme.size(20)),
					TextSize = Theme.size(14),
					TextColor3 = Theme.Color.TextDim,
				}
			)
			local full = s.players >= s.max
			C.button(card, Loc.t(if full then "join.full" else "join.join"), function()
				if full then
					return
				end
				local res = Net.invoke("StoryJoin", s.id)
				if res and res.ok then
					ctx.close()
					Registry.MainMenuController.hide()
				else
					Registry.HUDController.toast(
						Loc.t("ch.left." .. tostring(res and res.why or "gone")),
						Theme.Color.Red
					)
				end
			end, {
				Name = "Join",
				AnchorPoint = Vector2.new(if rtl then 0 else 1, 0.5),
				Position = UDim2.new(if rtl then 0 else 1, if rtl then 14 else -14, 0.5, 0),
				Size = UDim2.fromOffset(150, Theme.size(44)),
				TextColor3 = if full then Theme.Color.TextDim else Theme.Color.Amber,
			})
		end
	end
	function load()
		area:ClearAllChildren()
		C.label(area, Loc.t("join.search"), {
			Size = UDim2.new(1, 0, 0, Theme.size(120)),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Theme.Color.TextDim,
		})
		task.spawn(function()
			-- friends who play this game right now, as Roblox tells it; the server checks the friendship again
			local ids = {}
			pcall(function()
				for _, f in (me :: any):GetFriendsOnlineAsync(50) do
					if f.GameId and #ids < 20 then
						table.insert(ids, f.VisitorId)
					end
				end
			end)
			local list = Net.invoke("StoryFriends", ids)
			if area.Parent then
				rows(list or {})
			end
		end)
	end
	load()
end
