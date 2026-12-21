--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Controls = require(Shared.Logic.Controls)
local Config = require(Shared.Config)

return function(t)
	local cfg = Config.get("Controls")

	t.test("default keyboard and gamepad bindings have no conflicts", function()
		local map = Controls.resolve(cfg.actions, nil)
		t.eq(#Controls.conflicts(map), 0)
		local pads: { [string]: string } = {}
		for action, def in cfg.actions do
			if def.pad then
				pads[action] = def.pad
			end
		end
		t.eq(#Controls.conflicts(pads), 0)
	end)

	t.test("requested default keys", function()
		local map = Controls.resolve(cfg.actions, nil)
		local want = {
			Sprint = "LeftShift",
			Crouch = "LeftControl",
			Interact = "E",
			Reload = "R",
			Flashlight = "F",
			Throw = "G",
			Ability = "Q",
			Inventory = "Tab",
			Map = "M",
			Missions = "J",
			Character = "C",
			Fire = "MouseButton1",
			Aim = "MouseButton2",
			Slot1 = "One",
			Slot5 = "Five",
			NextWeapon = "MouseWheelDown",
		}
		for action, key in want do
			t.eq(map[action], key)
		end
	end)

	t.test("every action is listed in the settings order and has a loc key", function()
		local Loc = require(Shared.Localization)
		for action in cfg.actions do
			t.ok(table.find(cfg.order, action) ~= nil, action .. " missing from order")
			t.ok(Loc.has("key." .. action), "key." .. action .. " missing")
		end
	end)

	t.test("overrides apply only to rebindable actions and never to reserved keys", function()
		local map = Controls.resolve(cfg.actions, { key_Reload = "V", key_Jump = "J", key_Throw = "Escape" })
		t.eq(map.Reload, "V")
		t.eq(map.Jump, "Space")
		t.eq(map.Throw, "G")
	end)

	t.test("check reports fixed, reserved and conflicting keys", function()
		local map = Controls.resolve(cfg.actions, nil)
		t.eq(select(2, Controls.check(cfg.actions, map, "Jump", "V")), "fixed")
		t.eq(select(2, Controls.check(cfg.actions, map, "Reload", "Escape")), "reserved")
		local ok, why, other = Controls.check(cfg.actions, map, "Reload", "F")
		t.eq(ok, false)
		t.eq(why, "conflict")
		t.eq(other, "Flashlight")
		t.ok((Controls.check(cfg.actions, map, "Reload", "V")))
	end)

	t.test("swap hands the old key to the displaced action", function()
		local map = Controls.resolve(cfg.actions, nil)
		local out, displaced = Controls.swap(map, "Reload", "F")
		t.eq(out.Reload, "F")
		t.eq(out.Flashlight, "R")
		t.eq(displaced, "Flashlight")
		t.eq(#Controls.conflicts(out), 0)
	end)

	t.test("E15b: walk keys are rebindable and both keyboard layouts are conflict-free", function()
		local map = Controls.resolve(cfg.actions, nil)
		t.eq(map.MoveForward, "W")
		t.eq(Controls.layoutOf(map, cfg.layouts), "qwerty")
		local az, changed = Controls.applyLayout(map, cfg.layouts.azerty)
		-- key codes are QWERTY positions: AZERTY Z Q S D already send W A S D, so walking does not move
		t.eq(az.MoveForward, "W")
		t.eq(az.MoveLeft, "A")
		t.eq(az.Map, "Semicolon", "the key printed M on AZERTY opens the map")
		t.eq(#Controls.conflicts(az), 0, "azerty conflicts")
		t.eq(#changed, 1, "azerty only moves the map key")
		t.eq(Controls.layoutOf(az, cfg.layouts), "azerty")
		local back = Controls.applyLayout(az, cfg.layouts.qwerty)
		t.eq(#Controls.conflicts(back), 0, "qwerty conflicts")
		t.eq(back.MoveForward, "W")
		-- a single walk key can be rebound (W is no longer reserved)
		local ok = Controls.check(cfg.actions, map, "MoveBack", "V")
		t.ok(ok, "MoveBack can take V")
	end)
end
