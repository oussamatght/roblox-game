--!strict
-- Phase H3: New Game: choose one of the five slots, then the difficulty. A used slot is only replaced after its own
-- question; the server asks for the same yes (SaveCreate overwrite).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local Cards = require(Shared.UI.SlotCards)
local Registry = require(script.Parent.Parent.ControllerRegistry)

return function(ctx: any)
	local body = C.frame(ctx.root, { Size = UDim2.fromScale(1, 1) })
	local busy = false

	local function difficulty(slot: number, overwrite: boolean)
		body:ClearAllChildren()
		C.heading(body, Loc.t("save.difficulty", { n = slot }), { Size = UDim2.new(1, 0, 0, Theme.size(34)) })
		local cfg = Config.get("SaveSlots")
		for i, id in cfg.order do
			local b = C.button(body, "", function()
				if busy then
					return
				end
				busy = true
				local res = Net.invoke("SaveCreate", slot, id, overwrite)
				busy = false
				if res and res.ok then
					ctx.close()
					Registry.MainMenuController.play(true)
				else
					Registry.HUDController.toast(
						Loc.t("save.err." .. tostring(res and res.why or "busy")),
						Theme.Color.Red
					)
				end
			end, {
				Name = id,
				Position = UDim2.new((i - 1) * 0.335, 0, 0, Theme.size(50)),
				Size = UDim2.new(0.325, 0, 0, Theme.size(230)),
			})
			C.label(b, Loc.t("save.d." .. id), {
				Position = UDim2.fromOffset(10, 14),
				Size = UDim2.new(1, -20, 0, Theme.size(36)),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextSize = Theme.size(24),
				Font = Theme.font(true),
				TextColor3 = if id == cfg.default then Theme.Color.Amber else Theme.text(),
			})
			C.label(b, Loc.t("save.d." .. id .. ".d"), {
				Position = UDim2.fromOffset(14, Theme.size(62)),
				Size = UDim2.new(1, -28, 1, -Theme.size(72)),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextSize = Theme.size(16),
				TextColor3 = Theme.Color.TextDim,
			})
		end
		task.defer(C.focusFirst, body)
	end

	local function pick(res: any)
		body:ClearAllChildren()
		C.label(body, Loc.t("save.pick"), {
			Size = UDim2.new(1, 0, 0, Theme.size(28)),
			TextColor3 = Theme.Color.TextDim,
		})
		local area = C.frame(
			body,
			{ Position = UDim2.fromOffset(0, Theme.size(34)), Size = UDim2.new(1, 0, 1, -Theme.size(34)) }
		)
		Cards.build(area, res.list, res.current, function(side, v)
			if v.unknown then
				return
			end
			C.button(side, Loc.t(if v.empty then "save.begin" else "save.replace"), function()
				if v.empty then
					difficulty(v.slot, false)
				else
					C.confirm(
						body,
						Loc.t("save.replace.t", { n = v.slot }),
						Loc.t("save.replace.d"),
						function()
							difficulty(v.slot, true)
						end
					)
				end
			end, {
				Name = "Pick",
				Size = UDim2.new(0, 170, 1, 0),
				TextColor3 = if v.empty then Theme.Color.Amber else Theme.Color.TextDim,
			})
		end)
	end

	C.label(body, Loc.t("save.reading"), {
		Size = UDim2.fromScale(1, 0.3),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Color.TextDim,
	})
	task.spawn(function()
		local res = Net.invoke("SaveList")
		if body.Parent and res then
			pick(res)
		end
	end)
end
