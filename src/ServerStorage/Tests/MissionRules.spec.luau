--!strict
-- Phase E8: uniform mission rules (failure, time limits, replay), escort objectives and NPC dialogue data.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Mission = require(Shared.Logic.Mission)
local R = require(Shared.Logic.MissionRules)
local Pois = require(Shared.Logic.Pois)
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

local function hasKey(key: string): boolean
	return Loc.t(key) ~= key
end

return function(t)
	local rules = Config.get("MissionRules")
	local missions = Config.get("Missions")

	t.test("escort objective completes on arrival and records why a run failed", function()
		local s = Mission.new("x", {
			{ kind = "interact", id = "KesslerCell" },
			{ kind = "escort", npc = "kessler", poi = "Hospital", to = "command" },
		})
		Mission.event(s, { kind = "interact", id = "KesslerCell" })
		t.eq(Mission.event(s, { kind = "arrive" }), false) -- the convoy event does not finish an escort
		t.eq(Mission.event(s, { kind = "escorted" }), true)
		t.eq(s.status, "complete")
		local f = Mission.new("y", { { kind = "escort", npc = "survivor", to = "command" } })
		Mission.fail(f, "escort")
		t.eq(f.status, "failed")
		t.eq(f.reason, "escort")
		Mission.fail(f, "time")
		t.eq(f.reason, "escort") -- the first reason sticks
	end)

	t.test("time limits: mission override, then type default", function()
		t.eq(R.timeLimit({ type = "rescue" }, rules), rules.timeLimits.rescue)
		t.eq(R.timeLimit({ type = "rescue", timeLimit = 0 }, rules), 0)
		t.eq(R.timeLimit({ type = "defend" }, rules), 0)
		t.eq(R.timeLimit({ type = "nosuchtype" }, rules), 0)
	end)

	t.test("replay: main once, side after the cooldown for reduced rewards", function()
		local main = {
			main = true,
			credits = 1000,
			xp = 500,
			tokens = 2,
			rep = { Medical = 50 },
			unlock = "airLicense",
		}
		local side = { main = false, credits = 1000, xp = 500, tokens = 2, rep = { Medical = 50 } }
		t.ok(R.replay(main, false, nil, 0), "first run")
		local ok, why = R.replay(main, true, nil, 0)
		t.ok(not ok and why == "owned", "main is played once")
		ok, why = R.replay(side, true, 100, 50)
		t.ok(not ok and why == "cooldown", "side waits for the cooldown")
		local ok2, _, repeated = R.replay(side, true, 100, 150)
		t.ok(ok2 and repeated, "side replays after the cooldown")
		local full = R.rewards(main, rules, false)
		t.eq(full.credits, 1000)
		t.eq(full.unlock, "airLicense")
		local again = R.rewards(main, rules, true)
		t.eq(again.credits, math.floor(1000 * rules.replay.credits))
		t.eq(again.xp, math.floor(500 * rules.replay.xp))
		t.eq(again.unlock, nil)
		t.ok(again.credits < full.credits, "replays pay less")
	end)

	t.test("squad wipe needs everybody down", function()
		t.ok(not R.wiped({}), "empty squad")
		t.ok(
			not R.wiped({ { dead = true, downed = false }, { dead = false, downed = false } }),
			"one still up"
		)
		t.ok(R.wiped({ { dead = true, downed = false }, { dead = false, downed = true } }), "dead + downed")
		local fails = R.failConditions(
			{ type = "escort", objectives = { { kind = "escort" }, { kind = "convoy" } } },
			rules
		)
		t.ok(
			(table.find(fails, "wipe") ~= nil) == rules.wipeFails
				and table.find(fails, "time")
				and table.find(fails, "escort")
				and table.find(fails, "convoy"),
			"all conditions listed"
		)
	end)

	t.test("escort missions point at real NPCs and places", function()
		local n = 0
		for id, m in missions do
			for _, o in m.objectives do
				if o.kind == "escort" then
					n += 1
					t.ok(rules.npcs[o.npc] ~= nil, id .. " npc " .. tostring(o.npc))
					t.ok(Pois.get(o.to) ~= nil, id .. " destination " .. tostring(o.to))
					local lines = rules.npcs[o.npc].lines
					for _, moment in { "start", "hurt", "arrive", "ride" } do
						t.ok(hasKey("esc." .. lines .. "." .. moment), id .. " line " .. moment)
					end
					t.ok(hasKey("radio." .. lines), id .. " speaker")
				end
			end
		end
		t.ok(n >= 4, "escort objectives in use: " .. n)
		t.ok(
			missions.find_kessler.objectives[#missions.find_kessler.objectives].kind == "escort",
			"Kessler walks home"
		)
	end)

	t.test("every failure reason, board reason and dialogue line is localized", function()
		for _, r in rules.failReasons do
			t.ok(hasKey("fail.why." .. r), "fail.why." .. r)
		end
		for _, r in { "wipe", "time", "convoy", "escort" } do
			t.ok(hasKey("fail." .. r), "fail." .. r)
		end
		for _, r in { "level", "locked", "owned", "cooldown", "retry", "busy", "unknown" } do
			t.ok(hasKey("mission.reason." .. r), "mission.reason." .. r)
		end
		local story = Config.get("Story")
		for npc, nodes in Config.get("Dialogue").npcs do
			t.ok(story.npcs[npc] ~= nil, npc .. " is a story NPC")
			for name, node in nodes do
				if node.line then
					t.ok(hasKey(node.line), npc .. "." .. name)
				end
				for _, c in node.choices or {} do
					t.ok(hasKey(c.key), c.key)
				end
			end
		end
		t.ok(hasKey("obj.escort") and hasKey("dlg.work.has") and hasKey("dlg.work.none"), "shared keys")
	end)
end
