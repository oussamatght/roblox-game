--!strict
-- Phase E67: a second land for every world behind the old wall (Config/Frontiers).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local L = require(Shared.Logic.Frontiers)
local MapData = require(Shared.Logic.MapData)
local Pois = require(Shared.Logic.Pois)
local Roads = require(Shared.Logic.Roads)
local Relief = require(Shared.Logic.Relief)
local Schema = require(Shared.Logic.ProfileSchema)
local Loc = require(Shared.Localization)
local Art = require(ServerStorage.ModelFactory.PropArt)
local Factory = require(ServerStorage.ModelFactory.Frontiers)

return function(t)
	local cfg = Config.get("Frontiers")
	local zones = Config.get("Zones")
	local border = Config.get("Outskirts").border
	local h = cfg.size / 2

	t.test("frontiers: one for every world, each with its own giant, name and story", function()
		local worlds, arts = {}, {}
		for _, s in cfg.sites do
			t.ok(not worlds[s.world] and not arts[s.art], s.id .. " is unique")
			worlds[s.world], arts[s.art] = true, true
			t.eq(zones[s.zone].world, s.world, s.id .. " home")
			t.ok(Art.size(s.art, s.size) ~= nil, s.art .. " has a mesh")
			t.ok(Loc.has("frontier." .. s.art) and Loc.has("frontier." .. s.art .. ".d"), s.art .. " texts")
			t.eq(#s.villages, #cfg.spots.villages, s.id .. " villages")
			for _, k in s.villages do
				t.ok(Config.get("Ruins").kinds[k] ~= nil, k .. " is a known place")
			end
		end
		for w = 1, Config.get("Campaign").finalWorld do
			t.ok(worlds[w], "world " .. w .. " has a frontier")
		end
	end)

	t.test(
		"frontiers: inside the wall, off every old region, off each other and off the sky island",
		function()
			for i, s in cfg.sites do
				local x, z = s.center[1], s.center[2]
				t.ok(x - h > border.minX + 20 and x + h < border.maxX - 20, s.id .. " x inside the wall")
				t.ok(z - h > border.minZ + 20 and z + h < border.maxZ - 20, s.id .. " z inside the wall")
				for id, o in zones do
					t.ok(
						math.abs(x - o.center[1]) >= h + o.size[1] / 2
							or math.abs(z - o.center[2]) >= h + o.size[2] / 2,
						s.id .. " / zone " .. id
					)
				end
				for j, o in cfg.sites do
					if j ~= i then
						t.ok(
							math.abs(x - o.center[1]) >= cfg.size or math.abs(z - o.center[2]) >= cfg.size,
							s.id .. " / " .. o.id
						)
					end
				end
			end
		end
	)

	t.test("frontiers: the land belongs to its home world, on the map's floor", function()
		for _, s in cfg.sites do
			t.eq(MapData.zoneAt(s.center[1], s.center[2]), s.zone, s.id .. " zone")
			t.eq(MapData.altitudeAt(s.center[1], s.center[2]), 0, s.id .. " height")
		end
		t.eq(L.homeAt(cfg, 0, 0), nil, "not the Fort")
	end)

	t.test("frontiers: a road leads into every one, and it never crosses a village or the lake", function()
		local roads = Config.get("Roads")
		for _, s in cfg.sites do
			local x, z = L.toWorld(s, 0, -h)
			t.ok(Roads.onRoad(roads, x, z, 0), s.id .. " road at its edge")
			local px, pz = L.toWorld(s, 0, -cfg.plaza - 8)
			t.ok(Roads.onRoad(roads, px, pz, 0), s.id .. " road at the square")
			for _, p in cfg.spots.villages do
				local vx, vz = L.toWorld(s, p[1], p[2])
				t.ok(
					not Roads.onRoad(roads, vx, vz, Config.get("Ruins").radius),
					s.id .. " village off the road"
				)
			end
			local lx, lz = L.toWorld(s, cfg.spots.lake[1], cfg.spots.lake[2])
			t.ok(not Roads.onRoad(roads, lx, lz, cfg.lake.radius), s.id .. " lake off the road")
			-- the ring road can be reached from the Fort
			local name = "frontier" .. s.world
			local found = false
			for _, seg in roads.segments do
				found = found or seg.id == name
			end
			t.ok(found, name)
		end
	end)

	t.test("frontiers: places are known, turned with their road and kept free of plants", function()
		for _, s in cfg.sites do
			t.ok(Pois.get(s.id) ~= nil, s.id)
			for i in cfg.spots.villages do
				local at = Pois.get(L.villageId(s.world, i))
				t.ok(at ~= nil and MapData.zoneAt(at.X, at.Z) == s.zone, s.id .. " village " .. i)
			end
			-- the road side is nearer to the ring than the far side
			local ax, az = L.toWorld(s, 0, -h)
			local bx, bz = L.toWorld(s, 0, h)
			local mid = Vector2.new(0, 2150)
			t.ok(
				(Vector2.new(ax, az) - mid).Magnitude < (Vector2.new(bx, bz) - mid).Magnitude,
				s.id .. " turned"
			)
		end
		local vr = Config.get("Ruins").radius
		t.ok(not L.free(cfg, 0, 0, 4, vr), "not on the square")
		t.ok(not L.free(cfg, cfg.spots.lake[1], cfg.spots.lake[2], 4, vr), "not in the lake")
		t.ok(not L.free(cfg, 0, -h + 10, 4, vr), "not on the road")
		t.ok(L.free(cfg, 0, h - 40, 4, vr), "but behind the square")
	end)

	t.test("frontiers: lakes have banks above their water, hills stay walkable", function()
		local level, water = L.lakeAt(cfg, 0, 0)
		t.ok(water and level == cfg.lake.level, "water in the middle")
		local top, wet = L.lakeAt(cfg, cfg.lake.radius + 1, 0)
		t.ok(not wet and (top :: number) > cfg.lake.level, "the bank holds it")
		t.eq(L.lakeAt(cfg, cfg.lake.radius + cfg.lake.bank + 1, 0), nil, "and ends")
		local size = Config.get("Relief").cell
		for _, y in { 0.35, 4, 9, 17 } do
			local sum = 0
			for k = 1, cfg.relief.layers do
				sum += Relief.fillAt(y, size, k)
			end
			t.near(-size / 2 + size * sum, y, 0.01, "height " .. y)
		end
		for _, s in cfg.sites do
			t.ok(s.hills <= (cfg.relief.layers - 1) * size - 2, s.id .. " hills fit the layers")
		end
	end)

	t.test("frontiers: the square and the beacon stay cheap, texts exist", function()
		for _, s in cfg.sites do
			local m, b = Factory.plaza(s, cfg.plaza), Factory.beacon(s)
			t.ok(#m:GetDescendants() < 220, s.id .. " square " .. #m:GetDescendants())
			t.ok(#b:GetDescendants() < 20, s.id .. " beacon")
			t.ok(m:FindFirstChild("Giant") ~= nil, s.id .. " giant")
			m:Destroy()
			b:Destroy()
		end
		for _, k in { "beacon", "beacon.do", "lit", "wave", "held", "all", "found" } do
			t.ok(Loc.has("frontier." .. k), k)
		end
		t.ok(Loc.has(cfg.checkpoint.nameKey) and Loc.has("map.kind.frontier"), "names")
	end)

	t.test("beacon: waves grow with the team, the first hold pays in full, saves keep it", function()
		t.eq(L.wave(cfg, 1, 1), cfg.beacon.waves[1], "alone")
		t.ok(L.wave(cfg, 3, 4) > L.wave(cfg, 3, 1), "four players")
		for i = 2, #cfg.beacon.waves do
			t.ok(L.wave(cfg, i, 1) > L.wave(cfg, i - 1, 1), "wave " .. i)
		end
		local first, again = L.pay(cfg, 5, true), L.pay(cfg, 5, false)
		t.ok(first.credits > again.credits and again.credits > 0 and again.tokens == 0, "pay")
		t.ok(L.pay(cfg, 18, true).credits > first.credits, "further worlds pay more")
		local old = Schema.default()
		old.story.frontiers = nil :: any
		t.ok(Schema.migrate(old).story.frontiers ~= nil, "old save")
	end)

	t.test("ground: grass blades grow in patches, on a part of every meadow", function()
		local Relief = require(ReplicatedStorage.Shared.Logic.Relief)
		local c = Config.get("Relief")
		t.ok(c.colors[c.blades.open] or cfg.colors[c.blades.open], "the open grass has its colour")
		for _, s in cfg.sites do
			local n, all = 0, 0
			for x = -340, 340, 20 do
				for z = -340, 340, 20 do
					all += 1
					n += if Relief.blades(c.blades, s.center[1] + x, s.center[2] + z) then 1 else 0
				end
			end
			t.ok(n / all > 0.12 and n / all < 0.6, s.id .. " share " .. math.floor(n / all * 100))
		end
	end)
end
