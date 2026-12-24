--!strict
-- Phase E60: the animation budget of a crowd (Logic/AnimLod, Config/Perf.animLod)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local AnimLod = require(Shared.Logic.AnimLod)

return function(t: any)
	local cfg = Config.get("Perf").animLod

	t.test("a few bodies all move every frame, a crowd shares", function()
		t.eq(AnimLod.cut({ 3, 5, 9 }, cfg), cfg.near, "few: the usual range")
		local crowd = {}
		for i = 1, 60 do
			table.insert(crowd, i * 0.5)
		end
		local cut = AnimLod.cut(crowd, cfg)
		local full, sum = 0, 0
		for _, d in crowd do
			local n = AnimLod.every(cfg, d, cut, true, false, true)
			t.ok(n >= 1 and n <= cfg.farEvery, "everybody in sight moves")
			full += if n == 1 then 1 else 0
			sum += 1 / n
		end
		t.eq(full, cfg.full, "only the closest move every frame")
		t.ok(sum <= 30, "a crowd of 60 costs at most like 30: " .. sum)
	end)

	t.test("the closest are never slowed while you look at them, and nobody freezes behind you", function()
		t.eq(AnimLod.every(cfg, 2, 2, true, false), 1, "face to face")
		t.eq(AnimLod.every(cfg, 2, cfg.near, false, false), cfg.unseen, "behind you")
		t.eq(AnimLod.every(cfg, 2, cfg.near, false, true), cfg.unseenBoss, "a boss behind you")
		t.eq(AnimLod.every(cfg, cfg.far, cfg.near, true, false), 0, "too far")
		t.ok(cfg.unseen <= 12, "still five times a second at 60 fps")
	end)

	t.test("in the picture: corners, edges, big bodies", function()
		local half = AnimLod.half(70, 16 / 9)
		t.ok(math.deg(half) > 50 and math.deg(half) < 62, "half of the diagonal: " .. math.deg(half))
		local look = Vector3.new(0, 0, -1)
		t.ok(AnimLod.seen(look, Vector3.new(0, 0, -50), half, 5), "ahead")
		t.ok(not AnimLod.seen(look, Vector3.new(0, 0, 50), half, 5), "behind")
		t.ok(AnimLod.seen(look, Vector3.new(0, 0, 3), half, 5), "standing in it")
		t.ok(not AnimLod.seen(look, Vector3.new(50, 0, 10), half, 5), "beside")
		t.ok(AnimLod.seen(look, Vector3.new(20, 0, 2), half, 19), "beside, but huge")
		-- a corner of the picture is always inside
		local tan = math.tan(math.rad(35))
		t.ok(AnimLod.seen(look, Vector3.new(tan * 16 / 9, tan, -1) * 30, half, 0.5), "corner")
	end)
end
