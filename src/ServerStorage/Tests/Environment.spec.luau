--!strict
-- Phase E7: Frostbite cold and Deadwater toxic water rules, plus their items, loot and text.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local E = require(Shared.Logic.Environment)
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

return function(t)
	local env = Config.get("Environment")
	local cold = env.cold

	t.test("warmth drains outdoors and recovers when warm", function()
		local out = E.warmth(cold, 50, { warm = false, night = false, weather = "Clear" }, 10)
		t.ok(math.abs(out - (50 - cold.drain * 10)) < 1e-6, "drains at the base rate")
		t.eq(
			E.warmth(cold, 50, { warm = true, night = false, weather = "Clear" }, 10),
			math.min(cold.max, 50 + cold.regen * 10)
		)
		t.eq(E.warmth(cold, 1, { warm = false, night = true, weather = "Storm" }, 60), 0)
		t.eq(E.warmth(cold, cold.max - 1, { warm = true, night = false, weather = "Clear" }, 60), cold.max)
		t.ok(E.freezing(0) and not E.freezing(1), "freezing only at zero")
	end)

	t.test("night and storms freeze you faster, but never instantly", function()
		local day = E.timeToFreeze(cold, cold.max, { warm = false, night = false, weather = "Clear" })
		local night = E.timeToFreeze(cold, cold.max, { warm = false, night = true, weather = "Clear" })
		local storm = E.timeToFreeze(cold, cold.max, { warm = false, night = true, weather = "Storm" })
		t.ok(day > night and night > storm, "harsher conditions are faster")
		t.ok(storm >= 45, "even a night storm leaves time to reach a fire")
		t.eq(E.timeToFreeze(cold, 10, { warm = true, night = true, weather = "Storm" }), math.huge)
	end)

	t.test("water volumes and speed multipliers", function()
		local cf = CFrame.new(10, 0, 10) * CFrame.Angles(0, math.rad(45), 0)
		local size = Vector3.new(20, 2, 6)
		t.ok(E.inBox(cf, size, Vector3.new(10, 0, 10)), "centre")
		t.ok(not E.inBox(cf, size, Vector3.new(30, 0, 10)), "outside")
		t.ok(E.inBox(cf, size, Vector3.new(10, 3, 10), 3), "pad lets the player's root count as wading")
		t.eq(E.speedMult(env, false, false), 1)
		t.eq(E.speedMult(env, true, true), cold.freezeSpeed * env.water.slow)
	end)

	t.test("cold gear exists, is sold and drops in Frostbite", function()
		local warmer = Config.get("Items").HAND_WARMER
		t.ok(warmer ~= nil and warmer.kind == "warmth" and warmer.amount > 0, "hand warmer")
		t.ok(Loc.has(warmer.nameKey), warmer.nameKey)
		t.ok(table.find(Config.get("Shops").consumables, "HAND_WARMER") ~= nil, "sold with the consumables")
		local found = false
		for _, e in Config.get("LootTables").H do
			if e.id == "HAND_WARMER" then
				found = true
			end
		end
		t.ok(found, "Frostbite loot has hand warmers")
		for _, z in cold.zones do
			t.ok(Config.get("Zones")[z] ~= nil, "cold zone " .. z)
		end
		for _, k in
			{
				"survival.warmth",
				"survival.freezing",
				"survival.toxic",
				"radar.scan",
				"radar.report",
				"radar.reportBoss",
				"radar.cooldown",
			}
		do
			t.ok(Loc.has(k), k)
		end
	end)
end
