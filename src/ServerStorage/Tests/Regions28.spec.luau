--!strict
-- Phase E28: regions for worlds 15-17 (P Power Plant, Q Prison Complex, R Sunken City).
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local MapData = require(Shared.Logic.MapData)
local Ecosystem = require(Shared.Logic.Ecosystem)
local Pois = require(Shared.Logic.Pois)

local NEW = {
	P = { world = 15, boss = "TheDynamo", chain = { "plant_foothold", "plant_grid", "plant_dynamo" } },
	Q = { world = 16, boss = "WardenZero", chain = { "prison_foothold", "prison_riot", "prison_warden" } },
	R = { world = 17, boss = "AbyssalKing", chain = { "sunken_foothold", "sunken_pumps", "sunken_king" } },
}

return function(t)
	local zones, eco = Config.get("Zones"), Config.get("Ecosystems")

	t.test(
		"P, Q, R host worlds 15-17 inside the wall, overlap nothing, and the campaign runs through them",
		function()
			local b = Config.get("Outskirts").border
			local g = Config.get("Outskirts").ground
			for id, n in NEW do
				local z = zones[id]
				t.eq(z.world, n.world, id .. " world")
				t.eq(Ecosystem.worldOfZone(eco, id), n.world, id .. " ecosystem")
				t.ok(z.altitude == nil, id .. " on the ground")
				for other, o in zones do
					if other ~= id then
						local apart = math.abs(z.center[1] - o.center[1]) >= (z.size[1] + o.size[1]) / 2
							or math.abs(z.center[2] - o.center[2]) >= (z.size[2] + o.size[2]) / 2
						t.ok(apart, id .. " overlaps " .. other)
					end
				end
				t.ok(z.center[2] + z.size[2] / 2 < b.maxZ - 100, id .. " inside the wall")
				t.ok(math.abs(z.center[1]) + z.size[1] / 2 < b.maxX - 100, id .. " inside the side walls")
				local w = Config.get("Campaign").worlds[n.world]
				t.eq(#w.required, 3, "world " .. n.world .. " missions")
				t.eq(w.required[3], n.chain[3], "world " .. n.world .. " ends on its boss")
			end
			t.ok(g.maxZ >= b.maxZ + 600, "ground reaches past the northern mountains")
			-- E29: the middle of the sixth row hosts world 18, the final world
			t.eq(MapData.zoneAt(0, 4450), "S", "(0, 4450) is world 18")
			t.eq(
				Config.get("Missions").plant_foothold.requires,
				"sky_tyrant",
				"world 15 starts after world 14's boss"
			)
		end
	)

	t.test("each region has its chain, outpost, boss arena, text, scene, loot and its secret", function()
		local missions = Config.get("Missions")
		for id, n in NEW do
			t.eq(MapData.bossOf(id), n.boss, id .. " boss on the map")
			local op = Config.get("Outposts")["Outpost" .. id]
			t.ok(op ~= nil and missions[op.unlockedBy] ~= nil, id .. " outpost")
			t.ok(eco.worlds[n.world].boss == n.boss, n.boss .. " is world " .. n.world .. "'s boss")
			local layout = Config.get("ZoneLayouts")[id]
			for _, b in layout.buildings do
				t.ok(Loc.has(b.locKey), b.locKey)
				local p = Pois.get(b.name)
				t.ok(p ~= nil and MapData.zoneAt(p.X, p.Z) == id, b.name .. " inside " .. id)
			end
			t.ok(Loc.has("zone." .. id) and Loc.has("loc." .. id .. ".d"), id .. " text")
			t.ok(Loc.has("ach.zone_" .. id), id .. " achievement text")
			t.ok(Config.get("Story").cutscenes["arrive_" .. id] ~= nil, id .. " arrival scene")
			t.ok(Config.get("LootTables")[id] ~= nil, id .. " loot")
			for i, mid in n.chain do
				local m = missions[mid]
				t.ok(m ~= nil, mid .. " exists")
				if m then
					t.ok(Loc.has(m.nameKey) and Loc.has(m.descKey), mid .. " text")
					if i > 1 then
						t.eq(m.requires, n.chain[i - 1], mid .. " follows the chain")
					end
					for _, ob in m.objectives do
						if ob.poi then
							local p = Pois.get(ob.poi)
							t.ok(
								p ~= nil and MapData.zoneAt(p.X, p.Z) == id,
								mid .. " target " .. ob.poi .. " in " .. id
							)
						end
					end
				end
			end
		end
		t.ok(Loc.has("chapter.8"), "chapter 8 text")
		for _, s in Config.get("Secrets").list do
			if s.world >= 15 and s.world <= 17 then
				local p = Pois.get(s.poi)
				t.ok(
					p ~= nil and eco.worlds[s.world].zone == MapData.zoneAt(p.X, p.Z),
					s.id .. " in its world"
				)
			end
		end
	end)

	t.test("the new regions build inside a part budget with their landmarks and interacts", function()
		local f = Instance.new("Folder")
		local want = {
			P = { "DynamoCore", "GridBreakers", "OutpostP" },
			Q = { "CellLockdown", "SolitaryGate", "OutpostQ" },
			R = { "FloodPumps", "AbyssGate", "OutpostR" },
		}
		for id in NEW do
			local z = zones[id]
			local zone = (
				require(ServerStorage.WorldChunks:FindFirstChild("Zone" .. id) :: ModuleScript) :: any
			).build(f, Vector3.new(z.center[1], 0, z.center[2]))
			local n, names, ids = 0, {}, {}
			for _, d in zone:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
					names[d.Name] = true
					local iv = d:GetAttribute("InteractId")
					if iv then
						ids[iv] = true
					end
				end
			end
			t.ok(n > 150 and n < 2600, id .. " parts " .. n)
			for _, iv in want[id] do
				t.ok(ids[iv], id .. " interact " .. iv)
			end
			if id == "P" then
				t.ok(
					names.SteamVent and names.Arc and names.WarningLight,
					"plant: cooling towers, arcs, chimneys"
				)
			elseif id == "Q" then
				t.ok(names.PrisonWall and names.CageBar and names.RazorWire, "prison: wall, cages, wire")
			else
				local water = zone:FindFirstChild("FloodWater", true) :: BasePart?
				t.ok(water ~= nil, "sunken city: flood water")
				if water then
					t.ok(
						not water.CanCollide and not water.CanQuery,
						"the flood blocks nothing (wading, rays pass)"
					)
					t.ok(water.Material ~= Enum.Material.Glass, "no Glass (it hides see-through parts)")
				end
				t.ok(names.Lighthouse and names.Coral and names.Hull, "sunken city: lighthouse, coral, boats")
			end
		end
		f:Destroy()
	end)
end
