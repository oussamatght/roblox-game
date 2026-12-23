--!strict
-- Phase E46: the TEST button for every player (Config/PublicTest): any weapon, any vehicle, full ammo, with a
-- per-command cooldown; progression tools (money, XP, god, own-all, world, missions) stay admin / Studio only.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

return function(t)
	local pt = Config.get("PublicTest")

	t.test("public test commands: only weapon / vehicle / ammo, each with a positive cooldown", function()
		local allowedSet = { weapon = true, vehicle = true, ammo = true }
		for cmd, cd in pt.commands do
			t.ok(allowedSet[cmd] == true, cmd .. " is a try-out command")
			t.ok(type(cd) == "number" and cd > 0, cmd .. " has a cooldown")
		end
		for _, cmd in
			{ "money", "credits", "xp", "god", "allweapons", "goto", "mission", "skip", "boss", "base" }
		do
			t.ok(pt.commands[cmd] == nil, cmd .. " stays admin-only")
		end
	end)

	t.test("every vehicle and weapon has a name for the panel buttons", function()
		for id in Config.get("Vehicles").vehicles do
			t.ok(Loc.has("veh." .. id), "veh." .. id)
		end
		for id, w in Config.get("Weapons") do
			if type(w) == "table" and w.category then
				t.ok(Loc.has(w.nameKey), id .. " name")
			end
		end
		for _, k in { "test.cooldown", "test.weaponHintPublic", "test.ammo", "test.button" } do
			t.ok(Loc.has(k), k)
		end
	end)
end
