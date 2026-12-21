--!strict
-- Phase 11 release gates: achievements, budgets, remote security, leaderboards, Zone F/G build.
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Defs = require(Shared.Net.Defs)
local Loc = require(Shared.Localization)
local Rules = require(Shared.Logic.Achievements)
local Schema = require(Shared.Logic.ProfileSchema)
local Zombies = require(ServerStorage.ModelFactory.Zombies)
local B = require(ServerStorage.ModelFactory.Build)

return function(t)
	t.test("100+ achievements, all evaluable on a fresh profile and localized", function()
		local list = Config.get("Achievements").list
		t.ok(#list >= 100, "count " .. #list)
		local p = Schema.default()
		local ctx = { collectibles = Config.get("Story").collectibles, reputation = Config.get("Reputation") }
		for _, a in list do
			local v, n = Rules.value(p, a, ctx)
			t.ok(type(v) == "number" and type(n) == "number" and n > 0, a.id)
			t.ok(not Rules.done(p, a, ctx), a.id .. " should not be done on a fresh profile")
			t.ok(Loc.t("ach." .. a.id) ~= "ach." .. a.id, a.id .. " name")
			if a.kind == "mission" then
				t.ok(Config.get("Missions")[a.mission] ~= nil, a.id .. " mission")
			elseif a.kind == "boss" then
				t.ok(Config.get("Zombies")[a.boss] ~= nil, a.id .. " boss")
			end
		end
	end)
	t.test("every zombie model stays inside the part budget", function()
		local budget = Config.get("Perf").zombieParts
		for id, cfg in Config.get("Zombies") do
			local m = Zombies.build(id, cfg)
			t.ok(B.partCount(m) <= budget, id .. " parts " .. B.partCount(m))
			m:Destroy()
		end
	end)
	t.test("every client->server remote is rate limited", function()
		for name, d in Defs do
			if not d.serverToClient then
				t.ok(d.rate > 0 and d.burst > 0, name)
			end
		end
	end)
	t.test("leaderboard stats exist in the profile", function()
		local p = Schema.default()
		for id, b in Config.get("Leaderboards").boards do
			t.ok(b.stat == "level" or p.stats[b.stat] ~= nil, id)
		end
	end)
	t.test("zones F and G build with interactables for the endgame", function()
		local f = Instance.new("Folder")
		for _, z in { "ZoneF", "ZoneG" } do
			(require(ServerStorage.WorldChunks:FindFirstChild(z) :: ModuleScript) :: any).build(
				f,
				Vector3.new(0, 0, 0)
			)
		end
		local ids = {}
		for _, d in f:GetDescendants() do
			local id = d:GetAttribute("InteractId")
			if id then
				ids[id] = true
			end
		end
		for _, need in
			{
				"Elevator0",
				"Elevator1",
				"Elevator4",
				"ElevatorUp",
				"CryoLocker",
				"CryoReader",
				"Breaker",
				"PowerClue",
				"HackTerminal",
				"ChoirChamber",
				"DawnBeacon",
			}
		do
			t.ok(ids[need] == true, need)
		end
		t.ok(ids.Elevator5 == nil, "no elevator below the last sublevel")
		f:Destroy()
	end)
	t.test("all languages cover every key", function()
		for code, missing in Loc.missingKeys() do
			t.eq(#missing, 0, code)
		end
	end)
end
