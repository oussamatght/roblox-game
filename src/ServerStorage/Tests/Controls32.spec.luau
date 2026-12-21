--!strict
-- Phase E32: every action can be reached on keyboard/mouse, gamepad and phone. Gamepad buttons are all used, so the
-- screens without a gamepad button are reached from the Pause menu (Start) and dropping from Inventory > Weapons.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

-- screens the Pause menu links to (Screens/Pause.luau)
local PAUSE_LINKS = {
	Party = true,
	Guide = true,
	Worlds = true,
	Story = true,
	Operator = true,
	Settings = true,
	Missions = true,
	Map = true,
	Inventory = true,
	Barracks = true,
	Codex = true,
}

return function(t)
	local ctl = Config.get("Controls")

	t.test("every action has a keyboard key", function()
		for id, a in ctl.actions do
			t.ok(type(a.key) == "string" and a.key ~= "", id .. " key")
		end
	end)

	t.test("every screen action without a gamepad button is in the Pause menu", function()
		for id, a in ctl.actions do
			if a.screen and not a.pad then
				t.ok(PAUSE_LINKS[a.screen] == true, id .. " reachable from Pause")
			end
		end
		t.ok(ctl.actions.Pause.pad ~= nil, "Pause has a gamepad button")
	end)

	t.test("phone buttons: all 6 slots, drop, missions, fire / aim / reload", function()
		for _, id in
			{
				"Slot1",
				"Slot2",
				"Slot3",
				"Slot4",
				"Slot5",
				"Slot6",
				"DropWeapon",
				"Missions",
				"Fire",
				"Aim",
				"Reload",
			}
		do
			t.ok(ctl.actions[id].touch == true, id .. " on the phone")
		end
		t.ok(Loc.has("inv.drop"), "drop button text")
	end)

	-- E35 How to play: every line of every topic in en / ar / fr (Screens/Guide TOPICS)
	t.test("the How to play guide has all its lines in every language", function()
		local topics = { move = 4, weapons = 5, ammo = 4, missions = 4, worlds = 4, squad = 5, vehicles = 5 }
		for _, lang in { "en", "ar", "fr" } do
			local tbl = require(Shared.Localization:FindFirstChild(lang) :: ModuleScript) :: any
			for topic, n in topics do
				t.ok(
					tbl["guide." .. topic] ~= nil and tbl["guide." .. topic .. ".title"] ~= nil,
					topic .. " " .. lang
				)
				for i = 1, n do
					t.ok(tbl["guide." .. topic .. "." .. i] ~= nil, topic .. "." .. i .. " " .. lang)
				end
			end
		end
	end)
end
