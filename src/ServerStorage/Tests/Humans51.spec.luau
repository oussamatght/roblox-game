--!strict
-- Phase E51: armed people: gangs, survivors, their aim, their pose, and the missions of the wrecked places.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Humans = require(Shared.Logic.Humans)
local Ruins = require(Shared.Logic.Ruins)
local Mission = require(Shared.Logic.Mission)
local Pois = require(Shared.Logic.Pois)
local Pose = require(Shared.Logic.CreaturePose)
local Loc = require(Shared.Localization)

return function(t)
	local cfg = Config.get("Humans")

	t.test("people: every type has a body, a gun that exists and a name", function()
		local weapons = Config.get("Weapons")
		for id, s in cfg.types do
			t.ok(ServerStorage.ArtLibrary.Creatures:FindFirstChild(s.art) ~= nil, id .. " body " .. s.art)
			t.ok((weapons.weapons or weapons)[s.weapon] ~= nil, id .. " gun " .. s.weapon)
			t.ok(Loc.has(s.nameKey), id .. " name")
			t.ok(s.mag > 0 and s.burst[1] <= s.burst[2] and s.pause[1] > 0, id .. " fires in bursts")
		end
	end)

	t.test("people: every world has a gang with a leader, and survivors are on our side", function()
		for w = 1, Config.get("Campaign").finalWorld do
			local team = Humans.gang(cfg, w)
			t.ok(#team >= 4 and #team <= 6, "size in world " .. w)
			local elite = 0
			for _, id in team do
				t.eq(cfg.types[id].side, "foe", id)
				elite += if cfg.types[id].tier == "elite" then 1 else 0
			end
			t.eq(elite, 1, "one leader in world " .. w)
		end
		for _, id in cfg.friends do
			t.eq(cfg.types[id].side, "ally", id)
		end
		local a, b = Humans.stats(cfg, "Raider", 1), Humans.stats(cfg, "Raider", 6)
		t.ok(b.hp > a.hp and b.damage > a.damage, "tougher later")
		t.eq(a.hp, cfg.types.Raider.hp, "world 1 is the plain type")
	end)

	t.test("people: aim warms up, movement and cover help, only a few aim at one player", function()
		local s = Humans.stats(cfg, "Raider", 1)
		local base = Humans.chance(cfg, s, 40, 0, false, 10, 1)
		t.ok(Humans.chance(cfg, s, 40, 0, false, 0, 1) < base, "first shots go wide")
		t.ok(Humans.chance(cfg, s, 40, 16, false, 10, 1) < base, "running target")
		t.ok(Humans.chance(cfg, s, 40, 0, true, 10, 1) < base, "crouched target")
		t.ok(Humans.chance(cfg, s, 120, 0, false, 10, 1) < base, "far target")
		t.ok(Humans.chance(cfg, s, 40, 0, false, 10, cfg.brain.aimers + 1) < base * 0.5, "the rest suppress")
	end)

	t.test("people: a whole gang needs several seconds to bring down a fresh player in the open", function()
		for _, w in { 1, 7, 13, 18 } do
			local dps = 0
			for i, id in Humans.gang(cfg, w) do
				local s = Humans.stats(cfg, id, w)
				local rounds = (s.burst[1] + s.burst[2]) / 2
				local cycle = rounds * s.interval + (s.pause[1] + s.pause[2]) / 2
				dps += rounds / cycle * s.damage * Humans.chance(cfg, s, 40, 0, false, 10, i)
			end
			t.ok(dps < 40, string.format("world %d deals %.1f per second", w, dps))
			t.ok(dps > 4, "world " .. w .. " is a threat")
		end
	end)

	t.test("people: eyes: range, night, crouching, the back of the head", function()
		local s = Humans.stats(cfg, "Raider", 1)
		local look = Vector3.new(0, 0, -1)
		local far = Vector3.new(0, 0, -s.range * 0.8)
		t.ok(Humans.notices(cfg, s, look, far, false, false, false), "in front")
		t.ok(not Humans.notices(cfg, s, look, far, false, true, false), "too dark")
		t.ok(not Humans.notices(cfg, s, look, far, false, false, true), "crouched")
		t.ok(not Humans.notices(cfg, s, look, -far, false, false, false), "behind")
		t.ok(Humans.notices(cfg, s, look, -far, true, false, false), "alerted")
		t.ok(Humans.notices(cfg, s, look, Vector3.new(0, 0, 6), false, false, false), "right behind: heard")
	end)

	t.test("people: legs: cover to reload, close in, back off, close infected first", function()
		local s = Humans.stats(cfg, "Mercenary", 7)
		t.eq(Humans.move(s, 40, true, true, 1), "cover", "reload")
		t.eq(Humans.move(s, 40, false, true, 0.1), "cover", "hurt")
		t.eq(Humans.move(s, 150, false, true, 1), "advance", "far")
		t.eq(Humans.move(s, 5, false, true, 1), "retreat", "too close")
		t.eq(Humans.move(s, 44, false, true, 1), "strafe", "good distance")
		t.ok(Humans.priority(12, "infected") < Humans.priority(12, "player"), "teeth first")
		t.ok(Humans.priority(60, "player") < Humans.priority(60, "infected"), "then the player")
	end)

	local function pose(gait: string, state: string, tele: string?): Pose.Pose
		return Pose.sample({
			gait = gait,
			state = state,
			telegraph = tele,
			t = 0,
			phase = 1.2,
			swing = 1,
			armRaise = 1.5,
			lunge = 0,
			dead = 0,
			enraged = false,
			seed = 0,
		})
	end
	-- how far the right arm is raised forward (radians), measured on the arm itself
	local function raised(p: Pose.Pose): number
		local down = p.rs:VectorToWorldSpace(-Vector3.yAxis)
		return math.acos(math.clamp(down:Dot(-Vector3.yAxis), -1, 1))
	end

	t.test(
		"people: the gun is up while aiming, lower on patrol and while reloading, also on one knee",
		function()
			local aim, walk = raised(pose("soldier", "Attack")), raised(pose("soldier", "Wander"))
			t.ok(aim > 1.4 and aim < 2, "at the shoulder: " .. aim)
			t.ok(walk < aim - 0.5, "low on patrol: " .. walk)
			t.ok(raised(pose("soldier", "Reload")) < aim - 0.3, "down to reload")
			t.ok(raised(pose("soldier", "Attack", "crouch")) > 1.4, "kneeling")
			t.ok(
				pose("soldier", "Attack", "crouch").lift < pose("soldier", "Attack").lift - 0.5,
				"lower body"
			)
		end
	)

	t.test("poses: every gait of the infected still moves in its own way", function()
		local gaits = { "shamble", "sprint", "hulk", "crawl", "beast", "drift", "flyer", "soldier" }
		for i, a in gaits do
			for j = i + 1, #gaits do
				local p, q = pose(a, "Chase"), pose(gaits[j], "Chase")
				local same = p.rs:FuzzyEq(q.rs, 1e-3)
					and p.rh:FuzzyEq(q.rh, 1e-3)
					and p.body:FuzzyEq(q.body, 1e-3)
				t.ok(not same, a .. " / " .. gaits[j])
			end
		end
		-- runners lean in and pump their arms
		local p, plain = pose("sprint", "Chase"), pose("none", "Chase")
		t.ok(not p.rs:FuzzyEq(plain.rs, 1e-3), "sprint is not the plain walk")
	end)

	t.test("missions: No One Left Behind in every world: ask, clear, wipe out, return", function()
		local missions = Config.get("Missions")
		for _, sg in Config.get("Siege").sites do
			local id = Ruins.missionId(sg.world)
			local def = missions[id]
			t.ok(def ~= nil, id)
			t.ok(Loc.has(def.nameKey) and Loc.has(def.descKey), id .. " texts")
			local st = Mission.new(id, def.objectives)
			local kinds = {}
			for _, o in def.objectives do
				table.insert(kinds, o.kind)
				t.ok(Pois.get(o.poi) ~= nil, id .. " place " .. tostring(o.poi))
				if o.kind ~= "reach" then
					t.ok(
						not Mission.event(st, { kind = o.kind, id = "elsewhere" }),
						"wrong place does not count"
					)
				end
				t.ok(Mission.event(st, { kind = o.kind, id = o.poi, poi = o.poi }), id .. " " .. o.kind)
			end
			t.eq(Mission.current(st), nil, id .. " finished")
			t.eq(table.concat(kinds, ","), "reach,recruit,purge,rout,reach", id .. " steps")
		end
		for _, k in { "recruit", "purge", "rout" } do
			t.ok(Loc.has("obj." .. k), "obj." .. k)
		end
	end)
end
