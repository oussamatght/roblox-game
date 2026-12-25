--!strict
-- Phase H2: story chapters (Config/Chapters, Logic/Chapter) and the levels made in Blender (ServerStorage/Levels).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local L = require(Shared.Logic.Chapter)
local Schema = require(Shared.Logic.ProfileSchema)

return function(t)
	local cfg = Config.get("Chapters")

	t.test("chapters: every goal can be reached and has its words", function()
		for _, def in cfg.list do
			local level = require(ServerStorage.Levels[def.id]) :: any
			local gives = { keycard = true, warden = true, ines = true, choice = true, out = true }
			for _, u in def.use do
				gives[u.gives] = true
				t.ok(level.marks[u.at] ~= nil, "place " .. u.at)
				t.ok(Loc.has("ch.use." .. u.id) and Loc.has("ch.do." .. u.id), "words of " .. u.id)
				for _, f in u.needs do
					t.ok(Loc.has("ch.need." .. f), "why " .. u.id .. " needs " .. f)
				end
			end
			for _, g in def.goals do
				t.ok(gives[g.flag], g.id .. " can be reached")
				t.ok(level.marks[g.mark] ~= nil, g.id .. " has a place")
				t.ok(Loc.has("ch." .. def.id .. ".goal." .. g.id), g.id .. " text")
			end
			for _, d in def.docs do
				t.ok(level.marks[d.at] ~= nil, d.id .. " place")
				t.ok(Loc.has("ch." .. def.id .. ".doc." .. d.id), d.id .. " text")
				t.ok(Loc.has("ch." .. def.id .. ".doc." .. d.id .. ".t"), d.id .. " title")
			end
			for _, l in def.loot do
				t.ok(level.marks[l.at] ~= nil, l.at)
				t.ok(
					(l.item and Config.get("Items")[l.item] or Config.get("Ammo")[l.ammo]) ~= nil,
					l.at .. " holds something"
				)
			end
			for _, f in def.foes do
				t.ok(level.marks[f.at] ~= nil and Config.get("Zombies")[f.kind] ~= nil, f.at)
			end
			for _, id in def.boss.panels do
				t.ok(level.marks[id] ~= nil, id)
			end
			for _, id in def.escape.spots do
				t.ok(level.marks[id] ~= nil, id)
			end
			t.ok(
				level.marks[def.start] and level.marks[def.safe] and level.marks[def.save],
				"start, safe room, recorder"
			)
			t.ok(Config.get("Weapons")[def.weapon] ~= nil, "weapon")
			t.ok(Config.get("Zombies")[def.boss.kind].tier == "miniboss", "boss")
			for _, d in level.doors do
				t.ok(d[7] == "" or def.doors[d[7]] ~= nil, "door " .. d[1])
			end
		end
	end)

	t.test("chapters: every room is inside the level and marks stand in rooms", function()
		local level = require(ServerStorage.Levels.Station) :: any
		for name, m in level.marks do
			if name == "Street" then
				continue
			end
			local p, inside = m[1], false
			for _, r in level.rooms do
				inside = inside
					or (
						p[1] > r[1][1] - 1
						and p[1] < r[2][1] + 1
						and p[2] > r[1][2] - 1
						and p[2] < r[2][2] + 1
						and p[3] > r[1][3] - 1
						and p[3] < r[2][3] + 1
					)
			end
			t.ok(inside, name .. " stands in a room")
		end
	end)

	t.test("chapters: every wall has a size, a material and a slope; the stairs are walkable", function()
		local level, slopes = require(ServerStorage.Levels.Station) :: any, 0
		for i, w in level.solids do
			t.ok(#w[1] == 3 and #w[2] == 3 and type(w[4]) == "number", "solid " .. i)
			t.ok(
				pcall(function()
					return (Enum.Material :: any)[w[3]]
				end),
				"material " .. tostring(w[3])
			)
			if w[4] ~= 0 then
				slopes += 1
				t.ok(math.abs(w[4]) < 45, "a person can walk up")
			end
		end
		t.ok(slopes >= 1, "the ramp of the stairs is there")
	end)

	t.test("worlds: every plant, tree and flower bed of the frontiers and wonders exists", function()
		local W = require(ServerStorage.ModelFactory.Wonders) :: any
		for _, name in { "Frontiers", "Wonders" } do
			local seen = 0
			local function look(v: any)
				if type(v) ~= "table" then
					return
				end
				if type(v.bed) == "string" then
					seen += 1
					t.ok(W.knows(v.bed), name .. " bed " .. v.bed)
					if v.tree then
						t.ok(W.knows(v.tree), name .. " tree " .. v.tree)
					end
					for _, k in v.trees or {} do
						t.ok(W.knows(k), name .. " trees " .. k)
					end
				end
				for _, c in v do
					look(c)
				end
			end
			look(Config.get(name))
			t.ok(seen > 0, name .. " looked at")
		end
	end)

	t.test("chapters: goals follow each other, doors tell why they stay shut", function()
		local def = cfg.list[1]
		local s = L.new()
		t.eq((L.goal(def, s) :: any).id, "phone", "starts at the phone")
		t.eq(L.progress(def, s), 0, "nothing done")
		t.eq(select(2, L.door(def, "keycard", s)), "keycard", "dispatch is shut")
		t.eq(L.doorHint("keycard", s), "keycard", "no card")
		s.flags.phone, s.flags.keycard = true, true
		t.eq(L.doorHint("keycard", s), "nopower", "card but no power")
		t.eq((L.goal(def, s) :: any).id, "fuse", "then the fuse")
		local box = nil
		for _, u in def.use do
			if u.id == "fuses" then
				box = u
			end
		end
		t.eq(select(2, L.blocked(box, s)), "fuse2", "one fuse is missing")
		s.flags.fuse2 = true
		t.eq(L.blocked(box, s), nil, "both fuses")
		s.flags.fuses, s.flags.power = true, true
		t.eq(L.blocked(box, s), "have", "only once")
		t.eq(L.doorHint("keycard", s), "lockdown", "locked down")
		t.ok(L.door(def, "power", s), "the shutter opens")
		s.flags.warden = true
		t.ok(L.door(def, "keycard", s), "dispatch opens")
		t.ok(not L.door(def, "warden", s), "the way out waits for the choice")
		s.flags.ines, s.flags.choice = true, true
		t.ok(L.door(def, "warden", s), "the way out opens")
		t.ok(not L.door(def, "sealed", s) and not L.door(def, "end", s), "sealed stays sealed")
		t.ok(not L.done(def, s), "not finished")
		s.flags.out = true
		t.ok(L.done(def, s) and L.progress(def, s) == 1, "finished")
	end)

	t.test("chapters: the code, the shield and the infected", function()
		local def = cfg.list[1]
		t.ok(
			L.code(def, "0317") and not L.code(def, "317") and not L.code(def, 317) and not L.code(def, nil),
			"code"
		)
		local b, look = def.boss, Vector3.new(0, 0, -1)
		t.eq(L.shield(b, look, Vector3.new(0, 0, -10), false), b.shield, "front")
		t.eq(L.shield(b, look, Vector3.new(0, 0, 10), false), 1, "back")
		t.eq(L.shield(b, look, Vector3.new(10, 0, 0), false), 1, "side")
		t.eq(L.shield(b, look, Vector3.new(0, 0, -10), true), b.stunned, "under current")
		local s = L.new()
		local first = #L.foes(def, s)
		t.ok(first > 0 and first <= 10, "a fair start")
		s.flags.power = true
		t.ok(#L.foes(def, s) > first, "more after the power")
		s.dead.H_bull1 = true
		for _, f in L.foes(def, s) do
			t.ok(f.at ~= "H_bull1", "the dead stay dead")
		end
	end)

	t.test("chapters: saves survive, broken ones are repaired", function()
		local p = Schema.migrate({ version = 1 })
		t.ok(type(p.story.chapters) == "table" and type(p.story.paid) == "table", "old saves get the tables")
		local s = L.new()
		s.flags.phone, s.docs.desk, s.safe, s.time, s.choice = true, true, true, 12, "take"
		local HttpService = game:GetService("HttpService")
		local back = L.read(HttpService:JSONDecode(HttpService:JSONEncode(s)))
		t.ok(
			back.flags.phone and back.docs.desk and back.safe and back.time == 12 and back.choice == "take",
			"same story"
		)
		local bad = L.read({ flags = { phone = 3, [4] = true }, docs = "x", time = -5, runs = "a", safe = 1 })
		t.ok(
			not bad.flags.phone and next(bad.docs) == nil and bad.time == 0 and bad.runs == 0 and not bad.safe,
			"repaired"
		)
		s.runs = 2
		L.again(s)
		t.ok(
			next(s.flags) == nil and s.runs == 2 and s.docs.desk and not s.safe,
			"a new run keeps the papers"
		)
	end)

	t.test("chapters: films have words and stay short", function()
		local n = 0
		for id, film in require(Shared.Config.Chapters).films do
			n += 1
			local total = 0
			for _, shot in film.shots do
				total += shot.t
			end
			t.ok(total >= 5 and total <= 40, id .. " length")
			t.ok(Config.get("Story").cutscenes[id] ~= nil, id .. " is known to the film player")
		end
		t.eq(n, 5, "five films")
	end)
end
