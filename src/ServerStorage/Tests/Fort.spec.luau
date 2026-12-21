--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fort = require(Shared.Logic.Fort)
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

return function(t)
	local cfg = Config.get("FortDefense")

	t.test("shared tier is the best present, defenses scale up", function()
		t.eq(Fort.sharedTier({}), 0)
		t.eq(Fort.sharedTier({ 1, 3, 2 }), 3)
		local prev = -1
		for tier = 0, 3 do
			local d = Fort.defenseTier(cfg, tier)
			t.ok(#d.slots >= (prev < 0 and 0 or #Fort.defenseTier(cfg, tier - 1).slots), "slots grow")
			t.ok(d.damage >= math.max(prev, 0), "damage grows")
			prev = d.damage
		end
		t.ok(Fort.gateHp(cfg, 3) > Fort.gateHp(cfg, 0))
		t.ok(Fort.warnSeconds(cfg, 2) > Fort.warnSeconds(cfg, 0))
	end)

	t.test("siege needs night, players, first delay and interval", function()
		local s = cfg.siege
		local t0 = 0
		local later = s.firstDelay + s.interval + 1
		t.ok(Fort.canSiege(cfg, later, 0, t0, true, 1))
		t.ok(not Fort.canSiege(cfg, later, 0, t0, true, 0), "no players")
		t.ok(not Fort.canSiege(cfg, later, 0, t0, not s.nightOnly, 1) or not s.nightOnly, "day")
		t.ok(not Fort.canSiege(cfg, s.firstDelay - 1, -s.interval, t0, true, 1), "first delay")
		t.ok(not Fort.canSiege(cfg, later, later - 5, t0, true, 1), "interval")
		for i, w in s.waves do
			t.ok(Fort.waveSize(w) > 0, "wave " .. i)
			for id in w do
				t.ok(Config.get("Zombies")[id] ~= nil, id)
			end
		end
	end)

	t.test("course checkpoints advance in order and finish", function()
		local i = 1
		for _, cp in cfg.course.checkpoints do
			t.eq(Fort.courseStep(cfg, i, cp.x + 100, cp.z), i) -- far away: no progress
			i = Fort.courseStep(cfg, i, cp.x + 1, cp.z - 1)
		end
		t.ok(Fort.courseDone(cfg, i))
		-- skipping ahead does not count
		t.eq(Fort.courseStep(cfg, 1, cfg.course.checkpoints[3].x, cfg.course.checkpoints[3].z), 1)
	end)

	t.test("rewards rate-limit, drill points, stars", function()
		t.ok(Fort.rewardDue(nil, 5, 600))
		t.ok(not Fort.rewardDue(100, 500, 600))
		t.ok(Fort.rewardDue(100, 700, 600))
		t.eq(Fort.drillPoints(false, true), 1)
		t.eq(Fort.drillPoints(true, false), 2)
		t.eq(Fort.drillPoints(true, true), 4)
		t.eq(Fort.stars(2, 3), "★★☆")
	end)

	t.test("every upgrade has decor and its text exists", function()
		for id in Config.get("BaseUpgrades") do
			t.ok(cfg.decor[id] ~= nil, "decor for " .. id)
		end
		for _, k in
			{
				"siege.warn",
				"siege.wave",
				"siege.cleared",
				"siege.breached",
				"comms.title",
				"course.done",
				"drill.done",
			}
		do
			t.ok(Loc.has(k), k)
		end
	end)
end
