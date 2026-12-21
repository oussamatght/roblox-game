--!strict
-- Phase E23: strict 20-world campaign (order, completion, access, travel, per-world gear).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Shops = require(Shared.Logic.Shops)
local WP = require(Shared.Logic.WorldProgression)

return function(t)
	local camp, missions = Config.get("Campaign"), Config.get("Missions")
	local eco = Config.get("Ecosystems")

	-- world of each listed mission
	local worldOf: { [string]: number } = {}
	for n, w in camp.worlds do
		for _, id in w.required do
			worldOf[id] = n
		end
		for _, id in w.side do
			worldOf[id] = n
		end
	end

	t.test("every world's mission chain stays inside unlocked worlds and ends with its final boss", function()
		for n = 1, camp.finalWorld do -- E29: the game ends at world 18
			local w = camp.worlds[n]
			local boss = if n == camp.finalWorld then camp.finalBoss else eco.worlds[n].boss
			for _, id in w.required do
				t.ok(missions[id] ~= nil, "mission exists " .. id)
			end
			if #w.required > 0 then
				local last = missions[w.required[#w.required]]
				local bossFound = false
				for _, o in last.objectives do
					if o.kind == "boss" and o.boss == boss then
						bossFound = true
					end
				end
				t.ok(bossFound, "world " .. n .. " ends with " .. boss)
			end
		end
		-- no deadlock: a mission never requires a mission from a later world, levels follow world order
		for id, n in worldOf do
			local m = missions[id]
			if m.requires then
				local rn = worldOf[m.requires] or 0
				t.ok(rn <= n, id .. " (world " .. n .. ") requires " .. m.requires .. " (world " .. rn .. ")")
			end
			if n > 1 then
				t.ok(m.level >= camp.worlds[n].level, id .. " level " .. m.level .. " >= world " .. n)
			end
		end
		-- the first mission of world n > 1 needs the previous world's final-boss mission (when it has missions)
		for n = 2, camp.finalWorld do -- E26: worlds 12-14 have missions too, E28: 15-17, E29: 18
			local first = missions[camp.worlds[n].required[1]]
			local prev = camp.worlds[n - 1].required
			t.eq(first.requires, prev[#prev], "world " .. n .. " starts after world " .. (n - 1))
		end
	end)

	t.test(
		"every world brings new weapons or attachments; the shop sells them once the world is unlocked",
		function()
			local count: { [number]: number } = {}
			for id, w in Config.get("Weapons") do
				if type(w) == "table" and type(w.level) == "number" then
					local n = camp.weaponWorld[id]
					t.ok(n ~= nil and n >= 1 and n <= camp.finalWorld, "weapon world " .. id)
					count[n] = (count[n] or 0) + 1
				end
			end
			for n = 1, camp.finalWorld do
				t.ok((count[n] or 0) >= 1, "world " .. n .. " has new weapons (" .. tostring(count[n]) .. ")")
			end
			local profile = {
				level = 99,
				credits = 1e9,
				owned = { weapons = {} },
				unlocks = {},
				story = { worlds = { unlocked = { [1] = true, [2] = true }, completed = { [1] = true } } },
			}
			local offer = {
				id = "X",
				kind = "weapon",
				nameKey = "x",
				price = 1,
				currency = "credits",
				level = 1,
				tier = 1,
				world = 3,
			}
			t.eq(select(2, Shops.canBuy(offer :: any, profile, 9, nil)), "world", "world 3 gear is locked")
			offer.world = 2
			t.ok(Shops.canBuy(offer :: any, profile, 9, nil), "world 2 gear can be bought")
		end
	)

	t.test("completion is sequential and never skips a world", function()
		local s = WP.ensure(nil)
		t.ok(WP.isUnlocked(s, 1) and not WP.isUnlocked(s, 2), "start: only world 1")
		t.ok(not WP.complete(s, 2, 20), "cannot complete a locked world")
		t.ok(WP.complete(s, 1, 20), "complete world 1")
		t.ok(WP.isUnlocked(s, 2) and not WP.isUnlocked(s, 3), "world 2 open, 3 locked")
		t.ok(not WP.complete(s, 1, 20), "no double completion")
	end)

	t.test("travel, access and guidance tuning and text", function()
		t.ok(camp.travel.expandedAt == 1, "teleport from anywhere between unlocked worlds (E31)")
		t.ok(camp.access.checkEvery > 0 and camp.access.checkEvery <= 1, "access check interval")
		for _, k in { "main", "side", "boss", "safe" } do
			t.ok(camp.beams.colors[k] ~= nil, "beam colour " .. k)
		end
		for _, k in
			{
				"world.locked",
				"world.bossLocked",
				"world.completed",
				"world.warnLevel",
				"world.warnAmmo",
				"travel.err.point",
				"travel.err.locked",
				"shop.world",
				"mission.reason.world",
				"set.skyBeams",
			}
		do
			t.ok(Loc.has(k), k)
		end
		-- every region-holding world number maps to exactly one zone
		local seen: { [number]: string } = {}
		for id, z in Config.get("Zones") do
			if z.world and z.world > 0 then
				t.ok(seen[z.world] == nil, "one region per world " .. z.world)
				seen[z.world] = id
			end
		end
		for n = 1, camp.finalWorld do -- E26, E28, E29
			t.ok(seen[n] ~= nil, "world " .. n .. " has a region")
		end
	end)
end
