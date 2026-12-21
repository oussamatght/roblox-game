--!strict
-- Phase E6a: furniture layout, door bash, safe-house securing, shelter placement and config/loc coverage.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local S = require(Shared.Logic.Shelter)
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

return function(t)
	local cfg = Config.get("Shelter")
	local zones = Config.get("Zones")
	local opts = cfg.furnish

	t.test("furniture keeps the door lane, stairwell and markers clear", function()
		local reserved = { { 0, 0, 0 }, { 10, 5, 1 } }
		local list = S.furnish(60, 50, 2, cfg.interiors.office, reserved, opts)
		t.ok(#list > 0, "something placed")
		for _, p in list do
			t.ok(not S.blocked(60, 50, p.x, p.z), "not in a lane " .. p.x .. "," .. p.z)
			for _, r in reserved do
				if r[3] == p.floor then
					t.ok((r[1] - p.x) ^ 2 + (r[2] - p.z) ^ 2 >= opts.keepOut ^ 2, "clear of marker")
				end
			end
			t.ok(math.abs(p.x) <= 30 and math.abs(p.z) <= 25, "inside the walls")
		end
	end)

	t.test("furniture count is capped per floor and deterministic", function()
		local a = S.furnish(100, 90, 2, cfg.interiors.store, {}, opts)
		local b = S.furnish(100, 90, 2, cfg.interiors.store, {}, opts)
		t.eq(#a, #b)
		t.ok(#a <= opts.maxPerFloor * 2, "cap")
		local tiny = S.furnish(18, 14, 1, cfg.interiors.cabin, {}, opts)
		t.ok(#tiny <= 1, "a cabin stays sparse")
	end)

	t.test("pieces back onto the nearest wall", function()
		t.eq(S.wallYaw(40, 30, 0, -13), 0)
		t.eq(S.wallYaw(40, 30, 0, 13), math.pi)
		t.eq(S.wallYaw(40, 30, -18, 0), math.pi / 2)
		t.eq(S.wallYaw(40, 30, 18, 0), -math.pi / 2)
	end)

	t.test("doors break after enough bashing, and only zombies count", function()
		local hp = cfg.door.hp
		t.eq(S.bash(hp, 0, cfg.door.bashPerZombie, 1), hp)
		local one = S.bash(hp, 1, cfg.door.bashPerZombie, 1)
		t.ok(one < hp and one > 0, "one zombie needs several seconds")
		t.eq(S.bash(hp, 50, cfg.door.bashPerZombie, 1), 0)
	end)

	t.test("a safe house can't be secured with infected close by", function()
		t.ok(S.canSecure({}, 45))
		t.ok(S.canSecure({ 60, 90 }, 45))
		t.ok(not S.canSecure({ 60, 30 }, 45))
	end)

	t.test("safe houses and caches sit inside their region, away from buildings", function()
		local layouts = Config.get("ZoneLayouts")
		local greywood = Config.get("Greywood")
		local function clearOf(zone: string, x: number, z: number, margin: number)
			local list = {}
			if layouts[zone] then
				for _, b in layouts[zone].buildings do
					table.insert(list, { b.pos[1], b.pos[2], b.w, b.d })
				end
			elseif zone == "E" then
				for _, b in Config.get("Airfield").buildings do
					table.insert(list, { b.pos[1], b.pos[2], b.w, b.d })
				end
			elseif zone == "B" then
				local pitch = greywood.blockSize + greywood.road
				local total = greywood.blocks * pitch + greywood.road
				for _, b in greywood.buildings do
					local cx = -total / 2 + greywood.road + greywood.blockSize / 2 + (b.bx - 1) * pitch
					local cz = -total / 2 + greywood.road + greywood.blockSize / 2 + (b.bz - 1) * pitch
					table.insert(list, { cx, cz, b.w, b.d })
				end
			end
			for _, b in list do
				if S.inRect(b[1], b[2], b[3], b[4], x, z, margin) then
					return false
				end
			end
			return true
		end
		for _, sh in cfg.safehouses do
			local size = zones[sh.zone].size
			t.ok(
				math.abs(sh.pos[1]) + sh.w / 2 < size[1] / 2 and math.abs(sh.pos[2]) + sh.d / 2 < size[2] / 2,
				sh.id .. " in zone"
			)
			t.ok(
				clearOf(sh.zone, sh.pos[1], sh.pos[2], math.max(sh.w, sh.d) / 2 + 4),
				sh.id .. " clear of buildings"
			)
			t.ok(Loc.has(sh.locKey), sh.locKey)
		end
		for i, c in cfg.caches do
			local size = zones[c.zone].size
			t.ok(
				math.abs(c.pos[1]) < size[1] / 2 - 5 and math.abs(c.pos[2]) < size[2] / 2 - 5,
				"cache " .. i .. " in zone"
			)
			t.ok(clearOf(c.zone, c.pos[1], c.pos[2], 3), "cache " .. i .. " not inside a building")
		end
	end)

	t.test("cache tiers use real loot tables and every key is localized", function()
		local tables = Config.get("LootTables")
		local items = Config.get("Items")
		for id, tier in cfg.cacheTiers do
			t.ok(tables[tier.lootTable] ~= nil, id .. " loot table")
			for _, e in tables[tier.lootTable] do
				if e.kind == "item" then
					t.ok(items[e.id] ~= nil, "item " .. e.id)
				end
			end
			t.ok(Loc.has(tier.locKey), tier.locKey)
		end
		for _, k in
			{
				"door.name",
				"door.open",
				"door.close",
				"door.broken",
				"shelter.secure",
				"shelter.rest",
				"shelter.stash",
				"cache.open",
				"cache.empty",
				"cache.locked",
			}
		do
			t.ok(Loc.has(k), k)
		end
	end)
end
