--!strict
-- Phase E63: the big surprise of every world (Config/Surprises, Logic/Surprises, ModelFactory/Surprises).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local L = require(Shared.Logic.Surprises)
local Pois = require(Shared.Logic.Pois)
local Loc = require(Shared.Localization)
local Factory = require(ServerStorage.ModelFactory.Surprises)
local Pieces = require(ServerStorage.ModelFactory.SurprisePieces)

return function(t)
	local cfg = Config.get("Surprises")
	local zones = Config.get("Zones")

	t.test(
		"surprises: one in every world, no model twice, all of them with a name, a hint and a task",
		function()
			local worlds, models = {}, {}
			for _, s in cfg.sites do
				t.ok(not worlds[s.world], "world " .. s.world)
				t.ok(not models[s.model], "model " .. s.model)
				worlds[s.world], models[s.model] = true, true
				t.eq(zones[s.zone].world, s.world, s.id .. " zone")
				t.ok(Factory.has(s.model), s.model .. " can be built")
				for _, k in { "surprise.", "surprise.near.", "surprise.do." } do
					t.ok(Loc.has(k .. s.model), k .. s.model)
				end
				t.ok(Loc.has("surprise.act." .. s.kind), "action of " .. s.kind)
				t.ok(L.goal(s) >= 1, s.id .. " has a goal")
			end
			for w = 1, Config.get("Campaign").finalWorld do
				t.ok(worlds[w], "world " .. w .. " has a surprise")
			end
		end
	)

	t.test(
		"surprises: they stand inside their world and away from villages, giants and each other",
		function()
			local places = L.places(cfg, zones)
			local function apart(a: Vector3, b: Vector3): number
				return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
			end
			for _, s in cfg.sites do
				local at, z = places[s.id], zones[s.zone]
				-- the city fills world 1: its surprise stands in the fields beside it
				local more = if s.world == 1 then 60 else 0
				t.ok(math.abs(s.pos[1]) + cfg.radius <= z.size[1] / 2 + more, s.id .. " x inside")
				t.ok(math.abs(s.pos[2]) + cfg.radius <= z.size[2] / 2 + more, s.id .. " z inside")
				t.ok(Pois.get(s.id) ~= nil, s.id .. " on the map")
				for _, r in Config.get("Ruins").sites do
					t.ok(
						apart(at, Pois.get(r.id) :: Vector3) >= cfg.radius + Config.get("Ruins").radius,
						s.id .. " / " .. r.id
					)
				end
				for _, g in Config.get("Siege").sites do
					t.ok(
						apart(at, Pois.get(g.id .. "Field") :: Vector3) >= cfg.radius + 40,
						s.id .. " / " .. g.id
					)
				end
				for id, o in places do
					t.ok(id == s.id or apart(at, o) > 100, s.id .. " / " .. id)
				end
			end
		end
	)

	t.test(
		"surprises: every model has its prompt, its moving pieces, and stays in its circle and part budget",
		function()
			for _, s in cfg.sites do
				local m = Factory.build(s.model)
				local parts, levers, pads, targets, movers = 0, 0, 0, 0, 0
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						parts += 1
						levers += if d.Name == "Lever" then 1 else 0
						pads += if d.Name == "Pad" then 1 else 0
						t.ok(d.Anchored, s.model .. " " .. d.Name .. " anchored")
						local flat = Vector3.new(d.Position.X, 0, d.Position.Z).Magnitude
						t.ok(flat <= cfg.radius + 4, s.model .. " " .. d.Name .. " at " .. math.floor(flat))
					elseif d:IsA("Model") then
						targets += if d.Name == "Target" then 1 else 0
						movers += if d:GetAttribute("Anim") then 1 else 0
					end
				end
				t.eq(levers, 1, s.model .. " prompts")
				t.ok(movers >= 1, s.model .. " moves")
				t.ok(parts >= 40 and parts <= 240, s.model .. " parts " .. parts)
				t.eq(targets, s.targets or 0, s.model .. " targets")
				t.eq(
					pads,
					if s.kind == "tune" then 4 elseif s.kind == "odd" then 6 else 0,
					s.model .. " pads"
				)
				m:Destroy()
			end
		end
	)

	t.test("surprises: what must be carried exists as a model with a grip", function()
		for _, k in Pieces.kinds() do
			local m = Pieces.build(k)
			t.ok(m.PrimaryPart ~= nil, k)
			t.ok(#m:GetDescendants() <= 40, k .. " is a small prop")
			t.ok(Loc.has("surprise.piece." .. k), "name of " .. k)
			m:Destroy()
		end
		for _, s in cfg.sites do
			if s.kind == "gather" then
				t.ok(table.find(Pieces.kinds(), s.piece) ~= nil, s.piece)
			end
			t.ok(s.finale == nil or cfg.finales[s.finale] ~= nil, s.id .. " finale")
		end
	end)

	t.test(
		"surprises: the first win pays most, later worlds pay more, nothing is lost by rounding",
		function()
			for w = 1, 18 do
				local a, b = L.reward(cfg, w, true), L.reward(cfg, w, false)
				t.ok(a.credits > b.credits and a.xp > b.xp and a.scrap > b.scrap, "world " .. w)
				t.eq(a.credits, math.floor(a.credits), "whole credits")
				t.ok(w == 1 or a.credits > L.reward(cfg, w - 1, true).credits, "more than the world before")
			end
		end
	)

	t.test("surprises: melodies grow by one note and never play one key three times in a row", function()
		local rng = Random.new(7)
		local function roll(): number
			return rng:NextNumber()
		end
		for round = 1, 3 do
			for _ = 1, 40 do
				local notes = L.tune(3, round, roll)
				t.eq(#notes, 2 + round, "length")
				for i, n in notes do
					t.ok(n >= 1 and n <= 4, "key " .. n)
					t.ok(i < 3 or not (notes[i - 1] == n and notes[i - 2] == n), "three in a row")
				end
			end
		end
		t.eq(#L.tune(3, 1, function()
			return 1 -- the edge a random number never reaches
		end), 3, "edge")
	end)

	t.test("surprises: the liar moves to another mirror, and every mirror can lie", function()
		local rng = Random.new(3)
		local last, seen = 0, {}
		for _ = 1, 200 do
			local n = L.other(6, last, rng:NextNumber())
			t.ok(n ~= last and n >= 1 and n <= 6, "mirror " .. n)
			seen[n], last = true, n
		end
		for i = 1, 6 do
			t.ok(seen[i], "mirror " .. i .. " was chosen")
		end
	end)

	t.test("surprises: the well gives every kind of wish and never the same twice", function()
		local outcomes = (L.ofWorld(cfg, 12) :: any).outcomes
		local rng = Random.new(11)
		local last: string?, seen = nil, {}
		for _ = 1, 300 do
			local id = L.wish(outcomes, last, rng:NextNumber())
			t.ok(id ~= last, "twice " .. id)
			seen[id], last = true, id
		end
		for id in outcomes do
			t.ok(seen[id], id .. " can happen")
			t.ok(Loc.has("surprise.wish." .. id), "text of " .. id)
		end
	end)

	t.test("surprises: eyes open in different places, waves respect the cap, an arm hits a line", function()
		local rng = Random.new(5)
		for _ = 1, 50 do
			local a = L.pick({ 1, 3, 4, 6 }, 2, function()
				return rng:NextNumber()
			end)
			t.eq(#a, 2, "two eyes")
			t.ok(a[1] ~= a[2], "different")
		end
		t.eq(#L.pick({ 5 }, 2, function()
			return 0
		end), 1, "the last one")
		t.eq(L.wave(cfg, 5, cfg.mobs.alive), 0, "full")
		t.eq(L.wave(cfg, 5, cfg.mobs.alive - 2), 2, "nearly full")
		t.near(L.lineDistance(Vector3.new(5, 9, 3), Vector3.zero, Vector3.new(10, 0, 0)), 3, 0.001, "beside")
		t.near(
			L.lineDistance(Vector3.new(14, 0, 3), Vector3.zero, Vector3.new(10, 0, 0)),
			5,
			0.001,
			"past the end"
		)
	end)
end
