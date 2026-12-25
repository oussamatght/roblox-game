--!strict
-- Phase E66: a softer game (Config/Balance.ease) and every world open from the start (Config/Campaign.openWorlds).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Rules = require(Shared.Logic.MissionRules)
local Survival = require(Shared.Logic.Survival)

return function(t)
	local ease = Config.get("Balance").ease
	local camp = Config.get("Campaign")
	local missions = Config.get("Missions")

	t.test("ease: every infected hits softer and falls sooner, bosses stay the toughest", function()
		for cause, k in ease.damage do
			t.ok(k > 0 and k < 1, cause .. " is softer, not gone")
		end
		t.ok(ease.damage.zombie <= 0.5, "an infected does at most half of what it did")
		local tiers: { [string]: boolean } = {}
		for _, z in Config.get("Zombies") do
			if type(z) == "table" and z.tier then
				tiers[z.tier] = true
			end
		end
		for tier in tiers do
			local k = ease.health[tier] or 1
			t.ok(k > 0 and k <= 1, tier .. " health")
		end
		t.ok(ease.health.normal < 1 and ease.health.normal <= ease.health.boss, "bosses last longer")
	end)

	t.test("ease: wounds close by themselves and health comes back slowly, never to full", function()
		local s = ease.woundCloses
		t.eq(Survival.woundsLeft(s, 3, 0), 3, "fresh")
		t.eq(Survival.woundsLeft(s, 3, s - 0.1), 3, "not yet")
		t.eq(Survival.woundsLeft(s, 3, s), 2, "one closed")
		t.eq(Survival.woundsLeft(s, 3, s * 9), 0, "all closed")
		local r = ease.recover
		t.eq(Survival.recover(r, 10, 100, r.delay - 0.1, 1), 0, "not in a fight")
		t.near(Survival.recover(r, 10, 100, r.delay, 1), r.perSecond, 1e-6)
		t.near(Survival.recover(r, 100 * r.upTo - 0.5, 100, 99, 1), 0.5, 1e-6)
		t.eq(Survival.recover(r, 90, 100, 99, 1), 0, "a medkit does the rest")
		local bal = Config.get("Balance").survival
		local whole = bal.bleedMaxStacks * (bal.bleedMaxStacks + 1) / 2 * s * bal.bleedDps * ease.damage.bleed
		t.ok(whole < 45, "the worst bleeding alone never kills a healthy player (" .. whole .. ")")
	end)

	t.test("open worlds: the first mission of a world waits for no other world", function()
		t.ok(camp.openWorlds, "every world is open")
		for n, w in camp.worlds do
			for _, id in w.required do
				local need = Rules.requirement(camp, missions, id)
				t.ok(need == nil or Rules.worldOf(camp, need) == n, id .. " only waits inside its own world")
			end
			local first = w.required[1]
			if first then
				t.eq(Rules.requirement(camp, missions, first), nil, first .. " can start at once")
				t.ok(Rules.levelOk(camp, missions[first], 1), first .. " for a new player")
			end
		end
	end)

	t.test("open worlds: the old campaign is still there behind the switch", function()
		local old = table.clone(camp)
		old.openWorlds = false
		local locked, levels = 0, 0
		for id, m in missions do
			if type(m) == "table" and m.requires then
				t.eq(Rules.requirement(old, missions, id), m.requires, id .. " waits as before")
				locked += 1
			end
			if type(m) == "table" and (m.level or 0) > 1 then
				t.ok(not Rules.levelOk(old, m, 1), id .. " asks for its level")
				levels += 1
			end
		end
		t.ok(locked > 20 and levels > 20, "checked many missions")
	end)

	t.test("open worlds: the order inside a world stays", function()
		local kept = 0
		for id, m in missions do
			if type(m) == "table" and m.requires then
				local a, b = Rules.worldOf(camp, id), Rules.worldOf(camp, m.requires)
				if a and a == b then
					t.eq(Rules.requirement(camp, missions, id), m.requires, id)
					kept += 1
				end
			end
		end
		t.ok(kept >= 18, "missions still follow each other (" .. kept .. ")")
	end)
end
