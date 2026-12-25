--!strict
-- Phase H9: chapter 3 (Config/Chapters/Transmitter): tuning wheels, the singing horns, the level under the open sky.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local L = require(Shared.Logic.Chapter)

return function(t)
	local cfg = Config.get("Chapters")
	local def = L.byId(cfg, "Transmitter")
	local level = require(ServerStorage.Levels.Transmitter) :: any

	t.test("transmitter: rooms, marks and stairs of the level", function()
		for name, m in level.marks do
			local p, inside = m[1], name == "Street"
			for _, r in level.rooms do
				local ok = true
				for k = 1, 3 do
					ok = ok and p[k] > r[1][k] - 1 and p[k] < r[2][k] + 1
				end
				inside = inside or ok
			end
			t.ok(inside, name .. " stands in a room")
		end
		local slopes = 0
		for i, w in level.solids do
			t.ok(#w[1] == 3 and #w[2] == 3 and type(w[4]) == "number", "solid " .. i)
			slopes += if w[4] ~= 0 then 1 else 0
			t.ok(math.abs(w[4]) < 45, "a person can walk up")
		end
		t.ok(slopes >= 1, "the ramp of the stairs is there")
	end)

	t.test("transmitter: the wheels", function()
		local k = def.dials
		t.eq(#k.at, #k.answer, "one number for each wheel")
		for i, at in k.at do
			t.ok(level.marks[at] ~= nil, at)
			t.ok(k.answer[i] >= 0 and k.answer[i] < k.steps, at .. " can show its number")
		end
		t.eq(L.turn(k, nil), 1, "first turn")
		t.eq(L.turn(k, k.steps - 1), 0, "round again")
		local shown = {}
		t.ok(not L.tuned(k, shown), "untouched wheels are wrong")
		for i, want in k.answer do
			t.ok(not L.tuned(k, shown), "still wrong")
			for _ = 1, want do
				shown[i] = L.turn(k, shown[i])
			end
		end
		t.ok(L.tuned(k, shown), "six, four, five")
		shown[1] = L.turn(k, shown[1])
		t.ok(not L.tuned(k, shown), "one step too far")
		t.ok(Loc.has("ch.use.tune") and Loc.has("ch.do.tune") and Loc.has("ch.need.dial"), "words")
	end)

	t.test("transmitter: the horn changes, never to a dead line while another is ready", function()
		local ids = def.boss.panels
		for step = 0, 10 do
			local roll = step / 10
			t.ok(L.horn(ids, {}, "Horn1", 10, roll) ~= "Horn1", "another one")
			t.ok(table.find(ids, L.horn(ids, {}, nil, 10, roll) :: string) ~= nil, "a real one")
			t.eq(L.horn(ids, { Horn1 = 99, Horn3 = 99 }, "Horn2", 10, roll), "Horn2", "the only ready one")
			t.eq(L.horn(ids, { Horn1 = 99, Horn2 = 99, Horn3 = 99 }, nil, 10, roll), nil, "none ready")
		end
		local b = def.boss
		t.ok(b.recharge < b.stun + b.speaks * 2, "a dead line is back before all three are used up")
		t.ok(b.sting <= 10, "a mistake is not deadly")
		t.ok(Loc.has("ch.horn.wrong"), "words")
	end)

	t.test("transmitter: the way through, step by step", function()
		local s = L.new()
		t.eq((L.goal(def, s) :: any).id, "log", "first the log")
		t.ok(L.code(def, "5318") and not L.code(def, "9090"), "the frequency that is struck out")
		t.ok(
			not L.door(def, "diesel", s) and not L.door(def, "power", s) and not L.door(def, "yard", s),
			"shut"
		)
		s.flags.log, s.flags.keycard = true, true
		t.ok(L.door(def, "diesel", s), "engine room")
		s.flags.crank, s.flags.power = true, true
		t.ok(L.door(def, "power", s) and not L.door(def, "yard", s), "bunker, but not the yard")
		s.flags.tuned = true
		t.ok(L.door(def, "yard", s) and not L.door(def, "cantor", s), "the yard, but not the studio")
		s.flags.warden = true
		t.ok(L.door(def, "cantor", s) and not L.door(def, "railway", s), "the studio, but not the railway")
		s.flags.ines, s.flags.choice = true, true
		t.ok(L.door(def, "railway", s) and not L.door(def, "end", s), "the railway")
		s.flags.out = true
		t.ok(L.done(def, s), "finished")
	end)
end
