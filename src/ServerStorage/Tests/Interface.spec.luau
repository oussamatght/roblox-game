--!strict
-- Phase E12: UI scale maths, virtual-root sizing, Operator records, RTL re-layout and front-end wiring.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Interface = require(Shared.Logic.Interface)
local Rtl = require(Shared.UI.Rtl)
local Loc = require(Shared.Localization)

local function has(k: string): boolean
	return Loc.t(k) ~= k
end

return function(t)
	t.test("UI scale follows the viewport, clamps, and applies the player's multiplier", function()
		local cfg = Config.get("Interface").uiScale
		t.eq(Interface.scale(Vector2.new(1100, 640), 1, cfg), 1)
		t.eq(Interface.scale(Vector2.new(844, 390), 1, cfg), cfg.min) -- phone landscape: floor
		t.eq(Interface.scale(Vector2.new(3840, 2160), 1, cfg), cfg.max) -- 4K: ceiling
		t.near(Interface.scale(Vector2.new(1001, 563), 1, cfg), 0.88, 0.01) -- the Studio window used in testing
		t.ok(Interface.scale(Vector2.new(700, 1200), 1, cfg) < 0.7 + 0.05, "portrait follows width")
		t.near(Interface.scale(Vector2.new(1100, 640), 1.2, cfg), 1.2, 0.001)
		t.near(Interface.scale(Vector2.new(1100, 640), 9, cfg), cfg.userMax, 0.001) -- multiplier clamped
		t.eq(Interface.scale(Vector2.new(0, 0), 1, cfg), 1)
	end)

	t.test("virtual roots keep their on-screen size under a UIScale", function()
		local v = Interface.virtualSize(UDim2.new(0.86, 0, 0.84, 10), 1.25)
		t.near(v.X.Scale * 1.25, 0.86, 1e-6)
		t.near(v.Y.Scale * 1.25, 0.84, 1e-6)
		t.eq(v.Y.Offset, 10)
		t.ok(Interface.isOffsetSized(UDim2.fromOffset(200, 60)), "pixel widget")
		t.ok(not Interface.isOffsetSized(UDim2.new(1, 0, 0, 40)), "full-width bar is not auto-scaled")
	end)

	t.test("Operator records format and count correctly", function()
		local cfg = Config.get("Interface").operator
		t.eq(Interface.kd(30, 0), "30.00")
		t.eq(Interface.kd(7, 2), "3.50")
		t.eq(Interface.statValue("distanceDriven", { distanceDriven = 12500 }, cfg), "12.5")
		t.eq(Interface.statValue("kills", { kills = 41.7 }, cfg), "41")
		t.eq(Interface.statValue("revives", {}, cfg), "0")
		local list = {
			{ id = "a", kind = "beacon" },
			{ id = "b", kind = "beacon" },
			{ id = "c", kind = "dogtag" },
			{ id = "d", kind = "part" },
		}
		local got = Interface.collectibles({ a = true, d = true }, list, { "beacon", "dogtag" })
		t.eq(got.beacon.have, 1)
		t.eq(got.beacon.total, 2)
		t.eq(got.dogtag.have, 0)
		t.eq(Interface.count({ x = 1, y = true, z = false }), 2)
		t.eq(Interface.count(nil), 0)
		for _, k in cfg.stats do
			t.ok(has("op.stat." .. k), "op.stat." .. k)
		end
		for _, k in cfg.collectibleKinds do
			t.ok(has("op.collect." .. k), "op.collect." .. k)
		end
	end)

	t.test("RTL marks re-lay text, rows, fills and mirrored panels both ways", function()
		local root = Instance.new("Frame")
		local label = Instance.new("TextLabel")
		label.TextXAlignment = Enum.TextXAlignment.Left
		Rtl.mark(label, "start")
		Rtl.markFont(label, true)
		label.Parent = root
		local layout = Instance.new("UIListLayout")
		Rtl.mark(layout, "row")
		layout.Parent = root
		local bar = Instance.new("UIListLayout")
		Rtl.mark(bar, "end")
		bar.Parent = label
		local fill = Instance.new("Frame")
		fill.Position = UDim2.new(0, 0, 0, 3)
		Rtl.mark(fill, "fill")
		fill.Parent = root
		local panel = Instance.new("Frame")
		panel.Position = UDim2.new(0, 16, 0, 150)
		panel.Parent = root
		Rtl.mirror(panel, false)
		local fixed = Instance.new("TextLabel")
		fixed.TextXAlignment = Enum.TextXAlignment.Right -- unmarked: never touched
		fixed.Parent = root

		local touched = Rtl.apply(root, true, function(h: boolean)
			return h and Enum.Font.SourceSansBold or Enum.Font.SourceSans
		end)
		t.eq(touched, 5)
		t.eq(label.TextXAlignment, Enum.TextXAlignment.Right)
		t.eq(label.Font, Enum.Font.SourceSansBold)
		t.eq(layout.HorizontalAlignment, Enum.HorizontalAlignment.Right)
		t.eq(bar.HorizontalAlignment, Enum.HorizontalAlignment.Left)
		t.eq(fill.AnchorPoint.X, 1)
		t.eq(fill.Position.X.Scale, 1)
		t.eq(fill.Position.Y.Offset, 3)
		t.eq(panel.AnchorPoint.X, 1)
		t.eq(panel.Position.X.Scale, 1)
		t.eq(panel.Position.X.Offset, -16)
		t.eq(panel.Position.Y.Offset, 150)
		t.eq(fixed.TextXAlignment, Enum.TextXAlignment.Right)

		Rtl.apply(root, false, nil)
		t.eq(label.TextXAlignment, Enum.TextXAlignment.Left)
		t.eq(layout.HorizontalAlignment, Enum.HorizontalAlignment.Left)
		t.eq(bar.HorizontalAlignment, Enum.HorizontalAlignment.Right)
		t.eq(fill.AnchorPoint.X, 0)
		t.eq(panel.AnchorPoint.X, 0)
		t.eq(panel.Position.X.Offset, 16)
		-- TextKey: text built once at boot is re-translated
		local card = Instance.new("TextButton")
		card.Text = "Map"
		card:SetAttribute("TextKey", "pause.open.Map")
		card.Parent = root
		Rtl.apply(root, true, nil, function(k: string): string
			return "<" .. k .. ">"
		end)
		t.eq(card.Text, "<pause.open.Map>")
		root:Destroy()
	end)

	t.test("perf LOD settings are ordered and never skip near zombies", function()
		local perf = Config.get("Perf")
		local lod = perf.animLod
		t.ok(lod.near < lod.mid and lod.mid < lod.far, "near < mid < far")
		t.ok(lod.midEvery >= 2 and lod.farEvery >= lod.midEvery, "farther = less often")
		t.ok(lod.far <= 120, "posing stops at a sane range")
		t.ok(perf.rangeActiveRadius > 40, "range wakes before you reach the firing line")
	end)

	t.test("main menu, pause and hotkeys point at real screens with localized labels", function()
		local screens = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Screens
		local menu = Config.get("Interface").mainMenu
		t.eq(menu.buttons[1], "deploy")
		for _, b in menu.buttons do
			if b ~= "deploy" then
				t.ok(screens:FindFirstChild(b) ~= nil, "screen " .. b)
				t.ok(has("pause.open." .. b), "pause.open." .. b)
			end
		end
		for _, code in menu.languages do
			t.ok(table.find(Loc.languages(), code) ~= nil, code)
			t.ok(has("lang." .. code), "lang." .. code)
		end
		for _, k in
			{ "menu.title", "menu.tagline", "menu.deploy", "menu.hint", "pause.mainMenu", "set.uiScale" }
		do
			t.ok(has(k), k)
		end
		local ctl = Config.get("Controls")
		t.eq(ctl.actions.Operator.screen, "Operator")
		t.ok(table.find(ctl.order, "Operator") ~= nil, "Operator in the rebinding list")
		t.ok(has("key.Operator"), "key.Operator")
		-- no two actions share a keyboard key (a new hotkey must not steal one)
		local seen: { [string]: string } = {}
		for action, def in ctl.actions do
			if def.key then
				t.ok(
					seen[def.key] == nil,
					def.key .. " used by " .. action .. " and " .. tostring(seen[def.key])
				)
				seen[def.key] = action
			end
		end
		local zones = Config.get("Zones")
		t.ok(zones[menu.zone] ~= nil, "menu orbit zone")
	end)
end
