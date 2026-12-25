--!strict
-- Pause menu (P / gamepad Menu). Roblox reserves Escape for its own menu, so Escape only closes our screens.
-- Quick links to the main screens plus a live controls reference for the current device.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Config = require(Shared.Config)
local Net = require(Shared.Net.Client)

local function controllers(): any
	return require(script.Parent.Parent.ControllerRegistry)
end

return function(ctx: any)
	local R = controllers()
	local ui, input = R.UIController, R.InputController
	C.tabs(ctx.root, {
		{
			label = Loc.t("pause.title"),
			build = function(c: Frame)
				local l = C.list(c, { Size = UDim2.fromScale(1, 1) })
				local i = 0
				local function link(key: string, fn: () -> ())
					i += 1
					C.button(
						l,
						Loc.t(key),
						fn,
						{ Size = UDim2.new(0.5, 0, 0, Theme.size(40)), LayoutOrder = i }
					)
				end
				link("pause.resume", ctx.close)
				-- E40: rejoin a teammate after giving up while downed (gamepad reaches it here)
				if R.DeathController.rejoinLeft() > 0 then
					link("pause.rejoin", function()
						ctx.close()
						R.DeathController.rejoin()
					end)
				end
				local chapter = Players.LocalPlayer:GetAttribute("Chapter") ~= nil
				-- Phase E12: back to the main menu (the game keeps running; Continue returns you here)
				link("pause.mainMenu", function()
					R.MainMenuController.show()
				end)
				if chapter then
					-- H2: out of the story; everything found and opened stays in the save
					link("pause.leaveChapter", function()
						C.confirm(
							ctx.root,
							Loc.t("pause.leaveChapter"),
							Loc.t("pause.leaveChapter.d"),
							function()
								ctx.close()
								Net.invoke("ChapterLeave")
							end
						)
					end)
				end
				for _, screen in
					if chapter
						then { "Inventory", "JoinFriend", "Party", "Settings", "Guide" }
						else {
							"Party",
							"Guide",
							"Worlds",
							"Explorer",
							"Animals",
							"Story",
							"Operator",
							"Settings",
							"Missions",
							"Map",
							"Inventory",
							"Barracks",
							"Codex",
						}
				do
					link("pause.open." .. screen, function()
						ui.open(screen)
					end)
				end
				-- E15b: replay the intro film (story, worlds, the infected, how to play)
				link("pause.intro", function()
					ctx.close()
					task.defer(R.CutsceneController.play, "intro")
				end)
			end,
		},
		{
			label = Loc.t("pause.controls"),
			build = function(c: Frame)
				local l = C.list(c, { Size = UDim2.fromScale(1, 1) })
				local cfg = Config.get("Controls")
				C.label(l, Loc.t("pause.device." .. input.device()), {
					Size = UDim2.new(1, 0, 0, Theme.size(30)),
					LayoutOrder = 0,
					TextColor3 = Theme.Color.Amber,
				})
				for i, action in cfg.order do
					local row = C.row(l, Theme.size(30), { LayoutOrder = i })
					C.label(
						row,
						Loc.t("key." .. action),
						{ Size = UDim2.new(0.55, 0, 1, 0), LayoutOrder = C.order(1) }
					)
					local kb = input.pretty(input.keyFor(action))
					local pad = input.pretty(input.padFor(action))
					C.label(
						row,
						kb .. "   |   " .. pad,
						{ Size = UDim2.new(0.45, 0, 1, 0), LayoutOrder = C.order(2) }
					)
				end
			end,
		},
	})
end
