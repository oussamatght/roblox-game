--!strict
-- Phase E29: the campaign ends at world 18 (Config/Campaign.finalWorld), whose region S (the Umbra Site) holds Eclipse
-- and the final boss The Origin, and the last easter eggs.
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local MapData = require(Shared.Logic.MapData)
local Pois = require(Shared.Logic.Pois)
local WP = require(Shared.Logic.WorldProgression)

return function(t)
	local camp = Config.get("Campaign")

	t.test(
		"18 worlds: the catalogue stops at 18, world 18 ends with The Origin, nothing unlocks after it",
		function()
			t.eq(camp.finalWorld, 18, "final world")
			t.eq(camp.finalBoss, "TheOrigin", "final boss")
			local list = Config.get("WorldProgression").worlds
			t.eq(#list, 18, "catalogue length")
			t.eq(list[18].bossId, "TheOrigin", "world 18's boss door is The Origin")
			t.eq(list[18].status, "built", "world 18 has a region")
			local req = camp.worlds[18].required
			t.eq(#req, 3, "three missions")
			local last = Config.get("Missions")[req[3]]
			t.eq(last.objectives[#last.objectives].boss, "TheOrigin", "the last mission is The Origin")
			t.eq(Config.get("Missions")[req[2]].objectives[3].boss, "Eclipse", "Eclipse before it")
			t.eq(Config.get("Missions")[req[1]].requires, "sunken_king", "after world 17")
			local s = WP.ensure(nil)
			for n = 1, 17 do
				s.unlocked[n] = true
				s.completed[n] = true
			end
			s.unlocked[18] = true
			t.ok(WP.complete(s, 18, camp.finalWorld), "complete the final world")
			t.ok(not s.unlocked[19], "no world 19 after the last")
			for id, n in camp.weaponWorld do
				t.ok(n <= 18, id .. " sold by world 18")
			end
		end
	)

	t.test(
		"region S: inside the wall, its places, arenas, text, scene, loot and the last easter eggs",
		function()
			local z = Config.get("Zones").S
			local b = Config.get("Outskirts").border
			t.eq(z.world, 18, "S is world 18")
			t.ok(z.center[2] + z.size[2] / 2 < b.maxZ - 100, "inside the wall")
			for _, bd in Config.get("ZoneLayouts").S.buildings do
				t.ok(Loc.has(bd.locKey), bd.locKey)
				local p = Pois.get(bd.name)
				t.ok(p ~= nil and MapData.zoneAt(p.X, p.Z) == "S", bd.name .. " inside S")
			end
			t.ok(Loc.has("zone.S") and Loc.has("loc.S.d") and Loc.has("chapter.9"), "text")
			t.ok(Config.get("Story").cutscenes.arrive_S ~= nil, "arrival scene")
			t.ok(Config.get("LootTables").S ~= nil, "loot")
			t.ok(Config.get("Outposts").OutpostS ~= nil, "outpost")
			local inS = 0
			for _, sc in Config.get("Secrets").list do
				local p = Pois.get(sc.poi)
				if sc.world >= 18 then
					t.ok(p ~= nil and MapData.zoneAt(p.X, p.Z) == "S", sc.id .. " in the final world")
					inS += 1
				end
			end
			t.eq(inS, 3, "the eggs of worlds 18-20 wait in world 18")
			for _, sc in Config.get("Secrets").list do
				if sc.id == "crown" then
					t.eq(sc.poi, "OriginSpire", "the last egg (the crown) is in the Origin Spire")
				end
			end
		end
	)

	t.test("region S builds inside a part budget with both boss gates and the crater", function()
		local f = Instance.new("Folder")
		local z = Config.get("Zones").S
		local zone = (require(ServerStorage.WorldChunks:FindFirstChild("ZoneS") :: ModuleScript) :: any).build(
			f,
			Vector3.new(z.center[1], 0, z.center[2])
		)
		local n, ids, names = 0, {}, {}
		for _, d in zone:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
				names[d.Name] = true
				local iv = d:GetAttribute("InteractId")
				if iv then
					ids[iv] = true
				end
				t.ok(
					d.Material ~= Enum.Material.Glass or d.Transparency == 0,
					d.Name .. " no see-through Glass"
				)
			end
		end
		t.ok(n > 150 and n < 2600, "S parts " .. n)
		t.ok(ids.OriginGate and ids.EclipseChamber and ids.OutpostS, "boss gates and outpost")
		t.ok(
			names.CraterFloor and names.SpireBeam and names.Obelisk and names.Shard,
			"crater, beam, obelisks, shards"
		)
		f:Destroy()
	end)
end
