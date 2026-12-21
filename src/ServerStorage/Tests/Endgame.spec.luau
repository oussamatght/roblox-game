--!strict
-- Phase 10: AEGIS sublevels, puzzle objectives, chapter 5 chain, ending vote rules, Dawn Protocol data, Zone G.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Mission = require(Shared.Logic.Mission)
local Pois = require(Shared.Logic.Pois)
local Endings = require(Shared.Logic.Endings)

return function(t)
	t.test("sublevel POIs are underground and floor-separated", function()
		local fac = Config.get("Facility")
		for i, sl in fac.sublevels do
			local p = Pois.get(sl.id) :: Vector3
			t.ok(p ~= nil and p.Y < 0, sl.id)
			t.ok(Pois.inside(p, p + Vector3.new(5, 3, 5), 20), sl.id .. " inside on its floor")
			t.ok(not Pois.inside(p, Vector3.new(p.X, 0, p.Z), 20), sl.id .. " not from the surface")
			t.ok(Config.get("Missions")[sl.mission] ~= nil, sl.id .. " mission")
			t.eq(p.Y, -fac.depth * i)
		end
		local gate = Pois.get("SecurityGate") :: Vector3
		t.ok(not Pois.inside(gate, gate + Vector3.new(0, -fac.depth, 0), 20), "surface POI not from below")
	end)
	t.test("puzzle and descend objectives advance only on their own events", function()
		local s =
			Mission.new("x", { { kind = "puzzle", id = "hack" }, { kind = "interact", id = "Descend3" } })
		t.ok(not Mission.event(s, { kind = "puzzle", id = "power" }), "wrong puzzle")
		t.ok(not Mission.event(s, { kind = "interact", id = "hack" }), "interact is not a puzzle")
		t.ok(Mission.event(s, { kind = "puzzle", id = "hack" }), "hack solved")
		t.ok(not Mission.event(s, { kind = "interact", id = "Elevator3" }), "raw elevator id does not count")
		t.ok(Mission.event(s, { kind = "interact", id = "Descend3" }), "descend")
		t.eq(s.status, "complete")
	end)
	t.test("chapter 5 is a single main chain ending at the Prototype", function()
		local m = Config.get("Missions")
		local id, steps = "aegis_gate", 0
		while id do
			steps += 1
			local nextId = nil
			for k, d in m do
				if d.requires == id and d.chapter == 5 and d.main then
					nextId = k
				end
			end
			id = nextId
		end
		t.eq(steps, 6)
		t.eq(m.aegis_prototype.objectives[2].boss, "Prototype")
		t.ok(Config.get("Zombies").Prototype.phases ~= nil, "prototype phases")
	end)
	t.test("ending vote: majority, leader breaks ties, seal by default", function()
		local a, b, c = "A", "B", "C"
		local _, r1 = Endings.tally({ [a] = "cure", [b] = "cure", [c] = "burn" }, c)
		t.eq(r1, "cure")
		local _, r2 = Endings.tally({ [a] = "cure", [b] = "burn" }, b)
		t.eq(r2, "burn")
		local _, r3 = Endings.tally({}, a)
		t.eq(r3, "seal")
		local counts = Endings.tally({ [a] = "seal", [b] = "seal" }, a)
		t.eq(counts.seal, 2)
	end)
	t.test("dawn protocol references real zombies and weather", function()
		local d = Config.get("DawnProtocol")
		local z = Config.get("Zombies")
		for _, id in d.roster do
			t.ok(z[id] ~= nil, id)
		end
		for _, id in d.elites do
			t.ok(z[id] ~= nil, id)
		end
		t.ok(z[d.boss] and z[d.boss].phases ~= nil, "boss")
		for _, m in d.modifiers do
			t.ok(m.weather == nil or Config.get("Weather").states[m.weather] ~= nil, m.id)
		end
		t.ok(Pois.get("DamControl") ~= nil, "dam control")
	end)
end
