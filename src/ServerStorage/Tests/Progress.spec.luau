--!strict
-- Phase 9: skills/classes, reputation gates, outposts, operations, Zone C/D layouts, chapter 4 data.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Skills = require(Shared.Logic.Skills)
local Shops = require(Shared.Logic.Shops)
local Schema = require(Shared.Logic.ProfileSchema)
local Pois = require(Shared.Logic.Pois)

return function(t)
	local cfg = Config.get("Skills")
	t.test("six classes, 3 branches x 5 tiers each", function()
		local n = 0
		for _, c in cfg.classes do
			n += 1
			t.eq(#c.branches, 3)
		end
		t.eq(n, 6)
		local nodes = 0
		for _ in cfg.nodes do
			nodes += 1
		end
		t.eq(nodes, 6 * 3 * cfg.tiers)
	end)
	t.test("skill unlock order, class and points are enforced", function()
		local p = Schema.default()
		p.skills.class, p.skills.points = "Medic", 0
		t.eq(select(2, Skills.canUnlock(p, cfg, "Medic.triage.1")), "points")
		p.skills.points = 10
		t.eq(select(2, Skills.canUnlock(p, cfg, "Medic.triage.2")), "order")
		t.eq(select(2, Skills.canUnlock(p, cfg, "Heavy.plates.1")), "class")
		t.ok(Skills.canUnlock(p, cfg, "Medic.triage.1"), "tier 1 ok")
		p.skills.unlocked["Medic.triage.1"] = true
		p.skills.unlocked["Medic.triage.2"] = true
		local fx = Skills.effects(p, cfg)
		t.ok(math.abs(fx.ReviveMult - (1 - 0.08 * 2)) < 1e-6, "mult stacks per tier")
		t.eq(Skills.spent(p, cfg), 2)
		p.skills.class = "Heavy"
		t.eq(Skills.effects(p, cfg).ReviveMult, nil)
	end)
	t.test("reputation gates block shop offers until the rank is reached", function()
		local rep = Config.get("Reputation")
		local p = Schema.default()
		p.level, p.credits = 99, 1e9
		local offer = {
			id = "TITAN",
			kind = "vehicle",
			nameKey = "",
			price = 1,
			currency = "credits",
			level = 1,
			tier = 1,
		}
		t.eq(select(2, Shops.canBuy(offer, p, 9, rep)), "rep")
		p.reputation.Garage = rep.thresholds[2]
		t.ok(Shops.canBuy(offer, p, 9, rep), "rank 2 unlocks")
		for id in rep.gates do
			local known = Config.get("Vehicles").vehicles[id]
				or Config.get("Items")[id]
				or Config.get("Attachments")[id]
				or Config.get("Weapons")[id]
			t.ok(known ~= nil, "gate target exists: " .. id)
		end
	end)
	t.test("outposts resolve to POIs and are unlocked by real missions", function()
		local missions = Config.get("Missions")
		for id, o in Config.get("Outposts") do
			t.ok(Pois.get(o.poi) ~= nil, id .. " poi")
			if o.unlockedBy then
				t.ok(missions[o.unlockedBy] ~= nil, id .. " unlocker")
			end
		end
	end)
	t.test("operation pools reference valid kinds", function()
		local kinds = {
			kills = true,
			headshots = true,
			zoneKills = true,
			missions = true,
			rescues = true,
			revives = true,
			drive = true,
			boss = true,
			events = true,
		}
		local ops = Config.get("Operations")
		for _, pool in { ops.daily, ops.weekly } do
			for _, op in pool do
				t.ok(kinds[op.kind] == true, op.id)
				t.ok(op.zone == nil or Config.get("Zones")[op.zone] ~= nil, op.id .. " zone")
			end
		end
		t.ok(#ops.daily >= ops.dailyCount and #ops.weekly >= ops.weeklyCount, "pool sizes")
	end)
	t.test("zone C/D layouts and chapter 4 missions resolve", function()
		for _, zid in { "C", "D" } do
			for _, b in Config.get("ZoneLayouts")[zid].buildings do
				t.ok(Pois.get(b.name) ~= nil, b.name)
			end
		end
		for id, m in Config.get("Missions") do
			if m.chapter == 4 then
				for _, o in m.objectives do
					if o.poi then
						t.ok(Pois.get(o.poi) ~= nil, id .. " poi " .. o.poi)
					end
					if o.kind == "boss" then
						t.ok(Config.get("Zombies")[o.boss].phases ~= nil, id .. " boss phases")
					end
				end
			end
		end
		for _, c in Config.get("Story").collectibles do
			t.ok(Pois.get(c.poi) ~= nil, c.id .. " poi")
		end
	end)
end
