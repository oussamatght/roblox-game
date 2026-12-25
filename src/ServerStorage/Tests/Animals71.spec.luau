--!strict
-- Phase E71: a rideable animal in every world (Config/Animals).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local L = require(Shared.Logic.Animals)
local Schema = require(Shared.Logic.ProfileSchema)
local Factory = require(ServerStorage.ModelFactory.Animals)

return function(t)
	local cfg = Config.get("Animals")

	t.test("animals: one of its own for every world, with a mesh, a name and fair numbers", function()
		local kinds = 0
		for _ in cfg.kinds do
			kinds += 1
		end
		t.eq(#cfg.order, Config.get("Campaign").finalWorld, "one per world")
		t.eq(kinds, #cfg.order, "listed")
		local lib = ServerStorage:FindFirstChild("ArtLibrary")
		for w = 1, #cfg.order do
			local id = L.ofWorld(cfg, w)
			t.ok(id ~= nil, "world " .. w)
			local k = cfg.kinds[id :: string]
			t.ok(Loc.has("animal." .. id :: string), id :: string)
			t.ok(lib ~= nil and lib.Animals:FindFirstChild(id :: string) ~= nil, "mesh of " .. id :: string)
			t.ok(k.speed > 20 and k.speed * cfg.ride.gallop <= 66, id .. " speed")
			t.ok(k.jump >= 5 and k.jump <= 20, id .. " jump")
		end
	end)

	t.test("animals: seven pieces on one root, light enough, the seat on its back", function()
		for _, id in cfg.order do
			local m = Factory.build(id, true)
			local parts, joints = 0, 0
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
					t.ok(not d.CanCollide and d.Massless, id .. " never blocks its rider")
				elseif d.Name == "Joint" then
					joints += 1
				end
			end
			t.eq(joints, #Factory.PARTS, id .. " joints")
			t.eq(parts, joints + 1, id .. " parts")
			local seat = m:GetAttribute("Saddle") :: number
			t.ok(seat > 3 and seat < 12, id .. " seat " .. seat)
			for _, leg in { "FL", "FR", "BL", "BR" } do
				local p = m:FindFirstChild(leg) :: BasePart
				t.ok(p.Position.Y < seat, id .. " " .. leg .. " under the seat")
			end
			t.ok((m:FindFirstChild("Head") :: BasePart).Position.Z < 0, id .. " looks forward")
			m:Destroy()
		end
	end)

	t.test("animals: calm players may come near, runners scare it", function()
		t.ok(not L.scares(cfg, 10, 14), "walking")
		t.ok(L.scares(cfg, 10, 21), "running")
		t.ok(not L.scares(cfg, cfg.tame.scare + 1, 60), "far away")
		t.ok(cfg.tame.range + cfg.tame.back < cfg.tame.scare, "a feeding does not lose it")
	end)

	t.test("animals: only real, known ones count as yours; old saves load", function()
		local story = Schema.default().story
		t.eq(L.count(cfg, story), 0, "new player")
		story.animals = { Horse = true, Unicorn = true, Lion = "yes" }
		t.eq(L.count(cfg, story), 1, "one")
		t.ok(not L.owns(cfg, story, "Unicorn") and not L.owns(cfg, story, "Lion"), "junk")
		local old = Schema.default()
		old.story.animals, old.story.mount = nil :: any, nil :: any
		local new = Schema.migrate(old)
		t.ok(new.story.animals ~= nil and new.story.mount == "", "old save")
		t.ok(L.pay(cfg, 18).credits > L.pay(cfg, 1).credits, "later worlds pay more")
	end)

	t.test("animals: charging needs speed, faster and heavier hits harder", function()
		t.eq(L.ram(cfg, "Horse", 10), 0, "at a walk")
		t.ok(L.ram(cfg, "Mammoth", 40) > L.ram(cfg, "Horse", 40), "heavier")
		t.ok(L.ram(cfg, "Horse", 51) > L.ram(cfg, "Horse", 26), "faster")
		t.ok(L.ram(cfg, "Horse", 500) <= cfg.kinds.Horse.ram, "with a limit")
	end)

	t.test("animals: the gait grows with speed and the legs take turns", function()
		local s0 = L.gait(cfg.gait, 0)
		local s1, _, _, _, k1 = L.gait(cfg.gait, 8)
		local s2, _, _, _, k2 = L.gait(cfg.gait, 45)
		t.eq(s0, 0, "standing legs are still")
		t.ok(s1 > 0 and s2 > s1 and k1 == 0 and k2 == 1, "walk, then gallop")
		t.ok(L.leg("FL", 0.25, 0) > 0.9 and L.leg("FR", 0.25, 0) < -0.9, "walk: crosswise")
		t.ok(L.leg("FL", 0.25, 1) > 0.9 and L.leg("BL", 0.25, 1) < -0.9, "gallop: front and back")
	end)

	t.test("animals: key, phone button, riding pose and an open meadow", function()
		t.eq(Config.get("Controls").actions.Animal.touch, true, "phone")
		t.ok(Loc.has("key.Animal") and Loc.has("touch.animal"), "names")
		t.ok(Config.get("SeatPoses").riding.RightHip ~= nil, "pose")
		local open = false
		for _, f in Config.get("Frontiers").spots.free do
			open = open
				or (f[1] == cfg.meadow.spot[1] and f[2] == cfg.meadow.spot[2] and f[3] >= cfg.meadow.radius)
		end
		t.ok(open, "meadow kept open")
	end)
end
