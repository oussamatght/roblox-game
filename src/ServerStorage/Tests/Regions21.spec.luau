--!strict
-- Phase E21: the fourth row of regions (J Military Bunker, K Nuclear Wasteland, L Underground Metro).
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local MapData = require(Shared.Logic.MapData)
local Ecosystem = require(Shared.Logic.Ecosystem)
local Pois = require(Shared.Logic.Pois)

local NEW = {
	J = { world = 8, boss = "GeneralIronclad" },
	K = { world = 9, boss = "Meltdown" },
	L = { world = 10, boss = "TunnelMaw" },
}

return function(t)
	local zones, eco = Config.get("Zones"), Config.get("Ecosystems")

	t.test("J, K, L host worlds 8-10, inside the wall and inside no other region", function()
		local b = Config.get("Outskirts").border
		for id, n in NEW do
			local z = zones[id]
			t.eq(z.world, n.world, id .. " world")
			t.eq(Ecosystem.worldOfZone(eco, id), n.world, id .. " ecosystem")
			t.ok(z.center[2] + z.size[2] / 2 < b.maxZ - 100, id .. " inside the wall")
			for other, o in zones do
				if other ~= id then
					local apart = math.abs(z.center[1] - o.center[1]) >= (z.size[1] + o.size[1]) / 2
						or math.abs(z.center[2] - o.center[2]) >= (z.size[2] + o.size[2]) / 2
					t.ok(apart, id .. " overlaps " .. other)
				end
			end
		end
		local ground = Config.get("Outskirts").ground
		t.ok(ground.maxZ >= b.maxZ + 600, "ground reaches past the northern mountains")
	end)

	t.test("each new region has its mission chain, outpost, boss arena and map marker", function()
		local missions = Config.get("Missions")
		for id, n in NEW do
			t.eq(MapData.bossOf(id), n.boss, id .. " boss on the map")
			local op = Config.get("Outposts")["Outpost" .. id]
			t.ok(op ~= nil and missions[op.unlockedBy] ~= nil, id .. " outpost")
			-- eco-boss plans are installed by BossService:Start (after the boot tests), so check the data they come from
			local zb = Config.get("Zombies")[n.boss]
			t.ok(zb ~= nil and zb.tier == "boss", n.boss .. " boss config")
			t.ok(eco.worlds[n.world].boss == n.boss, n.boss .. " is world " .. n.world .. "'s boss")
			local layout = Config.get("ZoneLayouts")[id]
			for _, b in layout.buildings do
				t.ok(Loc.has(b.locKey), b.locKey)
				local p = Pois.get(b.name)
				t.ok(p ~= nil and MapData.zoneAt(p.X, p.Z) == id, b.name .. " inside " .. id)
			end
			t.ok(Loc.has("zone." .. id) and Loc.has("loc." .. id .. ".d"), id .. " text")
			t.ok(Config.get("Story").cutscenes["arrive_" .. id] ~= nil, id .. " arrival scene")
			t.ok(Config.get("LootTables")[id] ~= nil, id .. " loot")
		end
		local chain = {
			"bunker_foothold",
			"bunker_codes",
			"bunker_general",
			"waste_foothold",
			"waste_coolant",
			"waste_meltdown",
			"metro_foothold",
			"metro_power",
			"metro_maw",
		}
		for _, mid in chain do
			local m = missions[mid]
			t.ok(m ~= nil, mid .. " exists")
			if m then
				t.ok(Loc.has(m.nameKey) and Loc.has(m.descKey), mid .. " text")
				t.ok(missions[m.requires] ~= nil, mid .. " requires " .. tostring(m.requires))
			end
		end
	end)

	t.test("the new regions build with hazards and stay inside a part budget", function()
		local f = Instance.new("Folder")
		for id in NEW do
			local c = zones[id].center
			local zone = (
				require(ServerStorage.WorldChunks:FindFirstChild("Zone" .. id) :: ModuleScript) :: any
			).build(f, Vector3.new(c[1], 0, c[2]))
			local n, water = 0, 0
			for _, d in zone:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
					if d:HasTag("HazardWater") then
						water += 1
					end
				end
			end
			t.ok(n > 150 and n < 2600, id .. " parts " .. n)
			if id ~= "J" then
				t.ok(water > 0, id .. " has hazard water")
			end
		end
		f:Destroy()
	end)
end
