--!strict
-- Phase E26: regions for worlds 12-14 (M Abandoned Village, N Biohazard Laboratory, O Sky Island in the sky).
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local MapData = require(Shared.Logic.MapData)
local Ecosystem = require(Shared.Logic.Ecosystem)
local Pois = require(Shared.Logic.Pois)

local NEW = {
	M = {
		world = 12,
		boss = "HollowReaper",
		chain = { "village_foothold", "village_bells", "village_reaper" },
	},
	N = { world = 13, boss = "PatientGenesis", chain = { "lab_foothold", "lab_samples", "lab_genesis" } },
	O = { world = 14, boss = "StormTyrant", chain = { "sky_foothold", "sky_rods", "sky_tyrant" } },
}

return function(t)
	local zones, eco = Config.get("Zones"), Config.get("Ecosystems")

	t.test(
		"M, N, O host worlds 12-14 and overlap no other region; M and N inside the wall, O in the sky",
		function()
			local b = Config.get("Outskirts").border
			for id, n in NEW do
				local z = zones[id]
				t.eq(z.world, n.world, id .. " world")
				t.eq(Ecosystem.worldOfZone(eco, id), n.world, id .. " ecosystem")
				for other, o in zones do
					if other ~= id then
						local apart = math.abs(z.center[1] - o.center[1]) >= (z.size[1] + o.size[1]) / 2
							or math.abs(z.center[2] - o.center[2]) >= (z.size[2] + o.size[2]) / 2
						t.ok(apart, id .. " overlaps " .. other)
					end
				end
				if id ~= "O" then
					t.ok(z.center[2] + z.size[2] / 2 < b.maxZ - 100, id .. " inside the wall")
					t.ok(z.altitude == nil, id .. " on the ground")
				end
			end
			local o = zones.O
			t.ok(o.altitude and o.altitude > 400, "Sky Island is high up")
			t.ok(
				o.center[1] - o.size[1] / 2 > b.maxX,
				"Sky Island is past the wall (no ground region under it, ever)"
			)
			local g = Config.get("Outskirts").ground
			t.ok(g.maxZ >= b.maxZ + 600, "ground reaches past the northern mountains")
			t.ok(o.center[1] + o.size[1] / 2 < g.maxX, "plain under the island")
			-- the campaign now runs through missions in these worlds
			for _, n in NEW do
				local w = Config.get("Campaign").worlds[n.world]
				t.eq(#w.required, 3, "world " .. n.world .. " missions")
				t.eq(w.required[3], n.chain[3], "world " .. n.world .. " ends on its boss")
			end
		end
	)

	t.test("each region has its mission chain, outpost, boss arena, text, scene and loot", function()
		local missions = Config.get("Missions")
		for id, n in NEW do
			t.eq(MapData.bossOf(id), n.boss, id .. " boss on the map")
			local op = Config.get("Outposts")["Outpost" .. id]
			t.ok(op ~= nil and missions[op.unlockedBy] ~= nil, id .. " outpost")
			local zb = Config.get("Zombies")[n.boss]
			t.ok(zb ~= nil and zb.tier == "boss", n.boss .. " boss config")
			t.ok(eco.worlds[n.world].boss == n.boss, n.boss .. " is world " .. n.world .. "'s boss")
			local layout = Config.get("ZoneLayouts")[id]
			for _, b in layout.buildings do
				t.ok(Loc.has(b.locKey), b.locKey)
				local p = Pois.get(b.name)
				t.ok(p ~= nil and MapData.zoneAt(p.X, p.Z) == id, b.name .. " inside " .. id)
				t.ok(
					p ~= nil and math.abs(p.Y - (zones[id].altitude or 0)) < 0.01,
					b.name .. " at its ground height"
				)
			end
			t.ok(Loc.has("zone." .. id) and Loc.has("loc." .. id .. ".d"), id .. " text")
			t.ok(Config.get("Story").cutscenes["arrive_" .. id] ~= nil, id .. " arrival scene")
			t.ok(Config.get("LootTables")[id] ~= nil, id .. " loot")
			for i, mid in n.chain do
				local m = missions[mid]
				t.ok(m ~= nil, mid .. " exists")
				if m then
					t.ok(Loc.has(m.nameKey) and Loc.has(m.descKey), mid .. " text")
					t.ok(missions[m.requires] ~= nil, mid .. " requires " .. tostring(m.requires))
					if i > 1 then
						t.eq(m.requires, n.chain[i - 1], mid .. " follows the chain")
					end
				end
			end
		end
		t.eq(missions.village_foothold.requires, "quarry_colossus", "world 12 starts after world 11's boss")
		-- the world-12-14 easter eggs moved into their own regions
		for _, s in Config.get("Secrets").list do
			if s.world >= 12 and s.world <= 14 then
				local p = Pois.get(s.poi)
				t.ok(
					p ~= nil and eco.worlds[s.world].zone == MapData.zoneAt(p.X, p.Z),
					s.id .. " in its world"
				)
			end
		end
	end)

	t.test("the sky: landing pad, lift station, airspace and fall rules", function()
		local sky = Config.get("SkyIsland")
		local o = zones.O
		local land = Config.get("Roads").entrances.O
		t.ok(MapData.zoneAt(land[1], land[2]) == "O", "landing pad on the island")
		t.ok(sky.landing[1] == land[1] and sky.landing[2] == land[2], "lift lands where travel arrives")
		local b = Config.get("Outskirts").border
		t.ok(
			sky.ground[1] < b.maxX - 20 and MapData.zoneAt(sky.ground[1], sky.ground[2]) == nil,
			"lift station inside the wall, in open country"
		)
		t.eq(MapData.altitudeAt(o.center[1], o.center[2]), o.altitude, "altitude on the island")
		t.eq(MapData.altitudeAt(0, 650), 0, "ground elsewhere")
		t.eq(MapData.airBase(sky.ground[1], sky.ground[2]), o.altitude, "aircraft may climb near the island")
		t.eq(MapData.airBase(0, 0), 0, "normal ceiling over the Fort")
		-- every helicopter can reach the island's airspace ceiling
		for id, v in Config.get("Vehicles") do
			if type(v) == "table" and v.class == "heli" then
				t.ok(v.ceiling + o.altitude > o.altitude + 100, id .. " can climb above the island")
			end
		end
		-- reach objectives on the island need you on it, not on the plain under it
		local spire = Pois.get("StormSpire") :: Vector3
		t.ok(Pois.inside(spire, spire + Vector3.new(4, 3, 4), 30), "on the island counts")
		t.ok(not Pois.inside(spire, Vector3.new(spire.X, 3, spire.Z), 30), "the plain under it does not")
	end)

	t.test(
		"the new regions build inside a part budget, the lab has hazard water, the island floats",
		function()
			local f = Instance.new("Folder")
			for id in NEW do
				local z = zones[id]
				local origin = Vector3.new(z.center[1], z.altitude or 0, z.center[2])
				local zone = (
					require(ServerStorage.WorldChunks:FindFirstChild("Zone" .. id) :: ModuleScript) :: any
				).build(f, origin)
				local n, water, lowest = 0, 0, math.huge
				for _, d in zone:GetDescendants() do
					if d:IsA("BasePart") then
						n += 1
						lowest = math.min(lowest, d.Position.Y)
						if d:HasTag("HazardWater") then
							water += 1
						end
					end
				end
				t.ok(n > 150 and n < 2600, id .. " parts " .. n)
				if id == "N" then
					t.ok(water > 0, "N has hazard water")
				end
				if id == "O" then
					t.ok(
						lowest > 250,
						"nothing of the island reaches the ground (lowest " .. math.floor(lowest) .. ")"
					)
					local up, down = 0, 0
					for _, d in f:GetDescendants() do
						if d:IsA("BasePart") then
							local idv = d:GetAttribute("InteractId")
							if idv == "SkyLiftUp" then
								up += 1
							elseif idv == "SkyLiftDown" then
								down += 1
							end
						end
					end
					t.ok(up == 1 and down == 1, "both lift consoles")
				end
			end
			f:Destroy()
		end
	)
end
