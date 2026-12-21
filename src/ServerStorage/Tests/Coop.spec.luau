--!strict
-- Phase E9: death consequences, respawn points, rule ownership and squad HUD status.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Coop = require(Shared.Logic.Coop)
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

return function(t)
	local death = Config.get("Coop").death

	t.test("credit loss follows the mode share and cap", function()
		t.eq(Coop.creditLoss(death.modes.casual, 10000), 0)
		t.eq(Coop.creditLoss(death.modes.standard, 1000), math.floor(1000 * death.modes.standard.credits))
		t.eq(Coop.creditLoss(death.modes.standard, 1e9), death.modes.standard.creditsMax)
		t.eq(Coop.creditLoss(death.modes.hardcore, 0), 0)
		t.ok(
			Coop.creditLoss(death.modes.hardcore, 5000) >= Coop.creditLoss(death.modes.standard, 5000),
			"hardcore costs more"
		)
	end)

	t.test("modes get harsher in order", function()
		local prev: any = nil
		for _, id in death.order do
			local m = death.modes[id]
			if prev then
				t.ok(
					m.credits >= prev.credits
						and m.weakened >= prev.weakened
						and m.respawnDelay >= prev.respawnDelay,
					id .. " is harsher"
				)
			end
			prev = m
		end
		t.ok(death.modes.hardcore.dropItems and not death.modes.casual.dropItems, "only hardcore drops gear")
	end)

	t.test("respawn at the nearest secured safe house when the mode allows it", function()
		local houses = { Vector3.new(100, 0, 0), Vector3.new(-30, 0, 0) }
		t.eq(Coop.respawnPoint(death.modes.standard, Vector3.new(-10, 0, 0), houses), houses[2])
		t.eq(Coop.respawnPoint(death.modes.standard, Vector3.new(90, 0, 0), houses), houses[1])
		t.eq(Coop.respawnPoint(death.modes.hardcore, Vector3.new(-10, 0, 0), houses), nil)
		t.eq(Coop.respawnPoint(death.modes.standard, Vector3.new(-10, 0, 0), {}), nil)
		t.eq(Coop.respawnPoint(death.modes.standard, nil, houses), nil)
	end)

	t.test("only Studio or the private server owner may change the rules; HUD status order", function()
		t.ok(Coop.canSetRules(true, 5, 0), "studio")
		t.ok(Coop.canSetRules(false, 42, 42), "owner")
		t.ok(not Coop.canSetRules(false, 7, 42), "not the owner")
		t.ok(not Coop.canSetRules(false, 7, 0), "public server")
		t.eq(Coop.status(0, true, true), "dead")
		t.eq(Coop.status(50, true, true), "downed")
		t.eq(Coop.status(50, false, true), "vehicle")
		t.eq(Coop.status(50, false, false), "ok")
		for _, s in { "ok", "vehicle", "downed", "dead" } do
			t.ok(Loc.t("squadhud." .. s) ~= "squadhud." .. s, "squadhud." .. s)
		end
		for id in death.modes do
			t.ok(
				Loc.t("coop.mode." .. id) ~= "coop.mode." .. id
					and Loc.t("coop.mode." .. id .. ".d") ~= "coop.mode." .. id .. ".d",
				id .. " localized"
			)
		end
	end)
end
