--!strict
-- Phase E58: shot limbs (Config/Wounds, Logic/Wounds) and bodies that only look dead
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Wounds = require(Shared.Logic.Wounds)
local HitScan = require(Shared.Logic.HitScan)
local Pose = require(Shared.Logic.CreaturePose)
local Loc = require(Shared.Localization)

return function(t: any)
	local cfg = Config.get("Wounds")

	t.test("a shot finds the limb it strikes, from every side and at every size", function()
		for _, scale in { 0.8, 1, 1.45 } do
			for turn = 0, 330, 30 do
				local body = CFrame.new(40, 3 * scale, -20) * CFrame.Angles(0, math.rad(turn), 0)
				-- from the front, a little to the right of its middle line, at the height of the knees
				local eye = body * (Vector3.new(0, 1.5, -20) * scale)
				local function at(x: number, y: number): string
					local target = body * (Vector3.new(x, y, 0) * scale)
					return Wounds.zone(cfg, eye, (target - eye).Unit, body, scale)
				end
				t.eq(at(0.4, -1.6), "legs", "right knee")
				t.eq(at(-0.4, -2.5), "legs", "left foot")
				t.eq(at(0.1, 0.4), "body", "chest")
				t.eq(at(1.1, 0.3), "right", "right arm")
				t.eq(at(-1.1, 0.3), "left", "left arm")
			end
		end
		t.eq(
			Wounds.zone(cfg, Vector3.new(0, 50, 0), Vector3.new(0, -1, 0), CFrame.new(0, 3, 0), 1),
			"body",
			"from above"
		)
	end)

	t.test("a shot at the middle of a hanging arm strikes it, and counts as that arm", function()
		for _, scale in { 0.8, 1, 1.45 } do
			for turn = 0, 315, 45 do
				local body = CFrame.new(-12, 3 * scale, 9) * CFrame.Angles(0, math.rad(turn), 0)
				for side = -1, 1, 2 do
					local eye = body * (Vector3.new(0, 1.5, -20) * scale)
					local target = body * (Vector3.new(1.5 * side, -0.2, 0) * scale)
					local dir = (target - eye).Unit
					local a, b, r = Wounds.arm(cfg, body, scale, side)
					t.ok(HitScan.rayCapsule(eye, dir, a, b, r) ~= nil, "struck")
					local name = if side == 1 then "right" else "left"
					t.eq(Wounds.zone(cfg, eye, dir, body, scale), name, name)
					local wide = (body * (Vector3.new(2.6 * side, 0, 0) * scale) - eye).Unit
					t.eq(HitScan.rayCapsule(eye, wide, a, b, r), nil, "past the hand is a miss")
				end
			end
		end
	end)

	t.test("legs: limps first, then crawls; each happens once", function()
		local w = Wounds.new()
		t.eq(Wounds.hurt(cfg, w, "legs", cfg.leg.limp * 0.9), nil, "holds")
		t.eq(Wounds.hurt(cfg, w, "legs", cfg.leg.limp * 0.2), "limp", "limps")
		t.eq(Wounds.hurt(cfg, w, "legs", 0.01), nil, "still limps")
		local speed = Wounds.effect(cfg, w)
		t.ok(speed < 1 and speed > cfg.leg.crawlSpeed, "slower")
		t.eq(Wounds.hurt(cfg, w, "legs", cfg.leg.crawl), "crawl", "falls")
		t.eq(Wounds.hurt(cfg, w, "legs", 1), nil, "cannot fall twice")
		local s2, d2 = Wounds.effect(cfg, w)
		t.ok(s2 < speed and s2 > 0.1 and d2 < 1, "crawls, still dangerous")
		-- one big hit skips the limp
		t.eq(Wounds.hurt(cfg, Wounds.new(), "legs", 0.6), "crawl", "a heavy round takes both")
		t.ok(cfg.leg.crawl < 1, "it can fall before it dies")
	end)

	t.test("arms: weaker and slower, both together more than one", function()
		local w = Wounds.new()
		t.eq(Wounds.hurt(cfg, w, "right", cfg.arm.breaks + 0.01), "armR", "right arm")
		local _, d1, c1 = Wounds.effect(cfg, w)
		t.ok(d1 < 1 and c1 > 1, "one arm")
		t.eq(Wounds.hurt(cfg, w, "left", cfg.arm.breaks + 0.01), "armL", "left arm")
		local s, d2, c2 = Wounds.effect(cfg, w)
		t.ok(d2 < d1 and c2 > c1 and s == 1, "both arms, still on its feet")
		t.eq(Wounds.hurt(cfg, w, "body", 5), nil, "the chest is no limb")
	end)

	t.test("only creatures with legs to lose fall; bosses and plates never", function()
		local z = Config.get("Zombies")
		local n = 0
		for id, c in z do
			local can = Wounds.canFall(cfg, c.tier, c.kin or id, Pose.gait(c, id), c.plates or 0)
			if can then
				n += 1
				t.ok(c.tier ~= "boss" and c.tier ~= "miniboss" and not c.plates, id)
			end
		end
		t.ok(n >= 40, "most ordinary infected can: " .. n)
		t.ok(not Wounds.canFall(cfg, "normal", "Crawler", "crawl", 0), "a crawler crawls already")
	end)

	t.test("a lying body is hit low and missed high", function()
		local body = CFrame.new(0, 3, 0)
		local a, b, head = Wounds.lying(cfg, body, 1)
		t.ok(a.Y > 0 and a.Y < 1.6 and b.Y > 0 and head.Y > 0.6, "above the ground")
		t.ok(head.Z < b.Z and b.Z < a.Z, "head in front")
		local function hits(y: number): boolean
			return HitScan.rayCapsule(Vector3.new(20, y, 0), -Vector3.xAxis, a, b, 1.2) ~= nil
		end
		t.ok(hits(0.8), "low shot")
		t.ok(not hits(4), "a shot at chest height goes over it")
	end)

	t.test("a pretender hears runners early and misses who sneaks", function()
		local r = cfg.fallen.range
		t.ok(r.crouch < r.stand and r.stand < r.run, "order")
		t.ok(Wounds.notices(cfg, r.stand - 0.5, 8, false), "walking close")
		t.ok(not Wounds.notices(cfg, r.stand - 0.5, 0, true), "sneaking past")
		t.ok(Wounds.notices(cfg, r.run - 0.5, 24, false), "running past")
		t.ok(not Wounds.notices(cfg, r.run + 1, 24, false), "far away")
		t.ok(cfg.fallen.rise >= 1, "there is time to run")
		t.ok(cfg.fallen.alive > 0.1 and cfg.fallen.alive < 0.7, "most bodies are only bodies")
	end)

	t.test("texts exist in all three languages", function()
		for _, key in { "wound.crawl", "wound.arm", "body.name", "body.search", "body.grab", "test.fallen" } do
			t.ok(Loc.has(key), key)
		end
	end)
end
