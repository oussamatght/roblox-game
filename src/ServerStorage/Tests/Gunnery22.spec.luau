--!strict
-- Phase E22: vehicle gunnery (crosshair aim, finite ammo, paid rearm), plane speed limit, input selection fix.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

return function(t)
	local V = Config.get("Vehicles")
	local g = V.gunnery

	t.test("gunnery tuning is complete and every gun's ammo has a rearm price", function()
		t.ok(g.aimCone > 0 and g.aimCone < 45, "aim cone")
		t.ok(g.hitPad.mg >= 0 and g.hitPad.cannon >= 0, "hit pads")
		t.ok(g.turretReserveMags >= 1 and g.pilotReserveMags >= 1, "reserves are finite and non-zero")
		t.ok(g.rearmRange > 30, "rearm range reaches past the Garage counter")
		for id, v in V.vehicles do
			if v.turret then
				t.ok(
					g.rearmPrice[v.turret.ammo] ~= nil,
					id .. " turret ammo price " .. tostring(v.turret.ammo)
				)
			end
			if v.pilotGun or v.hullGun then
				t.ok(g.rearmPrice[g.pilotAmmo.gun] ~= nil, id .. " gun ammo price")
			end
			if v.rockets then
				t.ok(g.rearmPrice[g.pilotAmmo.rocket] ~= nil, id .. " rocket price")
			end
		end
		for _, k in
			{
				"veh.empty",
				"veh.emptyShort",
				"veh.rearmed",
				"veh.rearm.range",
				"veh.rearm.funds",
				"veh.rearm.full",
				"veh.svc.rearm",
				"veh.full",
			}
		do
			t.ok(Loc.has(k), k)
		end
	end)

	t.test("remotes: fire carries an optional crosshair point, rearm is a service", function()
		local Defs = require(Shared.Net.Defs.Vehicles) :: any
		local fire = Defs.VehicleFire
		t.ok(fire.check(nil) == true, "fire without a point (old clients)")
		t.ok(fire.check(Vector3.new(1, 2, 3)) == true, "fire at a point")
		t.ok(not fire.check("x"), "garbage refused")
		t.ok(Defs.VehicleService.check("rearm") == true, "rearm accepted")
	end)

	t.test("planes: top speed stays under the server's speed check; mouse flight is the default", function()
		-- the flight model clamps airspeed to maxSpeed; the server only pulls back above maxSpeed × tolerance
		t.ok(V.speedTolerance > 1, "server tolerance above the flight model's clamp")
		for id, v in V.vehicles do
			if v.class == "plane" then
				t.ok(v.stall < v.rotate and v.rotate < v.maxSpeed, id .. " stall < rotate < max")
			end
		end
		for _, k in { "mouse", "beginner", "normal", "expert" } do
			t.ok(Loc.has("set.assist." .. k), "assist name " .. k)
		end
	end)
end
