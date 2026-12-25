--!strict
-- H6: graphics presets, the over-the-shoulder camera's numbers and the arms that hold the gun.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Graphics = require(Shared.Logic.Graphics)
local GunHold = require(Shared.Logic.GunHold)

return function(t: any)
	local gfx = Config.get("Graphics")
	t.test("H6: every graphics choice has a preset, and each step up never draws less", function()
		local last: any = nil
		for _, name in gfx.order do
			if name ~= "auto" then
				local p = gfx.presets[name]
				t.ok(p, name)
				if last then
					t.ok(p.shadowLights >= last.shadowLights and p.particles >= last.particles, name)
					t.ok(p.specular >= last.specular and p.bloom >= last.bloom, name)
				end
				last = p
			end
		end
		t.eq(gfx.presets.high.particles, 1, "high is the authored look")
	end)
	t.test("H6: Auto follows the quality slider and the device, and steps down when slow", function()
		local a = gfx.auto
		t.eq(Graphics.pick("ultra", 1, true, 3, a), "ultra", "the player's own choice always wins")
		t.eq(Graphics.pick("auto", 0, false, 0, a), "high")
		t.eq(Graphics.pick("auto", 0, true, 0, a), "medium")
		t.eq(Graphics.pick("auto", 1, false, 0, a), "low")
		t.eq(Graphics.pick("auto", 5, false, 0, a), "medium")
		t.eq(Graphics.pick("auto", 0, false, 1, a), "medium")
		t.eq(Graphics.pick("auto", 0, false, 9, a), "low")
		local held, drop = 0, false
		for _ = 1, 30 do
			held, drop = Graphics.slow(held, 60, 1, a)
			t.ok(not drop, "a fast picture stays")
		end
		local n = 0
		repeat
			held, drop = Graphics.slow(held, 20, 1, a)
			n += 1
		until drop or n > 60
		t.eq(n, a.seconds, "slow for the whole time")
	end)
	t.test("H6: an arm reaches the grip without stretching", function()
		for _, goal in { Vector3.new(0.4, -0.3, -1.2), Vector3.new(0, 0, -9), Vector3.new(0, -0.1, 0) } do
			local elbow, wrist = GunHold.reach(Vector3.zero, goal, 1, 0.9, Vector3.new(0.5, -1, 0), 0.985)
			t.ok(math.abs(elbow.Magnitude - 1) < 1e-3, "upper arm")
			t.ok(math.abs((wrist - elbow).Magnitude - 0.9) < 1e-3, "forearm")
			if goal.Magnitude > 0.2 and goal.Magnitude < 1.8 then
				t.ok((wrist - goal).Magnitude < 1e-3, "the hand is on the grip")
			end
		end
	end)
	t.test("H6: a joint value puts the part where it should be; the barrel follows the arm", function()
		local parent = CFrame.new(3, 4, 5) * CFrame.Angles(0.3, 1, 0.2)
		local a0, a1 = CFrame.new(1, 0.6, 0), CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0.1, 0)
		local want = CFrame.new(5, 5, 4) * CFrame.Angles(1, 0.2, 0.4)
		local got = parent * a0 * GunHold.joint(parent, a0, a1, want) * a1:Inverse()
		t.ok((got.Position - want.Position).Magnitude < 1e-3)
		t.ok(got.LookVector:Dot(want.LookVector) > 0.9999)
		local grip = Vector3.new(0, -0.5, 0.3)
		local gun = GunHold.inHand(grip, 0.3)
		t.ok(gun.LookVector:Dot(-Vector3.yAxis) > 0.9999, "barrel along the arm")
		t.ok((gun * grip - Vector3.new(0, -0.3, 0)).Magnitude < 1e-3, "grip in the palm")
	end)
end
