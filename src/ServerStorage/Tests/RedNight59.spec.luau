--!strict
-- Phase E59: the enemy that comes back (Config/Nemesis, Logic/Nemesis) and red nights (Config/BloodMoon)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Nemesis = require(Shared.Logic.Nemesis)
local BloodMoon = require(Shared.Logic.BloodMoon)
local Loc = require(Shared.Localization)

return function(t: any)
	local nem = Config.get("Nemesis")
	local moon = Config.get("BloodMoon")

	t.test("a hit is one kind of damage", function()
		t.eq(Nemesis.kind({ headshot = true, weapon = "M4" }), "head", "head")
		t.eq(Nemesis.kind({ headshot = true, blast = true }), "blast", "a blast is a blast")
		t.eq(Nemesis.kind({ explosive = true }), "blast", "rocket")
		t.eq(Nemesis.kind({ weapon = "crush" }), "crush", "run over")
		t.eq(Nemesis.kind({ melee = true }), "melee", "knife")
		t.eq(Nemesis.kind({ zone = "legs" }), "legs", "legs")
		t.eq(Nemesis.kind({ weapon = "M4" }), "body", "body")
		t.eq(Nemesis.kind(nil), "body", "unknown")
	end)

	t.test("it learns what hurt it most, and keeps what it knows when nothing did", function()
		t.eq(Nemesis.learn({ head = 40, body = 90, blast = 10 }, ""), "body", "body")
		t.eq(Nemesis.learn({ head = 40 }, "blast"), "head", "changes its mind")
		t.eq(Nemesis.learn({}, "blast"), "blast", "keeps")
		t.eq(Nemesis.learn({}, ""), "", "nothing yet")
	end)

	t.test("whatever it learned, another way still hurts in full", function()
		local infos = {
			head = { headshot = true },
			body = {},
			legs = { zone = "legs" },
			blast = { blast = true },
			melee = { melee = true },
			crush = { weapon = "crush" },
		}
		for _, trait in Nemesis.KINDS do
			t.ok(nem.traits[trait] ~= nil, "number for " .. trait)
			local full = 0
			for kind, info in infos do
				local got = Nemesis.resist(nem, trait, info, 100)
				t.ok(got > 0 and got <= 100, kind)
				if got == 100 then
					full += 1
				elseif kind ~= trait then
					t.ok(false, trait .. " must not stop " .. kind)
				end
			end
			t.ok(full >= 5, trait)
		end
	end)

	t.test("stronger every time, never out of reach", function()
		local r = nem.rank
		for _, key in { "hp", "damage", "speed", "size" } do
			local last = 1
			for rank = 1, r.max do
				local f = Nemesis.factor(r[key], rank)
				t.ok(f > last, key .. " grows")
				last = f
			end
		end
		t.ok(Nemesis.factor(r.hp, r.max) <= 12, "can be killed by one player")
		t.ok(Nemesis.factor(r.speed, r.max) <= 1.3, "can be outrun")
		t.ok(Nemesis.factor(r.damage, r.max) <= 1.6, "does not kill in one blow")
		t.ok(nem.returns.first[1] >= 60, "time to breathe after a death")
	end)

	t.test("a saved enemy is cleaned: unknown creatures go, wild numbers are put right", function()
		local roster = Config.get("Zombies")
		t.eq(Nemesis.clean(nem, roster, nil), nil, "none")
		t.eq(Nemesis.clean(nem, roster, { type = "NoSuchThing" }), nil, "gone from the game")
		for id, c in roster do
			if c.tier == "boss" then
				t.eq(Nemesis.clean(nem, roster, { type = id, name = 1, rank = 1, trait = "" }), nil, id)
			end
		end
		local r = Nemesis.clean(nem, roster, { type = "Walker", name = 99, rank = -3, trait = "x" }) :: any
		t.eq(r.name, nem.names, "name")
		t.eq(r.rank, 1, "rank")
		t.eq(r.trait, "", "trait")
		local same =
			Nemesis.clean(nem, roster, { type = "Walker", name = 3, rank = 2, trait = "head" }) :: any
		t.ok(same.name == 3 and same.rank == 2 and same.trait == "head", "a good one stays as it is")
	end)

	t.test("red nights: never the first, at the latest after the gap", function()
		t.ok(not BloodMoon.due(moon, 1, 1, 0), "first night")
		t.ok(BloodMoon.due(moon, 2, 2, 0), "lucky")
		t.ok(not BloodMoon.due(moon, 3, 3, 0.99), "unlucky")
		t.ok(BloodMoon.due(moon, 9, moon.gap, 0.99), "overdue")
	end)

	t.test("the dead get up once, unless the head was hit or nothing is left", function()
		t.ok(BloodMoon.rises(moon, "normal", false, { weapon = "M4" }, 0), "shot in the chest")
		t.ok(not BloodMoon.rises(moon, "normal", true, { weapon = "M4" }, 0), "only once")
		t.ok(not BloodMoon.rises(moon, "normal", false, { headshot = true }, 0), "head")
		t.ok(not BloodMoon.rises(moon, "normal", false, { blast = true }, 0), "blast")
		t.ok(not BloodMoon.rises(moon, "normal", false, { weapon = "crush" }, 0), "run over")
		t.ok(not BloodMoon.rises(moon, "boss", false, {}, 0), "bosses stay dead")
		t.ok(not BloodMoon.rises(moon, "normal", false, {}, 0.999), "not all of them")
		t.ok(moon.rise.after[2] < Config.get("Mayhem").corpse.seconds, "before the body is cleared")
		t.ok(moon.rise.pay < 1 and moon.pay * moon.rise.pay < 1, "no farming of one body")
	end)

	t.test("all texts exist", function()
		for i = 1, nem.names do
			t.ok(Loc.has("nem.name." .. i), "name " .. i)
		end
		for _, k in Nemesis.KINDS do
			t.ok(Loc.has("nem.trait." .. k), k)
		end
		for _, k in { "born", "again", "found", "gone", "slain" } do
			t.ok(Loc.has("nem." .. k) and Loc.has("nem.sub." .. k), k)
		end
		for _, k in { "moon.title", "moon.sub", "moon.over", "moon.lived", "test.nemesis", "test.bloodmoon" } do
			t.ok(Loc.has(k), k)
		end
	end)
end
