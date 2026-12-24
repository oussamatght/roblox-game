--!strict
-- Phase E47: double reload, vehicles that moved by themselves, real meshes (vehicles, weapons, props), zombie walk.
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Gate = require(Shared.Logic.ReloadGate)
local Hold = require(Shared.Logic.DriveHold)
local Pose = require(Shared.Logic.CreaturePose)
local AI = require(Shared.Logic.ZombieAI)
local MeshTint = require(Shared.Util.MeshTint)
local MF = ServerStorage:WaitForChild("ModelFactory")
local Vehicles = require(MF.Vehicles) :: any
local Weapons = require(MF.Weapons) :: any
local Kits = require(MF.Kits) :: any
local PropArt = require(MF.PropArt)

return function(t)
	t.test(
		"reload gate: stays shut until the server's ammo arrives, so one reload never becomes two",
		function()
			local g = Gate.start("VG7", 0, 2, 1.5, 100)
			t.ok(Gate.closed(g, 101), "shut while reloading")
			t.ok(Gate.closed(g, 102.2), "still shut in the round trip after the timer")
			t.ok(not Gate.confirms(g, "VG7", 0), "an empty magazine is not a finished reload")
			t.ok(not Gate.confirms(g, "P9", 12), "another gun's ammo does not count")
			t.ok(Gate.confirms(g, "VG7", 30), "a fuller magazine finishes it")
			t.ok(not Gate.closed(g, 104), "opens by itself if the server never answers")
			t.ok(not Gate.closed(nil, 0), "no reload = open")
		end
	)

	t.test(
		"no throttle: the drive force cancels the push of a tilted suspension and the car stays put",
		function()
			local tune = Config.get("Vehicles").drive
			t.eq(Hold.input(tune.inputDead * 0.5, tune.inputDead), 0, "stick drift is not throttle")
			t.eq(Hold.input(1, tune.inputDead), 1, "full throttle is full")
			local mass, g = 100, 196.2
			local tilt = CFrame.Angles(math.rad(5), 0, 0)
			local up = tilt.UpVector * mass * g -- suspension pushes along the tilted hull
			local vel = Vector3.zero
			local moved = 0
			for _ = 1, 240 do
				local push = up + Vector3.new(0, -mass * g, 0)
				local f = Hold.force(
					tune,
					mass,
					g,
					push,
					tilt.LookVector,
					tilt.RightVector,
					vel,
					nil,
					34,
					false,
					1 / 60
				)
				local a = (f + push) / mass
				vel += Vector3.new(a.X, 0, a.Z) / 60
				moved += vel.Magnitude / 60
			end
			t.ok(moved < 0.5, string.format("crept %.2f studs in 4 s", moved))
		end
	)

	t.test(
		"suspension and brakes stay calm on slow frames (the car bounced and slid off by itself)",
		function()
			local tune = Config.get("Vehicles").drive
			-- a car dropped 1 stud off its rest height; forces set once per frame, physics at 240 Hz in between
			for _, share in { 1, 2 } do -- bouncing, and tipping (half the mass per corner)
				for _, dt in { 1 / 60, 1 / 20, 0.12, 0.2 } do
					local corner = 50 / share
					local g, rest = 196.2, 1.2
					local k = 50 * g / rest
					local damp = 2 * math.sqrt(k * 50) * 0.5
					local off, v, slide = -1, 0, 8
					for _ = 1, math.ceil(6 / dt) do
						local f = Hold.spring(k, damp, 50 * g, off, v, 50 / 2, dt)
						local brake = Hold.force(
							tune,
							200,
							g,
							Vector3.zero,
							-Vector3.zAxis,
							Vector3.xAxis,
							Vector3.new(slide, 0, 0),
							nil,
							34,
							false,
							dt
						).X / 200
						for _ = 1, math.round(dt * 240) do
							v += (f - 50 * g) / corner / 240
							off -= v / 240
							slide += brake / 240
						end
						t.ok(math.abs(off) < 2.5, "never thrown about")
					end
					local name = string.format("share %d, %.3f s frames", share, dt)
					t.ok(math.abs(off) < 0.1 and math.abs(v) < 0.3, name .. ": settles")
					t.ok(math.abs(slide) < 0.05, name .. ": stops sliding")
				end
			end
		end
	)

	t.test(
		"every vehicle wears its 3D body: wheels on joints, turrets on the aim joints, small part count",
		function()
			for id, cfg in Config.get("Vehicles").vehicles do
				local m = Vehicles.build(nil, id, cfg, CFrame.new(0, 500, 0))
				t.eq(m:GetAttribute("ArtSource"), id, id .. " uses its mesh")
				local chassis = m.PrimaryPart :: BasePart
				local parts, heavy, broken = 0, 0, 0
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						parts += 1
						if d:GetAttribute("Art") and (not d.Massless or d.CanCollide or d.Anchored) then
							heavy += 1
						end
					elseif d:IsA("Motor6D") and (not d.Part0 or not d.Part1) then
						broken += 1
					end
				end
				t.eq(heavy, 0, id .. " meshes add no mass or collision")
				t.eq(broken, 0, id .. " has no empty joints")
				t.ok(parts < 60, id .. " parts " .. parts)
				if cfg.class == "wheeled" or cfg.class == "bike" then
					t.ok(m:FindFirstChild("RestSkid") ~= nil, id .. " rests on its wheels when parked")
				end
				if cfg.turret and cfg.class == "tracked" then
					local mantlet = m:FindFirstChild("Mantlet") :: BasePart
					local muzzle = mantlet:FindFirstChild("Muzzle") :: Attachment
					local at = chassis.CFrame:PointToObjectSpace(muzzle.WorldPosition)
					t.ok(at.Z < -cfg.size[3] / 2, id .. " muzzle is at the barrel tip")
				end
				for i in cfg.openSeats or {} do
					t.ok(cfg.seats[cfg.openSeats[i]] ~= nil, id .. " open seat exists")
				end
				-- paint: the texture is tinted, and factory paint brings the plain mesh back
				local body = m:FindFirstChild("Body") :: MeshPart
				local factory = body:GetAttribute("Tint") :: Vector3
				Vehicles.paint(m, cfg, Color3.fromRGB(200, 40, 40))
				local red = body:GetAttribute("Tint") :: Vector3
				t.ok(
					red.X > factory.X and red.Z < red.X and body:FindFirstChild("PaintSkin") ~= nil,
					id .. " painted"
				)
				Vehicles.paint(m, cfg, nil)
				t.eq(body:GetAttribute("Tint"), factory, id .. " factory paint")
				m:Destroy()
			end
		end
	)

	t.test("melee and special weapons have meshes laid along the hand (tip forward)", function()
		local n = 0
		for id, w in Config.get("Weapons") do
			if type(w) == "table" and (w.kind == "melee" or w.category == "special") then
				n += 1
				local m = Weapons.build(id, w)
				local art = m:FindFirstChild("ArtMesh") :: BasePart?
				t.ok(art ~= nil, id .. " has a mesh")
				if art and m.PrimaryPart then
					local at = m.PrimaryPart.CFrame:PointToObjectSpace(art.Position)
					t.ok(at.Z < 0.2, id .. " reaches forward of the grip")
				end
				m:Destroy()
			end
		end
		t.ok(n >= 8, "checked " .. n)
	end)

	t.test("a tinted mesh keeps its fit after the model is scaled", function()
		local m = Weapons.build("VG7", Config.get("Weapons").VG7)
		m:ScaleTo(0.5)
		MeshTint.refit(m)
		local art = m:FindFirstChild("ArtMesh") :: MeshPart
		local skin = art:FindFirstChild("PaintSkin") :: BasePart
		local sm = skin:FindFirstChildWhichIsA("SpecialMesh") :: SpecialMesh
		t.ok((sm.Scale * art.MeshSize - art.Size).Magnitude < 0.01, "drawn at the part's size")
		m:Destroy()
	end)

	t.test("world props: every set piece has a mesh and stays within the prop budget", function()
		local d = Config.get("Environment").dressing
		for _, s in d.scenes do
			t.ok(PropArt.size(s.art, s.length) ~= nil, s.art .. " mesh")
			t.ok(#s.colliders > 0, s.art .. " can be walked around, not through")
		end
		for _, kind in { "scene", "tree" } do
			t.ok(
				d.counts[kind] > 0 and d.clearance[kind] ~= nil and d.surfaces[kind] ~= nil,
				kind .. " configured"
			)
		end
		local folder = Instance.new("Folder")
		for _, name in { "vehicleWreck", "dumpster", "tree" } do
			local m = Kits[name](folder, CFrame.new(0, 500, 0))
			t.ok(m:FindFirstChild("ArtMesh") ~= nil, name .. " mesh")
			local solid = 0
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") and p.CanCollide then
					solid += 1
				end
			end
			t.ok(solid > 0, name .. " still blocks")
		end
		folder:Destroy()
	end)

	t.test("infected walk: feet cover the ground they move over, own pace, speed builds up", function()
		local cfg = Config.get("Balance").zombieMotion
		t.eq(Pose.swing(0, 1), 0, "standing still")
		t.ok(Pose.cadence("shamble", 12, 1) > Pose.cadence("shamble", 6, 1), "faster body, faster steps")
		t.ok(Pose.cadence("hulk", 8, 2.5) < Pose.cadence("hulk", 8, 1), "giants take fewer, longer steps")
		for i = 0, 20 do
			for _, gait in { "shamble", "sprint", "hulk", "crawl", "beast", "drift", "flyer" } do
				for _, state in { "Idle", "Chase", "Dead" } do
					local p = Pose.sample({
						gait = gait,
						state = state,
						t = i * 0.37,
						phase = i * 0.7,
						swing = 0.8,
						armRaise = 1.5,
						lunge = 0.5,
						dead = i * 0.1,
						enraged = false,
						seed = i / 20,
						lookYaw = 1,
						lookPitch = -0.3,
						turn = -1,
						hit = i / 20,
						hitSide = 1,
					})
					t.ok(
						p.lift == p.lift and p.body == p.body and math.abs(p.lift) < 9,
						gait .. " pose is finite"
					)
				end
			end
		end
		local sum = 0
		for id = 1, 500 do
			local pace = AI.pace(id, cfg.paceSpread)
			t.ok(math.abs(pace - 1) <= cfg.paceSpread + 1e-6, "pace in range")
			sum += pace
		end
		t.ok(math.abs(sum / 500 - 1) < 0.01, "average pace unchanged")
		t.eq(AI.weave(3, Vector3.new(0, 0, 5), 5, 1, cfg), Vector3.zero, "straight at you up close")
		t.ok(AI.weave(3, Vector3.new(0, 0, 60), 60, 1, cfg).Magnitude <= cfg.weave, "weave is small")
		t.ok(AI.buildUp(0, 10, 0, cfg) < 10, "starts slower")
		t.eq(AI.buildUp(6, 10, 5, cfg), 10, "reaches full speed")
		t.eq(AI.buildUp(10, 4, 0.1, cfg), 4, "slows at once")
	end)
end
