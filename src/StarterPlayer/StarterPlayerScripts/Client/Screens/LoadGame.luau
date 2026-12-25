--!strict
-- Phase H3: Load Game: play or delete one of the five saves. Deleting asks twice.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Cards = require(Shared.UI.SlotCards)
local Registry = require(script.Parent.Parent.ControllerRegistry)

return function(ctx: any)
	local body = C.frame(ctx.root, { Size = UDim2.fromScale(1, 1) })
	local busy = false
	local show: (any) -> ()
	local function call(name: string, ...: any): any
		if busy then
			return nil
		end
		busy = true
		local res = Net.invoke(name, ...)
		busy = false
		if not res or not res.ok then
			Registry.HUDController.toast(
				Loc.t("save.err." .. tostring(res and res.why or "busy")),
				Theme.Color.Red
			)
		end
		return res
	end
	function show(res: any)
		body:ClearAllChildren()
		Cards.build(body, res.list, res.current, function(side, v)
			if v.empty or v.unknown then
				return
			end
			if v.slot ~= res.current then
				C.button(side, Loc.t("save.delete"), function()
					C.confirm(body, Loc.t("save.delete.t", { n = v.slot }), Loc.t("save.delete.d"), function()
						task.defer(
							C.confirm,
							body,
							Loc.t("save.delete.t2", { n = v.slot }),
							Loc.t("save.delete.d2"),
							function()
								local r = call("SaveDelete", v.slot, true)
								if r and body.Parent then
									show(r)
								end
							end
						)
					end)
				end, {
					Name = "Delete",
					LayoutOrder = 1,
					Size = UDim2.new(0, 90, 1, 0),
					TextColor3 = Theme.Color.Red,
					TextSize = Theme.size(15),
				})
			end
			C.button(side, Loc.t("save.play"), function()
				local r = call("SaveUse", v.slot)
				if r and r.ok then
					ctx.close()
					Registry.MainMenuController.play(v.slot ~= res.current)
				end
			end, {
				Name = "Play",
				LayoutOrder = 2,
				Size = UDim2.new(0, 130, 1, 0),
				TextColor3 = Theme.Color.Amber,
			})
		end)
		task.defer(C.focusFirst, body)
	end
	C.label(body, Loc.t("save.reading"), {
		Size = UDim2.fromScale(1, 0.3),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Color.TextDim,
	})
	task.spawn(function()
		local res = Net.invoke("SaveList")
		if body.Parent and res then
			show(res)
		end
	end)
end
