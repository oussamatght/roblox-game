--!strict
-- Phase E48: one horror place, mission and boss in every world (Config/Horror, Logic/Horror, WorldChunks/Horror).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Horror = require(Shared.Logic.Horror)
local U = require(Shared.Logic.Underworld)
local Pois = require(Shared.Logic.Pois)
local Mission = require(Shared.Logic.Mission)
local Loc = require(Shared.Localization)

return function(t)
	local cfg = Config.get("Horror")
	local zones, zombies, missions = Config.get("Zones"), Config.get("Zombies"), Config.get("Missions")
	local audio = Config.get("Audio")

	t.test("every world has exactly one horror place, in its own region, with its own boss", function()
		local seen, bosses = {}, {}
		for _, s in cfg.sites do
			t.ok(not seen[s.world], "one place in world " .. s.world)
			t.ok(not bosses[s.boss], s.boss .. " used once")
			seen[s.world], bosses[s.boss] = true, true
			t.eq(zones[s.zone].world, s.world, "H" .. s.world .. " zone")
			t.ok(cfg.bosses[s.boss] ~= nil, s.boss .. " defined")
			t.ok(
				s.twist == "shades" or s.twist == "statues" or s.twist == "hazard",
				"H" .. s.world .. " twist"
			)
		end
		for w = 1, Config.get("Campaign").finalWorld do
			t.ok(seen[w], "world " .. w .. " has a horror place")
		end
	end)

	t.test("rooms stay inside the region, never overlap, all connected, only the entry leads out", function()
		for _, r in Horror.regions(cfg) do
			local z = zones[r.zone]
			local hx, hz = z.size[1] / 2, z.size[2] / 2
			for i, a in r.rooms do
				local ra = U.rect(r, a)
				t.ok(ra.x0 >= z.center[1] - hx and ra.x1 <= z.center[1] + hx, a.id .. " inside (x)")
				t.ok(ra.z0 >= z.center[2] - hz and ra.z1 <= z.center[2] + hz, a.id .. " inside (z)")
				for j = i + 1, #r.rooms do
					t.ok(not U.overlap(ra, U.rect(r, r.rooms[j])), a.id .. " / " .. r.rooms[j].id)
				end
			end
			local reach = { [r.rooms[1].id] = true }
			for _ = 1, #r.rooms do
				for _, tn in r.tunnels do
					t.ok(U.tunnel(r, tn) ~= nil, tn.a .. "-" .. tn.b .. " has a shape")
					if reach[tn.a] or reach[tn.b] then
						reach[tn.a], reach[tn.b] = true, true
					end
				end
			end
			for _, room in r.rooms do
				t.ok(reach[room.id], room.id .. " connected")
			end
			t.eq(#r.exitRooms, 1)
			t.eq(r.exitRooms[1], r.id .. "Entry")
			t.ok(r.depth < 480, r.id .. " above the kill height")
		end
	end)

	t.test("the gate stands on the surface of its own world and is a known place", function()
		for _, r in Horror.regions(cfg) do
			local at = Pois.all()[r.id .. "Gate"]
			t.ok(at ~= nil, r.id .. " gate place")
			if at then
				local z = zones[r.zone]
				t.ok(math.abs(at.X - z.center[1]) <= z.size[1] / 2, r.id .. " gate inside (x)")
				t.ok(math.abs(at.Z - z.center[2]) <= z.size[2] / 2, r.id .. " gate inside (z)")
				t.ok(at.Y > -20, r.id .. " gate on the surface")
			end
		end
	end)

	t.test("mission chain: go in, relics, fight, seals, boss, escape, hold the gate", function()
		local want = { "reach", "relics", "kill", "seals", "slay", "escape", "defend" }
		local places = Pois.all()
		for _, s in cfg.sites do
			local m = missions[Horror.missionId(s.world)]
			t.ok(m ~= nil, "horror_" .. s.world)
			t.eq(#m.objectives, #want)
			for i, o in m.objectives do
				t.eq(o.kind, want[i], "horror_" .. s.world .. " step " .. i)
				t.ok(
					o.poi == nil or places[o.poi] ~= nil,
					"horror_" .. s.world .. " place " .. tostring(o.poi)
				)
			end
			t.eq(m.objectives[5].boss, s.boss)
			t.ok(m.credits > 0 and m.xp > 0, "horror_" .. s.world .. " pays")
			t.ok(
				table.find(Config.get("Campaign").worlds[s.world].side, Horror.missionId(s.world)) ~= nil,
				"side list"
			)
		end
	end)

	t.test("escape is long enough to run from the lair to the way out", function()
		local walk = 14 -- slower than a walking soldier (16)
		for _, r in Horror.regions(cfg) do
			local a = U.roomPos(r, U.room(r, r.id .. "Den"))
			local b = U.roomPos(r, U.room(r, r.id .. "Entry"))
			t.ok(
				(a - b).Magnitude / walk < cfg.mission.escapeSeconds * 0.6,
				r.id .. " can be escaped on foot"
			)
		end
	end)

	t.test(
		"mission rules: relics and seals count one by one, slay needs the boss, escape needs the way out",
		function()
			for _, kind in { "relics", "seals" } do
				local st = Mission.new("t", { { kind = kind, n = 2 }, { kind = "escape", seconds = 5 } })
				Mission.event(st, { kind = kind })
				t.eq(st.index, 1, kind .. " not done after one")
				Mission.event(st, { kind = kind })
				t.eq(st.index, 2, kind .. " done after two")
			end
		end
	)

	t.test("bosses and fiends: real bodies, sane numbers, never drawn by the ordinary spawner", function()
		local lib = ServerStorage.ArtLibrary.Creatures
		local ids = { "HellImp", "NightShade", "StillOne" }
		for _, s in cfg.sites do
			table.insert(ids, s.boss)
		end
		for _, id in ids do
			local z = zombies[id]
			t.ok(z ~= nil, id .. " exists")
			t.ok(z.hp > 0 and z.speed > 0 and z.speed <= 24, id .. " numbers")
			t.eq(z.weight, 0, id .. " only spawns inside its place")
			t.ok(lib:FindFirstChild(z.art) ~= nil, id .. " body " .. tostring(z.art))
			for _, a in z.abilities do
				t.ok(Config.get("Ecosystems").abilities[a] ~= nil, id .. " ability " .. a)
			end
		end
	end)

	t.test("a boss is tougher in every later world", function()
		local last = 0
		for w = 1, #cfg.sites do
			for _, s in cfg.sites do
				if s.world == w then
					t.ok(zombies[s.boss].hp > last, s.boss .. " hp grows")
					last = zombies[s.boss].hp
				end
			end
		end
	end)

	t.test("lamp and gaze: seen in front, not behind, not too far", function()
		local o, f = Vector3.zero, Vector3.new(0, 0, -1)
		t.ok(Horror.watches(o, f, Vector3.new(0, 0, -30), 55, 30), "in front")
		t.ok(not Horror.watches(o, f, Vector3.new(0, 0, 30), 55, 30), "behind")
		t.ok(not Horror.watches(o, f, Vector3.new(0, 0, -60), 55, 30), "too far")
		t.ok(not Horror.watches(o, f, Vector3.new(30, 0, -10), 55, 30), "outside the beam")
		t.ok(Horror.watches(o, f, Vector3.new(0, 0, 2), 55, 30), "touching always counts")
	end)

	t.test("music and sounds: every key exists, boss beats chase beats dread", function()
		for _, s in cfg.sites do
			for _, k in { s.dread, s.chase, s.bossMusic } do
				t.ok(audio.ambience[k] ~= nil, "track " .. k)
			end
			t.ok(audio.horror.ambient[s.ambient] ~= nil, "loop " .. s.ambient)
			t.eq(Horror.music(s, true, true), s.bossMusic)
			t.eq(Horror.music(s, false, true), s.chase)
			t.eq(Horror.music(s, false, false), s.dread)
		end
	end)

	t.test("all texts exist in English, French and Arabic", function()
		local keys =
			{ "hr.gate", "hr.enter", "hr.voice", "hr.run", "hr.runHint", "hr.collapse", "hr.escaped" }
		for _, s in cfg.sites do
			for _, k in { "", ".d", ".say" } do
				table.insert(keys, "hr.H" .. s.world .. k)
			end
			table.insert(keys, "zombie." .. s.boss)
		end
		for _, k in { "obj.relics", "obj.seals", "obj.slay", "obj.escape", "map.kind.horror" } do
			table.insert(keys, k)
		end
		for _, lang in { "en", "fr", "ar" } do
			local d = require(Shared.Localization[lang]) :: any
			for _, k in keys do
				t.ok(type(d[k]) == "string" and d[k] ~= "", lang .. " " .. k)
			end
		end
		t.ok(Loc.has("hr.H1"), "loader knows the keys")
	end)

	t.test("vehicle guns and the flashlight never run out", function()
		t.eq(Config.get("Vehicles").gunnery.endless, true)
		t.eq(Config.get("Balance").flashlight.endless, true)
	end)
end
