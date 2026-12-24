--!strict
-- Phase E57: knees, ankles, elbows and wrists (Config/Limbs, Logic/Limbs)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Limbs = require(Shared.Logic.Limbs)
local Pose = require(Shared.Logic.CreaturePose)
local Motion = require(Shared.Logic.BossMotion)

local RIGHT = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
local LEFT = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
local TWO_PI = 2 * math.pi

local function leg(side: number): any
	return {
		hip = Vector3.new(0.45 * side, -0.35, 0),
		upper = 1.2,
		lower = 1.15,
		thigh = 0.05,
		shin = -0.03,
		ankle = 0.28,
	}
end
local R, LL = leg(1), leg(-1)

local function input(over: { [string]: any }): any
	local i: { [string]: any } = {
		gait = "shamble",
		state = "Chase",
		phase = 0,
		swing = 1,
		run = 0,
		seed = 0.3,
		hunt = 1,
		lunge = 0,
		dead = 0,
	}
	for k, v in over do
		i[k] = v
	end
	return i
end

local function plain(over: { [string]: any }): any
	local i: { [string]: any } = {
		gait = "shamble",
		state = "Chase",
		t = 3,
		phase = 0,
		swing = 1,
		armRaise = 1.5,
		lunge = 0,
		dead = 0,
		seed = 0.3,
	}
	for k, v in over do
		i[k] = v
	end
	return Pose.sample(i :: any)
end

-- height of both soles above the floor
local function soles(b: any, gr: number?, gl: number?): (number, number, Vector3, Vector3)
	local torso = Limbs.torso(b.pose.body, b.pose.lift)
	local ar = Limbs.ankle(R, torso, RIGHT * b.pose.rh * RIGHT:Inverse(), b.rk)
	local al = Limbs.ankle(LL, torso, LEFT * b.pose.lh * LEFT:Inverse(), b.lk)
	return ar.Y - R.ankle + 3 - (gr or 0), al.Y - LL.ankle + 3 - (gl or 0), ar, al
end

return function(t: any)
	local cfg = Config.get("Limbs")

	t.test("the joints of a limb are found from its mesh, also for a crooked one", function()
		local points = {}
		for i = 0, 40 do
			local y = 1 - i / 20
			local bow = 0.2 * (1 - y * y) -- the middle of the limb is bowed to +Z
			for a = 0, 7 do
				table.insert(
					points,
					Vector3.new(math.cos(a * 0.785) * 0.2, y, bow + math.sin(a * 0.785) * 0.2)
				)
			end
		end
		local f = Limbs.fit(points, Vector3.new(0, 0.9, 0.04), cfg.fit.leg, cfg.fit) :: any
		t.ok(f ~= nil, "found")
		t.ok(math.abs(f.mid.Y) < 0.15, "the knee is half way down")
		t.ok(math.abs(f.mid.Z - 0.2) < 0.06, "and in the middle of the leg, not on the straight line")
		t.ok(f.tip.Y < -0.65, "the ankle is near the end")
		for _, p in points do
			local a, b, c = Limbs.weights(p, f, cfg.fit)
			t.ok(math.abs(a + b + c - 1) < 1e-4 and a >= 0 and b >= 0 and c >= 0, "weights add up")
		end
		t.eq(select(1, Limbs.weights(f.pivot, f, cfg.fit)), 1, "the hip belongs to the thigh")
		t.ok(select(3, Limbs.weights(f.far, f, cfg.fit)) > 0.95, "the sole belongs to the foot")
		-- a ball around its own joint has no knee
		local ball = {}
		for i = 0, 63 do
			local a = i * 0.7
			table.insert(ball, Vector3.new(math.cos(a), math.sin(i), math.sin(a)).Unit)
		end
		t.ok(Limbs.fit(ball, Vector3.zero, cfg.fit.leg, cfg.fit) == nil, "a ball does not bend")
	end)

	t.test("a leg reaches the point it is told to, whatever the body does", function()
		for _, body in { CFrame.identity, CFrame.Angles(0.35, 0, 0), CFrame.Angles(0.2, 0.15, -0.2) } do
			for x = -0.6, 0.9, 0.3 do
				for z = -0.9, 0.9, 0.3 do
					local torso = Limbs.torso(body, -0.15)
					local at = Vector3.new(x, -2.45, z)
					local turn, bend = Limbs.reach(R, torso, at)
					local got = Limbs.ankle(R, torso, turn, bend)
					if (at - torso * R.hip).Magnitude < (R.upper + R.lower) * 0.99 then
						t.ok((got - at).Magnitude < 0.02, "on the spot")
					end
					t.ok(bend > -0.2, "a knee never bends the wrong way")
				end
			end
		end
	end)

	t.test("every walk: standing feet do not slide, no foot sinks, hips do not jump", function()
		for name, style in cfg.styles do
			for _, run in { 0, 0.5, 1 } do
				local s = Limbs.stride(style, run, R.upper + R.lower)
				t.ok(s.half > 0.2 and s.half < s.len, name .. " takes a real step")
				local speed = 6 + 10 * run
				local rate = Limbs.cadence(cfg, s, speed, 1)
				local before, beforeUp = nil :: number?, 0
				for k = 0, 400 do
					local u = k / 400
					local along, up = Limbs.foot(s, u % 1, 1)
					t.ok(up >= -1e-4, name .. " foot above the ground")
					if before then
						t.ok(math.abs(along - before) < s.len * 0.03, name .. " foot moves without a jump")
						t.ok(math.abs(up - beforeUp) < s.len * 0.03, name .. " foot lifts without a jump")
						if u > 0.01 and u < s.duty - 0.01 and rate < cfg.maxRate then
							-- studs per second backwards under the body = the speed of the body
							local v = (before - along) * 400 * rate / TWO_PI
							t.ok(math.abs(v - speed) < speed * 0.02, name .. " standing foot keeps still")
						end
					end
					before, beforeUp = along, up
				end
			end
		end
	end)

	t.test("whole bodies: one foot is on the ground, knees fold, side steps go sideways", function()
		for gait in cfg.styles do
			local high, lastLift = 0, nil :: number?
			for k = 0, 80 do
				local phase = k / 80 * TWO_PI
				local p = plain({ gait = gait, phase = phase })
				local b = Limbs.bend(cfg, p, input({ gait = gait, phase = phase }), R, LL)
				local sr, sl = soles(b)
				t.ok(math.min(sr, sl) > -0.06, gait .. " no foot in the ground")
				t.ok(math.min(sr, sl) < 0.4, gait .. " walks on the ground")
				high = math.max(high, b.rk)
				if lastLift then
					t.ok(math.abs(b.pose.lift - lastLift) < 0.15, gait .. " hips glide")
				end
				lastLift = b.pose.lift
			end
			t.ok(high > 0.35, gait .. " bends its knees")
		end
		local p = plain({ gait = "soldier", phase = 4.7 })
		local b = Limbs.bend(cfg, p, input({ gait = "soldier", phase = 4.7, move = Vector3.xAxis }), R, LL)
		local _, _, ar = soles(b)
		t.ok(ar.X > 0.8, "side step to the right")
	end)

	t.test("standing still both feet are down; on a slope each finds its own ground", function()
		for _, gait in { "shamble", "civil", "soldier", "hulk" } do
			local p = plain({ gait = gait, swing = 0, state = "Idle" })
			local b = Limbs.bend(cfg, p, input({ gait = gait, swing = 0, state = "Idle" }), R, LL)
			local sr, sl = soles(b)
			t.ok(math.abs(sr) < 0.06 and math.abs(sl) < 0.06, gait .. " stands")
			local c =
				Limbs.bend(cfg, p, input({ gait = gait, swing = 0, state = "Idle", groundR = 0.5 }), R, LL)
			local hr, hl = soles(c, 0.5, 0)
			t.ok(math.abs(hr) < 0.06 and math.abs(hl) < 0.06, gait .. " stands on a step")
			t.ok(c.rk > c.lk + 0.3, "the higher leg folds")
		end
	end)

	t.test("crouching folds the legs instead of pushing them through the floor", function()
		local p = plain({ gait = "soldier", telegraph = "crouch", swing = 0 })
		local b = Limbs.bend(cfg, p, input({ gait = "soldier", telegraph = "crouch", swing = 0 }), R, LL)
		local sr, sl = soles(b)
		t.ok(b.rk > 1 and b.lk > 1, "both knees")
		t.ok(math.abs(sr) < 0.08 and math.abs(sl) < 0.08, "feet down")
	end)

	t.test("bosses stand on their feet in every style and still jump", function()
		local zombies, bm = Config.get("Zombies"), Config.get("BossMotion")
		for id in bm.bosses do
			local kit = Motion.kit(bm, id, zombies[id])
			if not kit then
				continue
			end
			for k = 0, 24 do
				local phase = k / 24 * TWO_PI
				local p = Motion.sample(
					kit,
					{
						t = 3,
						phase = phase,
						swing = 1,
						seed = 0.3,
						state = "Chase",
						teleT = 100,
						strikeT = 100,
						attackT = 100,
						attacks = 0,
						bornT = 100,
						phaseT = 100,
						exposed = false,
						exposedT = 0,
						dead = 0,
						enraged = false,
						lookYaw = 0,
						lookPitch = 0,
						turn = 0,
						hit = 0,
						hitSide = 0,
					} :: any
				)
				local b = Limbs.bend(cfg, p, input({ boss = true, gait = "hulk", phase = phase }), R, LL)
				local sr, sl = soles(b)
				t.ok(math.min(sr, sl) > -0.08, id .. " foot not in the ground")
				if not kit.style.hover then
					t.ok(math.min(sr, sl) < 0.5, id .. " stands")
				end
			end
		end
		local up = table.clone(plain({ gait = "hulk", swing = 0 }))
		local low = Limbs.bend(cfg, up, input({ boss = true, swing = 0 }), R, LL).pose.lift
		up.lift += 4
		local jump = Limbs.bend(cfg, up, input({ boss = true, swing = 0 }), R, LL).pose.lift
		t.ok(jump - low > 3.5, "a leap keeps its height")
	end)

	t.test("arms: a soldier's gun keeps its aim, a blow opens the elbow, the dead go limp", function()
		local p = plain({ gait = "soldier" })
		local b = Limbs.bend(cfg, p, input({ gait = "soldier", swing = 0 }), R, LL)
		-- forearm = upper arm + elbow: the same direction as the stiff arm had
		local forearm = b.pose.rs * CFrame.Angles(0, 0, b.re)
		t.ok((forearm.Position - p.rs.Position).Magnitude < 1e-3, "same place")
		t.ok(forearm.RightVector:Dot(p.rs.RightVector) > 0.999, "the barrel points where it did")
		local calm = Limbs.bend(cfg, plain({}), input({}), R, LL)
		local blow = Limbs.bend(cfg, plain({ lunge = 1 }), input({ lunge = 1 }), R, LL)
		t.ok(blow.re < calm.re * 0.5, "the arm shoots out")
		local d = cfg.dead
		for k = 0, 9 do
			local dead = Limbs.bend(
				cfg,
				plain({ state = "Dead", dead = 2, seed = k / 10 }),
				input({ state = "Dead", dead = 2, seed = k / 10 }),
				R,
				LL
			)
			local face = k / 10 > 0.45 -- CreaturePose lets these fall forward
			local least, most = d.knee[1] * d.flat, if face then d.knee[2] * d.flat else d.knee[2]
			t.ok(dead.rk >= least - 1e-3 and dead.rk <= most + 1e-3, "knee of the dead, no shin in the air")
			t.ok(dead.le >= d.elbow[1] - 1e-3 and dead.le <= d.elbow[2] + 1e-3, "elbow of the dead")
		end
		local tool = Limbs.bend(cfg, plain({}), input({ stiffArms = true }), R, LL)
		t.ok(tool.re == 0 and tool.le == 0 and tool.rk ~= 0, "an arm that is a scythe stays straight")
		local lib = game:GetService("ServerStorage"):FindFirstChild("ArtLibrary") :: any
		for body, how in cfg.stiff do
			t.ok(
				lib.Creatures:FindFirstChild(body) ~= nil and (how == "all" or how == "arms"),
				body .. " exists"
			)
		end
		for _, gait in { "crawl", "drift", "flyer" } do
			local c = Limbs.bend(cfg, plain({ gait = gait }), input({ gait = gait }), R, LL)
			t.ok(c.rk > 0.1 and c.lk > 0.1 and c.re > 0, gait .. " bends too")
		end
	end)
end
