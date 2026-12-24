--!strict
-- Phase E52: how vehicles answer the driver, and the camera behind them (Logic/Handling, Config/Vehicles.handling).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Handling = require(Shared.Logic.Handling)
local DriveHold = require(Shared.Logic.DriveHold)

return function(t)
	local cfg = Config.get("Vehicles")
	local h, cam = cfg.handling, cfg.chaseCam
	local DT = 1 / 60

	t.test("handling: inputs ease in, let go faster, and end exactly on the wanted value", function()
		local v = 0
		for _ = 1, 3 do
			v = Handling.ease(v, 1, h.steer.wheeled[1], h.steer.wheeled[2], DT)
		end
		t.ok(v > 0.1 and v < 0.4, "not a switch: " .. v)
		for _ = 1, 60 do
			v = Handling.ease(v, 1, h.steer.wheeled[1], h.steer.wheeled[2], DT)
		end
		t.eq(v, 1, "full lock")
		local n = 0
		while v > 0 and n < 60 do
			v = Handling.ease(v, 0, h.steer.wheeled[1], h.steer.wheeled[2], DT)
			n += 1
		end
		t.eq(v, 0, "straight again")
		t.ok(n * DT < 0.3, "wheel comes back quickly")
	end)

	t.test("handling: strong start, weaker near top speed, brakes beat the engine", function()
		local low, high = Handling.accel(h, 30, 80, 1, 0), Handling.accel(h, 30, 80, 1, 78)
		t.ok(low > high, "pull fades")
		t.ok(Handling.accel(h, 30, 80, -1, 60) > low, "braking")
		t.ok(Handling.accel(h, 30, 80, 1, -20) > low, "braking out of reverse")
	end)

	t.test("handling: every ground vehicle turns wide at speed and tight when slow; tracks pivot", function()
		for id, v in cfg.vehicles do
			if v.class == "wheeled" or v.class == "bike" or v.class == "tracked" then
				local fast = math.abs(Handling.yawRate(h, v.class, v.turn, 1, v.maxSpeed, false))
				local slow = math.abs(Handling.yawRate(h, v.class, v.turn, 1, 20, false))
				t.ok(fast <= slow + 1e-6, id .. " calmer at speed")
				t.ok(fast * v.maxSpeed <= h.sideGrip[v.class] + 0.01, id .. " stays within its grip")
				t.ok(20 / math.max(slow, 0.01) < 45, id .. " can turn round in a street")
				local still = Handling.yawRate(h, v.class, v.turn, 1, 0, false)
				if v.class == "tracked" then
					t.ok(math.abs(still) > 0.2, id .. " pivots")
				else
					t.eq(math.abs(still), 0, id .. " needs to roll")
				end
			end
		end
		t.ok(Handling.yawRate(h, "wheeled", 2, 1, 20, false) < 0, "right key turns right")
		t.ok(Handling.yawRate(h, "wheeled", 2, 1, -15, false) > 0, "reversed when backing up")
	end)

	t.test("handling: the nose lifts under power and the body leans out of a bend", function()
		t.ok(Handling.lean(h, "wheeled", 1, 1, 1, 0) > 0, "rear sits down")
		t.ok(Handling.lean(h, "wheeled", 1, -1, 1, 0) < 0, "nose comes up")
		t.ok(Handling.lean(h, "wheeled", -1, 0, 0, 1) > 0, "pulled right: left side dips")
		-- the four corners together carry the same weight as before
		local sum = 0
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				sum += Handling.lean(h, "wheeled", x, z, 0.7, -0.4)
			end
		end
		t.near(sum, 0, 1e-6, "balanced")
	end)

	t.test("handling: a bike leans into the bend, never flat on the road", function()
		t.ok(Handling.bikeLean(h, -1, 40) > 0, "right bend, right side down")
		t.ok(Handling.bikeLean(h, 1, 40) < 0, "left bend")
		t.eq(Handling.bikeLean(h, 0, 90), 0, "upright on a straight")
		t.ok(math.deg(Handling.bikeLean(h, -9, 90)) <= 35, "limit")
	end)

	t.test("handling: the hills of E50 do not stop a car: throttle makes up for the slope", function()
		local g, mass, slope = 196.2, 10, math.rad(11)
		local look = Vector3.new(0, math.sin(slope), -math.cos(slope))
		local push = Vector3.new(0, -mass * g, 0)
			+ Vector3.new(0, math.cos(slope), math.sin(slope)) * mass * g * math.cos(slope)
		for id, v in cfg.vehicles do
			if v.class == "wheeled" or v.class == "bike" or v.class == "tracked" then
				local pull = Handling.accel(h, v.accel, v.maxSpeed, 1, 5)
				local f = DriveHold.force(
					cfg.drive,
					mass,
					g,
					push,
					look,
					Vector3.xAxis,
					look * 5,
					v.maxSpeed,
					pull,
					false,
					DT
				)
				t.ok((f + push):Dot(look) / mass > 2, id .. " climbs")
			end
		end
	end)

	t.test("camera: comes back behind a moving car, leaves a looking player alone", function()
		t.eq(Handling.follow(cam, 1, 0, 0.2, 60, DT), 0, "just looked round")
		t.eq(Handling.follow(cam, 1, 0, 5, 0, DT), 0, "standing")
		t.eq(Handling.follow(cam, 1, 0, 5, -20, DT), 0, "backing up")
		local yaw = 3
		for _ = 1, 240 do
			yaw += Handling.follow(cam, yaw, -3, 5, 60, DT)
		end
		t.near(Handling.wrap(yaw + 3), 0, 0.02, "behind the car, the short way round")
		t.ok(math.abs(yaw) >= 3, "crossed the seam instead of spinning back")
	end)

	t.test("camera: a wall pulls it in at once, open space lets it out slowly", function()
		t.eq(Handling.boom(20, 20, 6, DT), 6, "wall")
		local out = Handling.boom(6, 20, nil, DT)
		t.ok(out > 6 and out < 8, "eases out")
		t.ok(Handling.boom(6, 20, 9, 10) <= 9, "never through the wall")
	end)

	t.test("helicopter: sinks fast up high, sets down softly", function()
		t.eq(Handling.sink(h, -28, 100), -28, "high up")
		t.ok(Handling.sink(h, -28, 0) >= -5, "touch down")
		t.eq(Handling.sink(h, 10, 0), 10, "climbing is free")
	end)
end
