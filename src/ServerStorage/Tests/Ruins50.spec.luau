--!strict
-- Phase E50: wrecked places in every world (Config/Ruins) and the hills around them (Config/Relief).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Ruins = require(Shared.Logic.Ruins)
local Relief = require(Shared.Logic.Relief)
local Pois = require(Shared.Logic.Pois)
local Loc = require(Shared.Localization)

return function(t)
	local cfg = Config.get("Ruins")
	local zones = Config.get("Zones")

	t.test(
		"ruins: five places in every world, one gang camp and one haven each, inside their zone",
		function()
			local count, camps, havens = {}, {}, {}
			local ids = {}
			for _, s in cfg.sites do
				t.ok(not ids[s.id], s.id .. " unique")
				ids[s.id] = true
				count[s.world] = (count[s.world] or 0) + 1
				local kind = cfg.kinds[s.kind]
				t.ok(kind ~= nil, s.id .. " kind " .. s.kind)
				if kind.gang then
					camps[s.world] = (camps[s.world] or 0) + 1
				elseif kind.friends then
					havens[s.world] = (havens[s.world] or 0) + 1
				else
					t.ok(kind.crowd >= 10, s.kind .. " holds a crowd")
				end
				t.ok(cfg.themes[s.zone] ~= nil, s.zone .. " theme")
				t.ok(Loc.has("ruin." .. s.kind), "name of " .. s.kind)
				t.ok(Pois.get(s.id) ~= nil, s.id .. " on the map")
			end
			for w = 1, Config.get("Campaign").finalWorld do
				t.eq(count[w], 5, "world " .. w)
				t.eq(camps[w], 1, "camp in world " .. w)
				t.eq(havens[w], 1, "haven in world " .. w)
			end
		end
	)

	t.test("ruins: no place stands on another one, on a giant's field or on a horror entrance", function()
		local places = Ruins.places(cfg, zones)
		local taken: { { id: string, at: Vector3 } } = {}
		for _, s in Config.get("Siege").sites do
			table.insert(taken, { id = s.id, at = Pois.get(s.id .. "Field") :: Vector3 })
		end
		local function apart(a: Vector3, b: Vector3): number
			return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
		end
		for id, at in places do
			for other, o in places do
				if other ~= id then
					t.ok(apart(at, o) >= cfg.radius * 1.8, id .. " / " .. other)
				end
			end
			for _, o in taken do
				t.ok(apart(at, o.at) >= cfg.radius, id .. " / " .. o.id)
			end
		end
	end)

	t.test("ruins: every mesh a place asks for is in the art library", function()
		local props = ServerStorage.ArtLibrary.Props
		for name, kind in cfg.kinds do
			for _, a in kind.art or {} do
				local id = a.key
				t.ok(type(id) == "string" and props:FindFirstChild(id) ~= nil, name .. " " .. tostring(id))
			end
		end
	end)

	t.test("ruins: walls have a door in front, windows beside it, and fill their whole length", function()
		for _, len in { 14, 18, 22, 28 } do
			for _, front in { true, false } do
				local sum, doors = 0, 0
				for _, c in Ruins.columns(cfg.house, len, front) do
					sum += c.w
					doors += if c.kind == "door" then 1 else 0
				end
				t.near(sum, len, 0.01, "length " .. len)
				t.eq(doors, if front then 1 else 0, "doors " .. len)
			end
		end
		-- a player fits through the door and nothing solid stands in it
		local segs = Ruins.openingSegments(cfg.house, "door", cfg.house.storey, 1)
		t.eq(#segs, 1, "only the lintel")
		t.ok(segs[1][1] >= 6, "head room")
		t.ok(cfg.house.door.w >= 4, "wide enough")
	end)

	t.test("ruins: the blast corner is broken, the far corner stands", function()
		local h = cfg.house
		t.eq(Ruins.wallTop(11, 0, 0, 20, 20, h.minWall, 0.5), 11, "whole house")
		t.near(Ruins.wallTop(11, 0.8, 0, 20, 20, h.minWall, 0.5), h.minWall, 0.01, "stump at the blast")
		t.eq(Ruins.wallTop(11, 0.8, 40, 20, 20, h.minWall, 0.5), 11, "far corner")
		local last = 0
		for d = 0, 24, 3 do
			local top = Ruins.wallTop(11, 0.8, d, 20, 20, h.minWall, 0.5)
			t.ok(top >= last, "rises away from the blast")
			last = top
		end
	end)

	t.test("ruins: a nest rises in waves up to its crowd and never above the cap", function()
		local spawned, slain, waves = 0, 0, 0
		while spawned < 16 and waves < 50 do
			waves += 1
			local alive = spawned - slain
			local n = Ruins.nestWave(cfg, 16, spawned, alive)
			t.ok(n >= 0 and n <= cfg.nest.perWave, "wave size")
			t.ok(alive + n <= cfg.nest.alive, "cap")
			spawned += n
			if n == 0 then
				slain += 2
			end
		end
		t.eq(spawned, 16, "the whole crowd came")
		t.eq(Ruins.nestWave(cfg, 16, 16, 0), 0, "and no more")
	end)

	t.test("relief: the voxel fill puts the surface at the wanted height", function()
		local size = Config.get("Relief").cell
		for _, h in { -0.3, 0.35, 1, 2.5, 4, 6 } do
			local a, b, c = Relief.fill(h, size)
			t.near(-size / 2 + size * (a + b + c), h, 0.01, "height " .. h)
			t.ok(a >= b and b >= c, "filled from below " .. h)
		end
	end)

	t.test("relief: hills start flat beside anything built and never dip below the skin", function()
		local r = Config.get("Relief")
		local top = 0
		for i = 0, 400 do
			local x, z = i * 13.7, i * 7.3
			t.near(Relief.height(r, r.amp.grass, 1, x, z), r.skin, 0.001, "beside a building")
			local h = Relief.height(r, r.amp.grass, 30, x, z)
			t.ok(h >= r.skin and h <= r.skin + r.amp.grass, "in range")
			top = math.max(top, h)
			-- a step to the next cell can be walked up
			local near = Relief.height(r, r.amp.grass, 30, x + r.cell, z)
			t.ok(math.abs(h - near) < r.cell, "walkable")
		end
		t.ok(top > 3, "real hills")
	end)

	t.test("relief: distance to the nearest built cell", function()
		local w, d = 9, 9
		local room = buffer.create(w * d)
		for i = 0, w * d - 1 do
			buffer.writeu8(room, i, 200)
		end
		buffer.writeu8(room, 4 * w + 4, 0)
		Relief.distances(room, w, d)
		t.eq(buffer.readu8(room, 4 * w + 4), 0, "the wall")
		t.eq(buffer.readu8(room, 4 * w + 5), 1, "next to it")
		t.eq(buffer.readu8(room, 0), 8, "the corner")
	end)
end
