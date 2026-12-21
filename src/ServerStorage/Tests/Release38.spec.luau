--!strict
-- Phase E38 (production pass): free test vehicles stay in Studio, every vehicle can be refilled (ammo it uses is
-- priced, fuel is priced), and the vehicle refill / exit hints exist in every language.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local TestYard = require(Shared.Logic.TestYard)

return function(t)
	t.test("the free vehicle yard is open in Studio and closed on live servers", function()
		local yard = Config.get("Vehicles").testYard
		t.ok(TestYard.open(yard, true), "open in Studio")
		t.ok(not TestYard.open(yard, false), "closed on a live server")
		t.ok(not TestYard.open({ enabled = false, studioOnly = false }, true), "disabled stays closed")
		t.ok(TestYard.open({ enabled = true, studioOnly = false }, false), "owner can open it to all")
	end)

	t.test("every vehicle has fuel and every vehicle gun's ammo has a refill price", function()
		local v = Config.get("Vehicles")
		local g = v.gunnery
		t.ok(g.fuelPrice > 0, "fuel is priced")
		for id, vc in v.vehicles do
			t.ok((vc.fuel or 0) > 0, id .. " has a fuel tank")
			if vc.turret then
				t.ok(
					g.rearmPrice[vc.turret.ammo] ~= nil,
					id .. " turret ammo " .. tostring(vc.turret.ammo) .. " priced"
				)
			end
			if vc.pilotGun or vc.hullGun then
				t.ok(g.rearmPrice[g.pilotAmmo.gun] ~= nil, id .. " gun ammo priced")
			end
			if vc.rockets then
				t.ok(g.rearmPrice[g.pilotAmmo.rocket] ~= nil, id .. " rockets priced")
			end
		end
	end)

	t.test("vehicle refill and exit hints in every language", function()
		for _, key in { "veh.serviceHint", "veh.exitHint", "hud.bar.menu", "inv.ammo.fuel" } do
			for _, lang in { "en", "ar", "fr" } do
				local tbl = require(Shared.Localization:FindFirstChild(lang) :: ModuleScript) :: any
				t.ok(tbl[key] ~= nil, key .. " in " .. lang)
			end
		end
	end)
end
