--!strict
-- Phase E19: first-person animation clips (Config/ViewmodelAnim, Logic/VMAnim) and vehicle seat poses
-- (Config/SeatPoses, Logic/SeatPose). The viewmodel and seated characters themselves are checked in Studio.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local VMAnim = require(Shared.Logic.VMAnim)
local SeatPose = require(Shared.Logic.SeatPose)

local function checkKeys(t: any, keys: { any }, label: string)
	t.ok(#keys >= 2, label .. " has keys")
	t.eq(keys[1].t, 0, label .. " starts at 0")
	t.eq(keys[#keys].t, 1, label .. " ends at 1")
	for i = 2, #keys do
		t.ok(keys[i].t > keys[i - 1].t, label .. " keys in order at " .. i)
	end
end

return function(t)
	t.test("E19 clips: sampling eases between keys, holds the ends and layers", function()
		local keys = { { t = 0 }, { t = 0.5, pos = { 0, -1, 0 }, rot = { 30, 0, 0 }, mag = 1 }, { t = 1 } }
		local a = VMAnim.sample(keys, 0)
		t.ok(a.pos.Magnitude < 1e-6 and a.mag == 0, "rest at 0")
		local m = VMAnim.sample(keys, 0.5)
		t.near(m.pos.Y, -1, 1e-6, "full at the middle key")
		t.eq(m.mag, 1, "magazine shown at its key")
		local q = VMAnim.sample(keys, 0.25)
		t.near(q.pos.Y, -0.5, 1e-6, "half way (smoothstep is symmetric)")
		t.ok(VMAnim.sample(keys, 0.1).pos.Y > -0.2 + 1e-3, "eases in (less than linear)")
		t.ok(VMAnim.sample(keys, 2).pos.Magnitude < 1e-6, "clamped past the end")
		local sum = VMAnim.add(m, m, 0.5)
		t.near(sum.pos.Y, -1.5, 1e-6, "layers add with weight")
		local cf = VMAnim.gunCFrame(m)
		t.ok(cf.LookVector.Y > 0.4, "positive pitch lifts the muzzle")
		local arm = VMAnim.armCFrame(
			{
				pos = Vector3.zero,
				rot = Vector3.zero,
				arm = Vector3.new(60, 0, 0),
				apos = Vector3.zero,
				mag = 0,
			},
			Vector3.new(0, 0, 1)
		)
		local hand = arm * Vector3.new(0, 0, -1) -- a hand in front of the shoulder
		t.ok(hand.Y < -0.5, "arm swing drops the hand")
	end)

	t.test("E19 clips: every class has complete clips that return to rest", function()
		local va = Config.get("ViewmodelAnim")
		for set, c in va.clips do
			for name, clip in c do
				if name == "attacks" then
					t.ok(#clip >= 2, set .. " has several attacks")
					for i, a in clip do
						checkKeys(t, a.keys, set .. ".attack" .. i)
					end
				else
					checkKeys(t, clip.keys, set .. "." .. name)
					if name ~= "reload" and name ~= "reloadEmpty" then
						t.ok(
							type(clip.seconds) == "number" and clip.seconds > 0,
							set .. "." .. name .. " length"
						)
					end
					local last = VMAnim.sample(clip.keys, 1)
					-- the melee equip / inspect spin a full turn: -360 degrees is the same pose as 0
					local rz = last.rot.Z % 360
					t.ok(
						last.pos.Magnitude < 1e-6 and last.rot.X == 0 and last.rot.Y == 0 and rz < 1e-6,
						set .. "." .. name .. " ends at rest"
					)
					t.eq(last.mag, 0, set .. "." .. name .. " ends without a magazine in hand")
				end
			end
			t.ok(c.equip ~= nil and c.inspect ~= nil, set .. " equip + inspect")
			t.ok(va.sprint[set] ~= nil, set .. " sprint carry")
		end
		for _, set in { "rifle", "pistol", "shotgun", "sniper" } do
			local c = va.clips[set]
			t.ok(c.reload ~= nil and c.reloadEmpty ~= nil, set .. " reloads")
			local shown = false
			for k = 0, 1, 0.01 do
				shown = shown or VMAnim.sample(c.reload.keys, k).mag > 0.5
			end
			t.ok(shown, set .. " reload shows a fresh magazine / shell")
		end
		t.ok(va.clips.melee.attacks ~= nil, "knife attacks")
	end)

	t.test("E19 actions: pump shotguns and bolt rifles by fire rate; every category has a set", function()
		local va = Config.get("ViewmodelAnim")
		t.ok(VMAnim.action(va.actions, "shotgun", 70), "70 rpm shotgun pumps")
		t.ok(not VMAnim.action(va.actions, "shotgun", 300), "300 rpm shotgun is semi-auto")
		t.ok(VMAnim.action(va.actions, "sniper", 45), "45 rpm sniper is bolt-action")
		t.ok(not VMAnim.action(va.actions, "sniper", 240), "240 rpm sniper is semi-auto")
		t.ok(not VMAnim.action(va.actions, "rifle", 30), "rifles have no action")
		local pumps, bolts = 0, 0
		for id, w in Config.get("Weapons") do
			local set = VMAnim.set(va.sets, w.category)
			t.ok(va.clips[set] ~= nil, id .. " clip set " .. set)
			if VMAnim.action(va.actions, set, w.rpm) then
				t.ok(va.clips[set].fire ~= nil, id .. " has its fire action")
				if set == "shotgun" then
					pumps += 1
				else
					bolts += 1
				end
			end
		end
		t.ok(pumps >= 3 and bolts >= 3, "pump and bolt guns exist (" .. pumps .. ", " .. bolts .. ")")
		t.eq(VMAnim.meleeLength(va.melee, 10), va.melee.max, "slow swings capped")
		t.eq(VMAnim.meleeLength(va.melee, 0.1), va.melee.min, "fast swings floored")
	end)

	t.test("E19 seat poses: every seat role has a pose; pilots in aircraft", function()
		local cfg = Config.get("SeatPoses")
		t.eq(SeatPose.pick(cfg, "Driver", "wheeled"), "drive", "car driver")
		t.eq(SeatPose.pick(cfg, "Driver", "heli"), "pilot", "helicopter pilot")
		t.eq(SeatPose.pick(cfg, "Driver", "plane"), "pilot", "plane pilot")
		t.eq(SeatPose.pick(cfg, "Gunner", "tracked"), "gunner", "tank gunner")
		t.eq(SeatPose.pick(cfg, nil, "wheeled"), nil, "not seated")
		for id, v in Config.get("Vehicles") do
			if type(v) == "table" and v.seats then
				for _, s in v.seats do
					local pose = SeatPose.pick(cfg, s.role, v.class)
					t.ok(pose ~= nil and cfg.poses[pose] ~= nil, id .. " seat " .. s.role)
				end
			end
		end
		local known = {
			RightShoulder = true,
			LeftShoulder = true,
			RightElbow = true,
			LeftElbow = true,
			Neck = true,
			Waist = true,
			RightWrist = true,
			LeftWrist = true,
		}
		for name, pose in cfg.poses do
			for joint, a in pose do
				t.ok(known[joint] == true, name .. " joint " .. joint)
				t.eq(#a, 3, name .. "." .. joint .. " angles")
			end
		end
		local half = SeatPose.offset({ 60, 0, 0 }, 0.5)
		local x = half:ToEulerAnglesXYZ()
		t.near(math.deg(x), 30, 1e-4, "weight scales the pose")
	end)
end
