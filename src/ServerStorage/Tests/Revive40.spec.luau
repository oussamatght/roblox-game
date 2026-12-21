--!strict
-- Phase E40: revive rework (no bleed-out, wait / give up, rejoin a teammate) and progress that survives a save.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ProfileStore = require(game:GetService("ServerScriptService").Server.Lib.ProfileStore)
local Coop = require(Shared.Logic.Coop)
local Config = require(Shared.Config)
local Table = require(Shared.Util.Table)

local function fakeStore()
	local s = { data = {} }
	function s.UpdateAsync(self, key, fn)
		local new = fn(Table.deepClone(self.data[key]))
		if new ~= nil then
			self.data[key] = Table.deepClone(new)
		end
		return self.data[key]
	end
	return s
end

return function(t)
	t.test("revive takes 5 s and there is no bleed-out setting left", function()
		local b = Config.get("Balance") :: any
		t.eq(b.reviveSeconds, 5)
		t.ok(b.downedBleedSeconds == nil, "bleed-out removed")
		t.ok(b.downedHitPenalty == nil, "hits while downed change nothing")
		t.ok(b.reviveXp > 0, "reviver still earns XP")
		local d = Config.get("Coop").downed
		t.ok(d.rejoinWindow > 0 and d.rejoinCooldown > 0 and d.landOffset > 0 and d.bossRadius > 0)
		t.ok(d.giveUpConfirm > 0, "give up asks for a second press")
	end)

	t.test("rejoin picks a boss fight first, then a mission, then the nearest", function()
		t.eq(
			Coop.pickRejoin({
				{ key = "near", ok = true, boss = false, mission = false, dist = 10 },
				{ key = "mission", ok = true, boss = false, mission = true, dist = 500 },
				{ key = "boss", ok = true, boss = true, mission = false, dist = 900 },
			}),
			"boss"
		)
		t.eq(
			Coop.pickRejoin({
				{ key = "far", ok = true, boss = false, mission = false, dist = 300 },
				{ key = "near", ok = true, boss = false, mission = false, dist = 20 },
			}),
			"near"
		)
		t.eq(
			Coop.pickRejoin({
				{ key = "downedBoss", ok = false, boss = true, mission = true, dist = 5 },
				{ key = "ok", ok = true, boss = false, mission = false, dist = 800 },
			}),
			"ok",
			"unreachable teammates are skipped"
		)
		t.eq(Coop.pickRejoin({}), nil, "alone: nobody to rejoin")
		t.eq(
			Coop.pickRejoin({ { key = "x", ok = false, boss = false, mission = false, dist = 1 } }),
			nil,
			"everyone down: nobody to rejoin"
		)
	end)

	t.test("downed and rejoin text in every language", function()
		for _, key in
			{
				"downed.choose",
				"downed.waiting",
				"downed.wait",
				"downed.giveUp",
				"downed.giveUpConfirm",
				"revive.needed",
				"revive.gaveUp",
				"rejoin.button",
				"pause.rejoin",
				"rejoin.arrived",
				"rejoin.refused",
				"rejoin.why.expired",
				"rejoin.why.cooldown",
				"rejoin.why.dead",
				"rejoin.why.seated",
				"rejoin.why.trial",
				"rejoin.why.none",
			}
		do
			for _, lang in { "en", "ar", "fr" } do
				local tbl = require(Shared.Localization:FindFirstChild(lang) :: ModuleScript) :: any
				t.ok(tbl[key] ~= nil, key .. " in " .. lang)
			end
		end
	end)

	t.test("campaign progress survives a save and a load on another server", function()
		local store = fakeStore()
		local clock = 1000
		local function mk(job: string)
			return ProfileStore.new(store :: any, {
				jobId = job,
				now = function()
					return clock
				end,
				wait = function() end,
				retries = 2,
				lockRetries = 1,
			})
		end
		local a = mk("A")
		local p = a:load("u_1")
		t.ok(p ~= nil, "loaded")
		p.level, p.xp, p.credits = 12, 345, 4321
		p.story.missions.lost_signal = true
		p.story.missions.first_horde = true
		p.story.worlds.unlocked[2] = true
		p.story.worlds.completed[1] = true
		p.owned.weapons.WASP = true
		p.stats.revives = 3
		t.ok(a:save("u_1", p, true), "saved and released")
		local q = mk("B"):load("u_1")
		t.ok(q ~= nil, "loaded on another server")
		t.eq(q.level, 12)
		t.eq(q.xp, 345)
		t.eq(q.credits, 4321)
		t.ok(q.story.missions.lost_signal == true and q.story.missions.first_horde == true, "missions kept")
		t.ok(q.story.worlds.unlocked[2] == true and q.story.worlds.completed[1] == true, "worlds kept")
		t.ok(q.owned.weapons.WASP == true, "bought gun kept")
		t.eq(q.stats.revives, 3)
	end)
end
