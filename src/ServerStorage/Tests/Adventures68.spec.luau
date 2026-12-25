--!strict
-- Phase E68: balloon rides, buried treasure and fishing in the frontiers (Config/Adventures).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local L = require(Shared.Logic.Adventures)
local Frontiers = require(Shared.Logic.Frontiers)
local Roads = require(Shared.Logic.Roads)
local Schema = require(Shared.Logic.ProfileSchema)
local Loc = require(Shared.Localization)
local Art = require(ServerStorage.ModelFactory.PropArt)
local Factory = require(ServerStorage.ModelFactory.Adventures)

return function(t)
	local cfg = Config.get("Adventures")
	local fr = Config.get("Frontiers")
	local final = Config.get("Campaign").finalWorld

	t.test("balloon: starts and lands on its pad, flies smoothly and never leaves its land", function()
		local c = cfg.balloon
		local total = L.flightTime(c)
		t.ok(total > 60 and total < 180, "a flight takes " .. math.floor(total) .. " s")
		local a, b = L.balloonAt(c, 0), L.balloonAt(c, total)
		for _, p in { a, b } do
			t.near(p.X, c.spot[1], 0.1, "pad x")
			t.near(p.Z, c.spot[2], 0.1, "pad z")
			t.near(p.Y, 0, 0.1, "on the ground")
		end
		local last, top = a, 0
		for s = 0.5, total, 0.5 do
			local p = L.balloonAt(c, s)
			t.ok((p - last).Magnitude <= c.speed * 1.6 * 0.5, "no jump at " .. s)
			t.ok(math.abs(p.X) < fr.size / 2 and math.abs(p.Z) < fr.size / 2, "over its land at " .. s)
			top, last = math.max(top, p.Y), p
		end
		t.ok(top >= c.height, "high up")
		-- it goes around the giant, not through it
		for _, s in fr.sites do
			local size = Art.size(s.art, s.size) :: Vector3
			t.ok(c.radius - c.size / 2 > math.max(size.X, size.Z) / 2 + 20, s.id .. " giant beside the way")
		end
	end)

	t.test("balloon: lanterns hang beside the way, within a shot", function()
		local c = cfg.balloon
		local list = L.lanterns(c, 7)
		t.eq(#list, c.lanterns.count, "count")
		for i, at in list do
			local near = math.huge
			for s = c.rise, L.flightTime(c) - c.rise, 0.5 do
				near = math.min(near, (L.balloonAt(c, s) - at).Magnitude)
			end
			t.ok(near > c.size / 2 - 6 and near < 70, "lantern " .. i .. " passes at " .. math.floor(near))
		end
	end)

	t.test("treasure: every land has enough open places, off the road, the lake and the villages", function()
		local c, village = cfg.treasure, Config.get("Ruins").radius
		for _, s in fr.sites do
			local list = L.treasureSpots(c, fr, s.world, village)
			t.eq(#list, c.candidates, s.id .. " places")
			for _, p in list do
				t.ok(p.Magnitude >= c.away, s.id .. " away from the giant")
				t.ok(Frontiers.free(fr, p.X, p.Y, 6, village), s.id .. " open ground")
				local x, z = Frontiers.toWorld(s, p.X, p.Y)
				t.ok(not Roads.onRoad(Config.get("Roads"), x, z, 0) or s.world == 11, s.id .. " off the road")
			end
			local again = L.treasureSpots(c, fr, s.world, village)
			t.ok(again[1] == list[1], "same on every server")
		end
	end)

	t.test("treasure: cold, warm, hot; the first one pays more", function()
		local c = cfg.treasure
		t.eq(L.heat(c, 10), "hot", "near")
		t.eq(L.heat(c, 100), "warm", "closer")
		t.eq(L.heat(c, 400), "cold", "far")
		t.ok(c.see <= c.heat.hot, "the cross shows itself when it is hot")
		local a, b = L.treasurePay(c, 3, true), L.treasurePay(c, 3, false)
		t.ok(a.credits > b.credits and a.tokens > 0 and b.tokens == 0, "pay")
	end)

	t.test("fishing: every roll catches something, chances follow the table", function()
		local c = cfg.fishing
		local seen, n = {} :: { [string]: number }, 20000
		for i = 0, n - 1 do
			local k = L.bite(c, i / n)
			seen[k] = (seen[k] or 0) + 1
		end
		local total = 0
		for _, k in c.chance do
			total += k
		end
		for kind, k in c.chance do
			t.near((seen[kind] or 0) / n, k / total, 0.01, kind)
			t.ok(kind == "dead" or c.fish[kind] ~= nil, kind .. " is known")
		end
		t.ok(c.bite >= 1.2, "time to react on a phone")
	end)

	t.test("adventures: names in every language, saves, models stay small", function()
		for w = 1, final do
			t.ok(Loc.has("fish." .. L.fishId("world", w)), "fish of world " .. w)
		end
		for kind in cfg.fishing.fish do
			t.ok(kind == "world" or Loc.has("fish." .. kind), kind)
		end
		for _, k in { "cold", "warm", "hot" } do
			t.ok(Loc.has("adv.heat." .. k), k)
		end
		local old = Schema.default()
		old.story.fish, old.story.treasures = nil :: any, nil :: any
		local new = Schema.migrate(old)
		t.ok(new.story.fish ~= nil and new.story.treasures ~= nil, "old save")
		local tint = Color3.new(1, 1, 1)
		for name, m in
			{
				pad = Factory.pad(tint),
				balloon = Factory.balloon(cfg.balloon),
				lantern = Factory.lantern(tint),
				board = Factory.board(),
				cross = Factory.cross(),
				chest = Factory.chest(),
				fish = Factory.fish(cfg.fishing.fish.gold, false),
			}
		do
			t.ok(#m:GetDescendants() < 60, name .. " " .. #m:GetDescendants())
			m:Destroy()
		end
	end)
end
