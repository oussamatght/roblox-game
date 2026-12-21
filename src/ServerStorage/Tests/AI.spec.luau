--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AI = require(Shared.Logic.ZombieAI)
local Director = require(Shared.Logic.Director)
local Loot = require(Shared.Logic.Loot)
local Config = require(Shared.Config)

local function inputs(o: any)
	local base = {
		hp = 100,
		stunned = false,
		seesTarget = false,
		heardNoise = false,
		inAttackRange = false,
		lostFor = 0,
		loseAfter = 6,
		special = false,
		fleeing = false,
		arrivedInvestigate = false,
		idleFor = 0,
	}
	for k, v in o do
		base[k] = v
	end
	return base
end

return function(t)
	t.test("state machine: see -> alert -> chase -> attack -> lose -> investigate", function()
		t.eq(AI.nextState("Idle", inputs({ seesTarget = true })), "Alert")
		t.eq(AI.nextState("Alert", inputs({ seesTarget = true })), "Chase")
		t.eq(AI.nextState("Chase", inputs({ seesTarget = true, inAttackRange = true })), "Attack")
		t.eq(AI.nextState("Chase", inputs({ lostFor = 2 })), "Chase")
		t.eq(AI.nextState("Chase", inputs({ lostFor = 9 })), "Investigate")
		t.eq(AI.nextState("Idle", inputs({ heardNoise = true })), "Investigate")
		t.eq(AI.nextState("Investigate", inputs({ arrivedInvestigate = true })), "Idle")
		t.eq(AI.nextState("Idle", inputs({ idleFor = 5 })), "Wander")
	end)
	t.test("dead/stunned/flee take priority", function()
		t.eq(AI.nextState("Chase", inputs({ hp = 0, seesTarget = true })), "Dead")
		t.eq(AI.nextState("Chase", inputs({ stunned = true, seesTarget = true })), "Stunned")
		t.eq(AI.nextState("Chase", inputs({ fleeing = true })), "Flee")
	end)
	t.test("perception math", function()
		local fwd = Vector3.new(0, 0, -1)
		t.ok(AI.inSightCone(fwd, Vector3.new(0, 0, -30), 140, 70))
		t.ok(not AI.inSightCone(fwd, Vector3.new(0, 0, 30), 140, 70))
		t.ok(not AI.inSightCone(fwd, Vector3.new(0, 0, -100), 140, 70))
		t.ok(AI.canHear(50, 100, 0.8))
		t.ok(not AI.canHear(90, 100, 0.8))
	end)
	t.test("tick LOD: close fast, far slow, beyond sleep nil", function()
		t.eq(AI.tickInterval(20, 220), 0.1)
		t.eq(AI.tickInterval(80, 220), 0.25)
		t.eq(AI.tickInterval(180, 220), 0.5)
		t.eq(AI.tickInterval(300, 220), nil)
	end)
	t.test("director cycles phases and silences in safe zone", function()
		local s = Director.new()
		local i = { sinceCombat = 10, ammoFraction = 1, missionStage = 0, playerCount = 2, inSafe = false }
		local seen = {}
		for _ = 1, 400 do
			Director.step(s, 1, i)
			seen[s.phase] = true
		end
		t.ok(seen.BuildUp and seen.Peak and seen.Relief)
		t.eq(
			Director.pressure(
				s,
				{ sinceCombat = 0, ammoFraction = 1, missionStage = 0, playerCount = 1, inSafe = true }
			),
			0
		)
		t.ok(Director.activeCap(30, 4, 1 / 20) < Director.activeCap(30, 4, 1 / 60))
	end)
	t.test("loot roll is weighted, deterministic and bounded", function()
		local cfg = Config.get("LootTables")
		local n = 0
		local out = Loot.roll(cfg.base, cfg.B, 50, function()
			n += 1
			return (n * 0.6180339) % 1
		end)
		t.eq(#out, 50)
		for _, d in out do
			t.ok(d.amount >= 1)
		end
	end)
	t.test("zombie roster sanity: bosses excluded from random spawn, stalker night-only", function()
		local z = Config.get("Zombies")
		t.eq(z.Abomination.weight, 0)
		t.ok(z.Stalker.nightOnly)
		for id, c in z do
			t.ok(c.hp > 0 and c.speed > 0, id)
		end
	end)
end
