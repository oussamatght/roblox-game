--!strict
-- Phase E10: footstep surfaces and cadence, wind, interior light states, and audio slots for every category.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local I = require(Shared.Logic.Immersion)
local Config = require(Shared.Config)

return function(t)
	local cfg = Config.get("Immersion")

	t.test("surfaces map to footstep categories with audio slots", function()
		t.eq(I.surface(cfg, "Snow"), "snow")
		t.eq(I.surface(cfg, "Metal"), "metal")
		t.eq(I.surface(cfg, "WoodPlanks"), "wood")
		t.eq(I.surface(cfg, "Neon"), "hard") -- unknown material
		t.eq(I.surface(cfg, "Concrete", true), "water") -- wading in hazard water
		local slots = Config.get("Audio").footsteps
		for mat, cat in cfg.surfaces do
			t.ok(slots[cat] ~= nil, mat .. " -> " .. cat .. " has an audio slot")
		end
		for cat in cfg.footsteps.prints do
			t.ok(slots[cat] ~= nil, "print category " .. cat)
		end
		local world = Config.get("Audio").world
		for _, k in { "doorOpen", "doorClose", "doorBreak", "crow", "crowFlush", "rat" } do
			t.ok(world[k] ~= nil, "world sound slot " .. k)
		end
	end)

	t.test("stride: crouching steps shorter, sprinting longer", function()
		t.ok(I.stride(cfg, "crouch") < I.stride(cfg, "walk"), "crouch")
		t.ok(I.stride(cfg, "sprint") > I.stride(cfg, "walk"), "sprint")
	end)

	t.test("wind follows weather and zone, none underground", function()
		local calm = I.wind(cfg, "Clear", "B", 0).Magnitude
		local storm = I.wind(cfg, "Storm", "B", 0).Magnitude
		t.ok(storm > calm, "storms are windier")
		t.ok(
			I.wind(cfg, "Clear", "H", 0).Magnitude > I.wind(cfg, "Clear", "B", 0).Magnitude,
			"Frostbite is windier than the city"
		)
		t.eq(I.wind(cfg, "Storm", "F", 3).Magnitude, 0)
		local lo, hi = math.huge, 0
		for s = 0, cfg.wind.gustPeriod, 0.5 do
			local m = I.wind(cfg, "Rain", "C", s).Magnitude
			lo, hi = math.min(lo, m), math.max(hi, m)
		end
		t.ok(hi > lo * 1.2, "gusts vary the strength")
	end)

	t.test("interior lights: fort always on, grid zones need power, mix when dark", function()
		t.eq(I.lightState(cfg, "A", false, 0.1), "on")
		t.eq(I.lightState(cfg, "B", true, 0.1), "on")
		t.eq(I.lightState(cfg, "B", false, 0.1), "dead")
		t.eq(I.lightState(cfg, "E", true, 0.1), "dead") -- the Raven grid is separate
		t.eq(I.lightState(cfg, "B", false, cfg.interior.dead + 0.01), "flicker")
		t.eq(I.lightState(cfg, "B", false, 0.999), "emergency")
		local n, seen = 0, {}
		for x = 1, 200 do
			local h = I.hash(Vector3.new(x * 3.7, 12, x * -5.1))
			t.ok(h >= 0 and h < 1, "hash in range")
			seen[I.lightState(cfg, "C", false, h)] = true
			n += 1
		end
		t.ok(seen.dead and seen.flicker and seen.emergency, "a dark district has all three looks")
		t.eq(I.hash(Vector3.new(5, 6, 7)), I.hash(Vector3.new(5, 6, 7))) -- same on every client
	end)
end
