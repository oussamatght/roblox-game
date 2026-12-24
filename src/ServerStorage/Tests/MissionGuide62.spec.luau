--!strict
-- Phase E62: mission guidance (Config/MissionGuide, Logic/MissionGuide)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local L = require(Shared.Logic.MissionGuide)
local Pois = require(Shared.Logic.Pois)

return function(t: any)
	local cfg = Config.get("MissionGuide")
	local tables = {}
	for _, lang in { "en", "fr", "ar" } do
		tables[lang] = require(Shared.Localization.More:FindFirstChild(lang) :: ModuleScript) :: any
	end

	t.test(
		"every step of every mission says what to do, how, and what to try when stuck, in every language",
		function()
			local n = 0
			for id, def in Config.get("Missions") do
				for _, s in L.steps(def.objectives, 1) do
					n += 1
					for lang, words in tables do
						for _, family in { "step.", "how.", "stuck." } do
							t.ok(
								words[family .. s.key] ~= nil,
								lang .. " " .. family .. s.key .. " (" .. id .. ")"
							)
						end
					end
					-- an order that names a place, a boss or a person has one to name
					local order = tables.en["step." .. s.key]
					if string.find(order, "{boss}", 1, true) then
						t.ok(s.boss ~= nil, id .. ": boss of " .. s.key)
					end
					if string.find(order, "{npc}", 1, true) then
						t.ok(s.npc ~= nil and Config.get("MissionRules").npcs[s.npc] ~= nil, id .. ": person")
					end
					if s.poi then
						t.ok(Pois.locKey(s.poi) ~= nil, id .. ": place " .. s.poi)
					end
				end
			end
			t.ok(n > 200, "all missions looked at: " .. n)
		end
	)

	t.test("the same blanks in every language", function()
		for key, text in tables.en do
			if
				string.match(key, "^step%.")
				or string.match(key, "^how%.")
				or string.match(key, "^stuck%.")
			then
				local want = {}
				for blank in string.gmatch(text, "{(%w+)}") do
					want[blank] = true
				end
				for _, lang in { "fr", "ar" } do
					for blank in string.gmatch(tables[lang][key], "{(%w+)}") do
						t.ok(want[blank], lang .. " " .. key .. " {" .. blank .. "}")
					end
					for blank in want do
						t.ok(
							string.find(tables[lang][key], "{" .. blank .. "}", 1, true) ~= nil,
							lang .. " " .. key .. " misses " .. blank
						)
					end
				end
			end
		end
	end)

	t.test("steps are ticked off in order and the current one is always on the card", function()
		local objectives = {}
		for i = 1, 12 do
			objectives[i] = { kind = "kill", n = i }
		end
		for index = 1, 12 do
			local steps = L.steps(objectives, index)
			t.eq(steps[index].state, "now", "now")
			t.ok(index == 1 or steps[index - 1].state == "done", "done")
			t.ok(index == 12 or steps[index + 1].state == "next", "next")
			for _, lines in { cfg.card.lines, cfg.card.linesTouch } do
				local from, to = L.window(12, index, lines)
				t.ok(from >= 1 and to <= 12 and to - from + 1 == lines, "fits")
				t.ok(index >= from and index <= to, "current step visible: " .. index)
			end
		end
	end)

	t.test("the advice follows the moment", function()
		local function say(
			topic: string,
			meters: number?,
			driving: boolean,
			below: boolean,
			idle: number
		): string
			return L.advice(cfg, topic, { meters = meters, driving = driving, below = below, idle = idle })
		end
		t.eq(say("reach", 900, false, false, 0), "how.far", "take a car")
		t.eq(say("reach", 900, true, false, 0), "how.driving", "in the car")
		t.eq(say("reach", 100, false, false, 0), "how.walk", "on foot")
		t.eq(say("interact", 10, false, false, 0), "how.interact", "on the spot")
		t.eq(say("interact", 10, false, false, cfg.stuck), "stuck.interact", "no progress")
		t.eq(say("relics", 200, false, true, 0), "how.below", "underground")
		t.eq(say("kill", nil, false, false, 0), "how.kill", "no place")
		t.eq(say("kill", 100, false, false, 0), "how.kill", "you kill where you are")
	end)

	t.test("arrows keep their distance around a corner and never pass the goal", function()
		local way = { Vector3.zero, Vector3.new(20, 0, 0), Vector3.new(20, 0, 30) }
		local p = L.along(way, 5, 7, 20)
		t.eq(#p, 7, "5, 12, 19, 26, 33, 40, 47 of 50 studs")
		t.near(p[1].at.X, 5, 1e-4, "first")
		t.near(p[4].at.Z, 6, 1e-4, "round the corner")
		t.near(p[4].dir.Z, 1, 1e-4, "and turned")
		t.eq(#L.along(way, 5, 7, 3), 3, "count")
		t.eq(#L.along({ Vector3.zero }, 5, 7, 3), 0, "nowhere to go")
	end)
end
