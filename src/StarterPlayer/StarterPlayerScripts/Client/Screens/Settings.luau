--!strict
-- Settings: gameplay (sensitivity, invert, FOV, hold/toggle), audio, graphics, accessibility, controls (rebinding with
-- conflict swap + reset, gamepad reference column), language.
local UserInputService = game:GetService("UserInputService")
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

local function toggle(list: Instance, i: number, label: string, get: () -> boolean, set: (boolean) -> ())
	local row = C.row(list, Theme.size(44), { LayoutOrder = i })
	C.label(row, label, { Size = UDim2.new(0.6, 0, 1, 0), LayoutOrder = C.order(1) })
	local b: TextButton
	b = C.button(row, get() and Loc.t("common.on") or Loc.t("common.off"), function()
		set(not get())
		b.Text = get() and Loc.t("common.on") or Loc.t("common.off")
	end, { Size = UDim2.fromOffset(100, 32), LayoutOrder = C.order(2) })
end

local function slider(
	list: Instance,
	i: number,
	label: string,
	min: number,
	max: number,
	step: number,
	get: () -> number,
	set: (number) -> ()
)
	local row = C.row(list, Theme.size(44), { LayoutOrder = i })
	C.label(row, label, { Size = UDim2.new(0.5, 0, 1, 0), LayoutOrder = C.order(1) })
	local val = C.label(row, string.format("%.2f", get()), {
		Size = UDim2.fromOffset(60, 30),
		LayoutOrder = C.order(2),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	C.button(row, "−", function()
		set(math.max(min, get() - step))
		val.Text = string.format("%.2f", get())
	end, { Size = UDim2.fromOffset(40, 32), LayoutOrder = C.order(3) })
	C.button(row, "+", function()
		set(math.min(max, get() + step))
		val.Text = string.format("%.2f", get())
	end, { Size = UDim2.fromOffset(40, 32), LayoutOrder = C.order(4) })
end

local function choice(
	list: Instance,
	i: number,
	label: string,
	options: { string },
	get: () -> string,
	set: (string) -> (),
	display: ((string) -> string)?
)
	local row = C.row(list, Theme.size(44), { LayoutOrder = i })
	C.label(row, label, { Size = UDim2.new(0.5, 0, 1, 0), LayoutOrder = C.order(1) })
	local show = display
		or function(v: string): string
			return if Loc.has("set.v." .. v) then Loc.t("set.v." .. v) else v
		end
	local b: TextButton
	b = C.button(row, show(get()), function()
		local idx = table.find(options, get()) or 1
		set(options[idx % #options + 1])
		b.Text = show(get())
	end, { Size = UDim2.fromOffset(130, 32), LayoutOrder = C.order(2) })
end

return function(ctx: any)
	local R = controllers()
	local S, input = R.SettingsController, R.InputController
	local ctl = Config.get("Controls")
	C.tabs(ctx.root, {
		{
			label = Loc.t("set.gameplay"),
			build = function(c: Frame)
				local l = C.list(c, { Size = UDim2.fromScale(1, 1) })
				choice(l, 1, Loc.t("set.language"), Loc.languages(), function()
					return S.get("lang")
				end, function(v)
					S.set("lang", v)
				end, function(v)
					return Loc.t("lang." .. v)
				end)
				slider(l, 2, Loc.t("set.sens"), 0.2, 3, 0.1, function()
					return S.get("sens")
				end, function(v)
					S.set("sens", v)
				end)
				toggle(l, 3, Loc.t("set.toggleAim"), function()
					return S.get("toggleAim")
				end, function(v)
					S.set("toggleAim", v)
				end)
				toggle(l, 4, Loc.t("set.aimAssist"), function()
					return S.get("aimAssist")
				end, function(v)
					S.set("aimAssist", v)
				end)
				toggle(l, 5, Loc.t("set.crosshair"), function()
					return S.get("crosshair")
				end, function(v)
					S.set("crosshair", v)
				end)
				choice(
					l,
					6,
					Loc.t("set.flightAssist"),
					{ "mouse", "beginner", "normal", "expert" },
					function()
						return S.get("flightAssist")
					end,
					function(v)
						S.set("flightAssist", v)
					end,
					function(v: string): string
						return Loc.t("set.assist." .. v)
					end
				)
				slider(l, 7, Loc.t("set.padSens"), 0.2, 3, 0.1, function()
					return S.get("padSens")
				end, function(v)
					S.set("padSens", v)
				end)
				toggle(l, 8, Loc.t("set.invertY"), function()
					return S.get("invertY")
				end, function(v)
					S.set("invertY", v)
				end)
				slider(l, 9, Loc.t("set.fov"), ctl.fovMin, ctl.fovMax, 5, function()
					return S.get("fov")
				end, function(v)
					S.set("fov", v)
				end)
				choice(l, 1, Loc.t("set.view"), { "first", "third" }, function()
					return S.get("view")
				end, function(v)
					S.set("view", v)
				end)
				choice(l, 10, Loc.t("set.sprintMode"), { "hold", "toggle" }, function()
					return S.get("sprintMode")
				end, function(v)
					S.set("sprintMode", v)
				end)
				choice(l, 11, Loc.t("set.crouchMode"), { "hold", "toggle" }, function()
					return S.get("crouchMode")
				end, function(v)
					S.set("crouchMode", v)
				end)
				-- Phase E9: server death rules (shown to everyone; only Studio / the private server owner can change them)
				local rules = Net.invoke("CoopRules")
				if rules then
					local row = C.row(l, Theme.size(44), { LayoutOrder = 12 })
					C.label(
						row,
						Loc.t("coop.deathRules"),
						{ Size = UDim2.new(0.5, 0, 1, 0), LayoutOrder = C.order(1) }
					)
					local desc = C.label(l, "", {
						Size = UDim2.new(1, 0, 0, Theme.size(40)),
						LayoutOrder = 13,
						TextColor3 = Theme.Color.TextDim,
						TextSize = Theme.size(13),
						TextWrapped = true,
					})
					local b: TextButton
					local function show()
						b.Text = Loc.t("coop.mode." .. rules.mode)
						desc.Text = Loc.t("coop.mode." .. rules.mode .. ".d")
							.. (rules.canSet and "" or ("  " .. Loc.t("coop.ownerOnly")))
					end
					b = C.button(row, "", function()
						if not rules.canSet then
							return
						end
						local i = table.find(rules.order, rules.mode) or 1
						local nextMode = rules.order[i % #rules.order + 1]
						local r = Net.invoke("CoopRules", nextMode)
						if r and r.ok then
							rules.mode = nextMode
						end
						show()
					end, { Size = UDim2.fromOffset(130, 32), LayoutOrder = C.order(2) })
					show()
				end
			end,
		},
		{
			label = Loc.t("set.audio"),
			build = function(c: Frame)
				local l = C.list(c, { Size = UDim2.fromScale(1, 1) })
				for i, k in { "master", "music", "sfx", "voice" } do
					slider(l, i, Loc.t("set." .. k), 0, 1, 0.1, function()
						return S.get(k)
					end, function(v)
						S.set(k, v)
					end)
				end
			end,
		},
		{
			label = Loc.t("set.graphics"),
			build = function(c: Frame)
				local l = C.list(c, { Size = UDim2.fromScale(1, 1) })
				-- H6: presets; Auto also says which one it is using now
				choice(l, 1, Loc.t("set.quality"), Config.get("Graphics").order, function()
					return S.get("graphics")
				end, function(v)
					S.set("graphics", v)
				end, function(v: string): string
					local name = Loc.t("set.v." .. v)
					return if v == "auto"
						then name .. " · " .. Loc.t("set.v." .. R.GraphicsController.current())
						else name
				end)
				-- Phase E12: interface size on top of the automatic screen-size scale
				local us = Config.get("Interface").uiScale
				slider(l, 2, Loc.t("set.uiScale"), us.userMin, us.userMax, us.userStep, function()
					return S.get("uiScale")
				end, function(v)
					S.set("uiScale", v)
				end)
				-- Phase E14: show / hide the round minimap
				toggle(l, 3, Loc.t("set.minimap"), function()
					return S.get("minimap")
				end, function(v)
					S.set("minimap", v)
				end)
				toggle(l, 4, Loc.t("set.skyBeams"), function()
					return S.get("skyBeams")
				end, function(v)
					S.set("skyBeams", v)
				end)
				toggle(l, 5, Loc.t("set.missionBeam"), function()
					return S.get("missionBeam")
				end, function(v)
					S.set("missionBeam", v)
				end)
				toggle(l, 6, Loc.t("set.guideTrail"), function()
					return S.get("guideTrail")
				end, function(v)
					S.set("guideTrail", v)
				end)
			end,
		},
		{
			label = Loc.t("set.access"),
			build = function(c: Frame)
				local l = C.list(c, { Size = UDim2.fromScale(1, 1) })
				toggle(l, 1, Loc.t("set.subtitles"), function()
					return S.get("subtitles")
				end, function(v)
					S.set("subtitles", v)
				end)
				slider(l, 2, Loc.t("set.textScale"), 0.8, 1.6, 0.1, function()
					return S.get("textScale")
				end, function(v)
					S.set("textScale", v)
				end)
				choice(l, 3, Loc.t("set.colorblind"), { "none", "protan", "deutan", "tritan" }, function()
					return S.get("colorblind")
				end, function(v)
					S.set("colorblind", v)
				end)
				slider(l, 4, Loc.t("set.shake"), 0, 1, 0.25, function()
					return S.get("shake")
				end, function(v)
					S.set("shake", v)
				end)
				slider(l, 5, Loc.t("set.flash"), 0, 1, 0.25, function()
					return S.get("flash")
				end, function(v)
					S.set("flash", v)
				end)
				toggle(l, 6, Loc.t("set.highContrast"), function()
					return S.get("highContrast")
				end, function(v)
					S.set("highContrast", v)
				end)
				toggle(l, 7, Loc.t("set.dyslexia"), function()
					return S.get("dyslexia")
				end, function(v)
					S.set("dyslexia", v)
				end)
				toggle(l, 8, Loc.t("set.reducedMotion"), function()
					return S.get("reducedMotion")
				end, function(v)
					S.set("reducedMotion", v)
				end)
			end,
		},
		{
			label = Loc.t("set.controls"),
			build = function(c: Frame)
				local l = C.list(c, { Size = UDim2.fromScale(1, 1) })
				local status = C.label(l, Loc.t("set.rebindHelp"), {
					Size = UDim2.new(1, 0, 0, Theme.size(30)),
					LayoutOrder = 0,
					TextColor3 = Theme.Color.Amber,
				})
				local keyButtons: { [string]: TextButton } = {}
				local layoutButtons: { [string]: TextButton } = {}
				local function refresh()
					for action, b in keyButtons do
						b.Text = input.pretty(input.keyFor(action))
					end
					local cur = input.layout()
					for name, b in layoutButtons do
						b.TextColor3 = name == cur and Theme.Color.Amber or Theme.text()
					end
				end
				-- Phase E15b: keyboard layout preset (QWERTY: W A S D, AZERTY: Z Q S D); single keys stay rebindable below
				local lrow = C.row(l, Theme.size(40), { LayoutOrder = -1 })
				C.label(
					lrow,
					Loc.t("set.layout"),
					{ Size = UDim2.new(0.42, 0, 1, 0), LayoutOrder = C.order(1) }
				)
				for i, name in { "qwerty", "azerty" } do
					layoutButtons[name] = C.button(lrow, Loc.t("set.layout." .. name), function()
						if input.applyLayout(name) then
							status.Text = Loc.t("set.layoutDone", { layout = Loc.t("set.layout." .. name) })
						end
						refresh()
					end, { Size = UDim2.fromOffset(150, 30), LayoutOrder = C.order(1 + i) })
				end
				for i, action in ctl.order do
					local def = ctl.actions[action]
					local row = C.row(l, Theme.size(38), { LayoutOrder = i })
					C.label(
						row,
						Loc.t("key." .. action),
						{ Size = UDim2.new(0.42, 0, 1, 0), LayoutOrder = C.order(1) }
					)
					if def.rebind == false then
						C.label(row, input.pretty(def.key), {
							Size = UDim2.fromOffset(150, 30),
							LayoutOrder = C.order(2),
							TextColor3 = Theme.Color.TextDim,
						})
					else
						local b: TextButton
						b = C.button(row, input.pretty(input.keyFor(action)), function()
							b.Text = "…"
							status.Text = Loc.t("set.pressKey", { action = Loc.t("key." .. action) })
							input.setCapture(true)
							local inp
							repeat
								inp = UserInputService.InputBegan:Wait()
							until inp.UserInputType == Enum.UserInputType.Keyboard
								or string.find(inp.UserInputType.Name, "MouseButton") ~= nil
							input.setCapture(false)
							local name = input.nameOf(inp)
							if name == "Escape" then
								status.Text = Loc.t("set.rebindHelp")
							else
								local ok, why, displaced = input.rebind(action, name)
								if not ok then
									status.Text = Loc.t("set.rebind." .. tostring(why))
								elseif displaced then
									status.Text = Loc.t(
										"set.swapped",
										{ a = Loc.t("key." .. action), b = Loc.t("key." .. displaced) }
									)
								else
									status.Text = Loc.t("set.rebindHelp")
								end
							end
							refresh()
						end, { Size = UDim2.fromOffset(150, 30), LayoutOrder = C.order(2) })
						keyButtons[action] = b
					end
					-- gamepad column is fixed (Xbox layout) and shown for reference
					C.label(row, input.pretty(def.pad), {
						Size = UDim2.fromOffset(110, 30),
						LayoutOrder = C.order(3),
						TextColor3 = Theme.Color.TextDim,
						TextXAlignment = Enum.TextXAlignment.Center,
					})
				end
				refresh()
				C.button(l, Loc.t("set.resetKeys"), function()
					input.resetBindings()
					refresh()
					status.Text = Loc.t("set.rebindHelp")
				end, { Size = UDim2.fromOffset(220, 34), LayoutOrder = #ctl.order + 1 })
			end,
		},
	})
end
