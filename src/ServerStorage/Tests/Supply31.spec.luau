--!strict
-- Phase E31: no stamina, travel between unlocked worlds from the map, every gun names its ammo, vehicles need
-- ammo and fuel (smaller reserves, fuel bought or carried), new texts in every language.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local WeaponStats = require(Shared.Logic.WeaponStats)

return function(t)
	t.test(
		"running never tires you (stamina off) and travel works from anywhere between unlocked worlds",
		function()
			t.ok(Config.get("Balance").staminaEnabled == false, "stamina off")
			t.ok(Config.get("Campaign").travel.expandedAt <= 1, "travel from the map")
		end
	)

	t.test("every gun says which ammo it uses, and that ammo exists and is sold", function()
		local ammo = Config.get("Ammo")
		for id, w in Config.get("Weapons") do
			if type(w) == "table" and w.kind and w.kind ~= "melee" and w.ammoType ~= "none" then
				local key = WeaponStats.ammoKey(w, ammo)
				t.ok(key ~= nil, id .. " has a known ammo type (" .. tostring(w.ammoType) .. ")")
				t.ok(key ~= nil and Loc.has(key :: string), id .. " ammo name text")
			end
		end
	end)

	t.test("vehicles need ammo and fuel: small reserves, fuel has a price", function()
		local g = Config.get("Vehicles").gunnery
		t.ok(g.turretReserveMags <= 3 and g.pilotReserveMags <= 2, "reserves cut")
		t.ok(type(g.fuelPrice) == "number" and g.fuelPrice > 0, "fuel is paid for")
		t.ok(Config.get("Ammo").fuel ~= nil, "fuel canisters exist")
	end)

	t.test("E31 texts exist in en, ar and fr", function()
		for _, k in { "map.travel", "weapon.uses", "veh.field", "veh.rearm.nostock", "veh.nofuel" } do
			t.ok(Loc.has(k), k .. " in en")
			for _, lang in { "ar", "fr" } do
				local tbl = require(Shared.Localization:FindFirstChild(lang) :: ModuleScript) :: any
				t.ok(tbl[k] ~= nil, k .. " in " .. lang)
			end
		end
	end)
end
