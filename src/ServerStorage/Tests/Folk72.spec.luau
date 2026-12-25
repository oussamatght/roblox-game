--!strict
-- Phase E72: the survivors of the second lands (Config/Folk, Logic/Folk).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local L = require(Shared.Logic.Folk)
local Thrills = require(Shared.Logic.Thrills)
local Schema = require(Shared.Logic.ProfileSchema)
local Factory = require(ServerStorage.ModelFactory.Folk)

return function(t)
	local cfg = Config.get("Folk")
	local last = Config.get("Campaign").finalWorld

	t.test("folk: somebody in every world, with a body, a keepsake and their own words", function()
		t.eq(#cfg.people, last, "one per world")
		local seen = {}
		local lib = ServerStorage:FindFirstChild("ArtLibrary")
		for _, who in cfg.people do
			t.ok(not seen[who.id], who.id .. " is unique")
			seen[who.id] = true
			for _, k in { "", ".item", ".ask", ".reads" } do
				t.ok(Loc.has("folk." .. who.id .. k), who.id .. k)
			end
			t.ok(lib ~= nil and lib.Folk:FindFirstChild(who.id) ~= nil, who.id .. " body")
			t.ok(lib ~= nil and lib.Keepsakes:FindFirstChild(who.id) ~= nil, who.id .. " keepsake")
		end
		for id in cfg.gift.items do
			t.ok(Config.get("Items")[id] ~= nil, id .. " is an item")
		end
	end)

	t.test("folk: every letter goes to another world, and everybody gets exactly one", function()
		local got = {}
		for w = 1, last do
			local to = L.to(cfg, w)
			t.ok(to ~= w and to >= 1 and to <= last, "letter of world " .. w)
			t.ok(not got[to], "one letter for world " .. to)
			got[to] = true
			t.eq(L.from(cfg, to), w, "the way back")
		end
	end)

	t.test("folk: the story goes step by step and talking never skips work", function()
		t.eq(L.talk("new"), "lost", "asks")
		t.eq(L.talk("lost"), nil, "the keepsake has to be found")
		t.eq(L.talk("found"), "hunt", "thanks")
		t.eq(L.talk("hunt"), nil, "the land has to be safer")
		t.eq(L.talk("hunted"), "letter", "writes")
		t.eq(L.talk("letter"), nil, "the letter has to arrive")
		t.eq(L.talk("friend"), nil, "done")
		t.ok(L.hunt(cfg, last) > L.hunt(cfg, 1) and L.hunt(cfg, last) <= 16, "a fair hunt")
		for _, what in { "found", "hunted", "letter" } do
			t.ok(L.pay(cfg, what, last).credits > L.pay(cfg, what, 1).credits, what .. " pays more later")
		end
	end)

	t.test("folk: saves keep every story, broken ones start again", function()
		local story = Schema.default().story
		t.eq(L.step(story, 3), "new", "new player")
		story.folk = { w3 = { s = "hunt", h = 4 }, w4 = { s = "nonsense" }, w5 = 7, w6 = { s = "friend" } }
		t.eq(L.step(story, 3), "hunt", "kept")
		t.eq(L.step(story, 4), "new", "unknown step")
		t.eq(L.step(story, 5), "new", "junk")
		t.eq(L.friends(cfg, story), 1, "friends")
		local old = Schema.default()
		old.story.folk = nil :: any
		t.ok(Schema.migrate(old).story.folk ~= nil, "old save")
	end)

	t.test("folk: camp and keepsake are small, the person can wave", function()
		local tint = Color3.new(1, 0.8, 0.5)
		local camp = Factory.camp(tint)
		t.ok(#camp:GetDescendants() < 45, "camp " .. #camp:GetDescendants())
		camp:Destroy()
		for _, who in cfg.people do
			local m, k = Factory.person(who.id, cfg.height), Factory.keepsake(who.id, 2.2, tint)
			for _, n in { "Body", "Head", "RightArm", "LeftArm" } do
				local p = m:FindFirstChild(n)
				t.ok(p ~= nil and p:FindFirstChild("Joint") ~= nil, who.id .. " " .. n)
			end
			local head = m:FindFirstChild("Head") :: BasePart
			t.ok(head.Position.Y > 4 and head.Position.Y < cfg.height, who.id .. " head up")
			t.ok((m:FindFirstChild("RightArm") :: BasePart).Position.X > 0, who.id .. " looks to the front")
			t.ok(#k:GetDescendants() < 12, who.id .. " keepsake")
			m:Destroy()
			k:Destroy()
		end
	end)

	t.test("folk: camps, meadows and scenery keep out of the race gates", function()
		local rally, fr = Config.get("Thrills").rally, Config.get("Frontiers")
		local gates = Thrills.gates(rally, fr, Config.get("Ruins").radius)
		t.ok(not Thrills.inGate(rally, gates, cfg.spot[1], cfg.spot[2], 8), "camp")
		local m = Config.get("Animals").meadow
		t.ok(not Thrills.inGate(rally, gates, m.spot[1], m.spot[2], 0), "middle of the meadow")
		t.ok(Thrills.inGate(rally, gates, gates[1].X + rally.radius + 1, gates[1].Y, 3), "a tree at the edge")
		t.ok(not Thrills.inGate(rally, gates, gates[1].X + rally.radius + 4, gates[1].Y, 3), "beside it")
	end)
end
