--!strict
-- Phase E55: boss animation (Config/BossMotion, Logic/BossMotion)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Motion = require(Shared.Logic.BossMotion)

local ROOT = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local SHOULDER = CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
local SHOULDER1 = CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
local HIPS = {
	{
		CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		"rh",
	},
	{
		CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		"lh",
	},
}

local function input(over: { [string]: any }): any
	local i: { [string]: any } = {
		t = 3,
		phase = 0,
		swing = 0,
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
	}
	for k, v in over do
		i[k] = v
	end
	return i
end

-- the rig of ModelFactory/Zombies at scale 1: torso, and the ends of the right hand and of the lower foot
local function measure(p: any): (CFrame, Vector3, number)
	local torso = ROOT * CFrame.new(0, 0, p.lift) * p.body * ROOT:Inverse()
	local hand = (torso * SHOULDER * p.rs * SHOULDER1:Inverse()) * Vector3.new(0, -1, 0)
	local low = math.huge
	for _, h in HIPS do
		low = math.min(low, ((torso * h[1] * p[h[3]] * h[2]:Inverse()) * Vector3.new(0, -1, 0)).Y)
	end
	return torso, hand, low
end

return function(t)
	local cfg = Config.get("BossMotion")
	local zombies = Config.get("Zombies")

	t.test(
		"boss motion: every world boss, horror boss and giant has its own entry, and every clip exists",
		function()
			local n = 0
			for id, z in zombies do
				if z.tier == "boss" or z.horror == "boss" or z.siege then
					t.ok(cfg.bosses[id] ~= nil, id .. " has no motion of its own")
					n += 1
				end
				if z.tier == "miniboss" then
					t.ok(Motion.kit(cfg, id, z) ~= nil, id .. " moves like a small infected")
				end
			end
			t.ok(n >= 38, "bosses " .. n)
			for id, b in cfg.bosses do
				t.ok(zombies[id] ~= nil, id .. " is not a creature")
				t.ok(cfg.styles[b.style] ~= nil, id .. " style")
				for tele, clip in b.clips or {} do
					t.ok(cfg.telegraphs[tele] ~= nil and cfg.clips[clip] ~= nil, id .. " " .. tele)
				end
			end
			for id, s in cfg.styles do
				for _, list in { s.melee, s.habits, { s.death } } do
					for _, clip in list do
						t.ok(cfg.clips[clip] ~= nil, id .. " " .. clip)
					end
				end
			end
			for tele, clip in cfg.telegraphs do
				t.ok(cfg.clips[clip].wind ~= nil, tele .. " needs a warning pose")
			end
			t.eq(Motion.kit(cfg, "Walker", zombies.Walker), nil, "ordinary infected keep their own walk")
		end
	)

	t.test("boss motion: feet stay on the ground in every clip, and no pose is broken", function()
		for id in cfg.bosses do
			local kit = Motion.kit(cfg, id, zombies[id]) :: any
			local floats = kit.style.hover ~= nil
			local function check(what: string, over: { [string]: any }, tolerance: number)
				local p = Motion.sample(kit, input(over))
				local torso, hand, low = measure(p)
				t.ok(
					torso.Position.Magnitude < 8 and hand.Magnitude < 12,
					id .. " " .. what .. " out of place"
				)
				if not floats then
					t.ok(
						low > -3 - tolerance and low < -3 + 0.12,
						("%s %s foot at %.2f"):format(id, what, low)
					)
				end
			end
			local dip = kit.style.bob + 0.05
			for i = 0, 12 do
				check("walk", { phase = i * 0.55, swing = 1, t = i }, dip)
			end
			for tele in cfg.telegraphs do
				for _, at in { 0.2, 0.6, 1.2 } do
					check(tele, { telegraph = tele, teleT = at }, 0.35)
					check(tele .. " strike", { strike = tele, strikeT = at / 2 }, 0.35)
				end
			end
			for _, at in { 0.1, 0.5, 1, 1.5, 2.2 } do
				check("rage", { phaseT = at }, 0.05)
				check("arrive", { bornT = at }, 0.05)
				check("exposed", { exposed = true, exposedT = at }, 0.05)
			end
		end
	end)

	t.test("boss motion: warnings wind up, then the blow travels far and fast", function()
		for _, name in { "overhead", "fist", "bodyslam", "sweep", "scythe", "hurl" } do
			local kit = Motion.kit(cfg, "Abomination", zombies.Abomination) :: any
			kit.telegraphs.slam = name
			local impact = cfg.clips[name].hit[1].t
			local _, up = measure(Motion.sample(kit, input({ telegraph = "slam", teleT = 1 })))
			local _, down = measure(Motion.sample(kit, input({ strike = "slam", strikeT = impact })))
			t.ok((up - down).Magnitude > 2, ("%s only moves %.1f"):format(name, (up - down).Magnitude))
			t.ok(impact <= 0.2, name .. " is slow")
		end
	end)

	t.test("boss motion: a chain of blows changes hands, a finished one is not repeated", function()
		local kit = Motion.kit(cfg, "HarvestKing", zombies.HarvestKing) :: any
		local clip, part, _, side =
			Motion.pick(kit, input({ telegraph = "cleave", teleT = 1, attackT = 0.1, attacks = 2 }))
		t.eq(clip, "scythe", "its own cleave")
		t.eq(part, "hit", "a blow inside the warning")
		local _, _, _, other =
			Motion.pick(kit, input({ telegraph = "cleave", teleT = 1, attackT = 0.1, attacks = 3 }))
		t.eq(side, -other, "the next one comes from the other side")
		local _, _, at =
			Motion.pick(kit, input({ strike = "cleave", strikeT = 0.1, attackT = 0.3, attacks = 3 }))
		t.eq(at, 0.3, "the last blow goes on when the warning ends")
		clip = Motion.pick(kit, input({ exposed = true, telegraph = "cleave", teleT = 1 }))
		t.eq(clip, "spent", "a tired boss does not swing")
		clip = Motion.pick(kit, input({ swing = 1 }))
		t.eq(clip, nil, "just walking")
	end)

	t.test("boss motion: no two bosses move alike", function()
		local seen: { [string]: string } = {}
		for id in cfg.bosses do
			local kit = Motion.kit(cfg, id, zombies[id]) :: any
			local sum = {}
			for k, v in kit.style do
				if type(v) == "number" then
					table.insert(sum, k .. math.floor(v * 100))
				elseif k == "habits" or k == "melee" then
					table.insert(sum, table.concat(v, "+"))
				end
			end
			for k, v in kit.telegraphs do
				table.insert(sum, k .. v)
			end
			table.sort(sum)
			local key = table.concat(sum, " ")
			t.ok(seen[key] == nil, id .. " moves exactly like " .. tostring(seen[key]))
			seen[key] = id
		end
	end)

	t.test("boss motion: giants step slower, a dead boss ends on the ground", function()
		local kit = Motion.kit(cfg, "QuarryColossus", zombies.QuarryColossus) :: any
		t.ok(Motion.cadence(kit, 9, 3) < Motion.cadence(kit, 9, 1) * 0.6, "long strides")
		for id, b in cfg.bosses do
			local k = Motion.kit(cfg, id, zombies[id]) :: any
			local torso = measure(Motion.sample(k, input({ state = "Dead", dead = 6 })))
			t.ok(
				torso.Position.Y < -0.9,
				("%s (%s) hangs in the air at %.2f"):format(id, b.style, torso.Position.Y)
			)
		end
	end)

	t.test("escorts: a walking person has the joints of a rig and keeps its shape", function()
		local Npc = require(game:GetService("ServerStorage").ModelFactory.Npc)
		local at = CFrame.new(0, 500, 0) * CFrame.Angles(0, 0.7, 0)
		local still = Npc.build(nil :: any, at, "still", Color3.new(1, 1, 1), "kessler")
		local m = Npc.walker(nil :: any, at, "test", Color3.new(1, 1, 1), "kessler")
		local torso = m:FindFirstChild("Torso") :: BasePart
		t.ok((m.PrimaryPart :: any):FindFirstChild("RootJoint") ~= nil, "root joint")
		for _, name in { "Neck", "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip" } do
			local j = torso:FindFirstChild(name) :: Motor6D
			t.ok(j ~= nil, name)
			local p1 = j.Part1 :: BasePart
			local off = (torso.CFrame * j.C0 * j.C1:Inverse()).Position - p1.Position
			t.ok(off.Magnitude < 0.01, name .. " moves the limb")
			local same = (still :: any).Body[p1.Name] :: BasePart
			t.ok((same.Position - p1.Position).Magnitude < 0.01, p1.Name .. " stands elsewhere")
		end
		t.ok(m:HasTag("Walker"), "animated on the client")
		m:Destroy()
		still:Destroy()
	end)

	t.test(
		"infected: someone who hears a shot far away keeps thinking; a boss never sleeps in its fight",
		function()
			local AI = require(Shared.Logic.ZombieAI)
			t.eq(AI.staysAwake(false, "normal", nil), false, "nobody near, nothing heard")
			t.eq(AI.staysAwake(false, "normal", 2), true, "just heard something")
			t.eq(AI.staysAwake(false, "normal", 30), false, "long ago")
			t.eq(AI.staysAwake(false, "boss", nil), true, "boss")
			t.eq(AI.staysAwake(true, "normal", nil), true, "gate attackers")
		end
	)
end
