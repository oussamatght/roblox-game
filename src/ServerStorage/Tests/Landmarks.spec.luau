--!strict
-- Phase E6b: landmark placement (no overlaps with buildings, roads, safe houses or each other), POI registration,
-- collectibles resolving to real POIs, and localization.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local S = require(Shared.Logic.Shelter)
local Roads = require(Shared.Logic.Roads)
local Pois = require(Shared.Logic.Pois)
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

return function(t)
	local cfg = Config.get("Landmarks")
	local zones = Config.get("Zones")

	-- world-space rectangles {x, z, w, d, label} of everything already placed in a zone
	local function occupied(zoneId: string): { { any } }
		local out = {}
		local c = zones[zoneId].center
		local layouts = Config.get("ZoneLayouts")
		if layouts[zoneId] then
			for _, b in layouts[zoneId].buildings do
				table.insert(out, { c[1] + b.pos[1], c[2] + b.pos[2], b.w, b.d, b.name })
			end
		elseif zoneId == "E" then
			for _, b in Config.get("Airfield").buildings do
				table.insert(out, { c[1] + b.pos[1], c[2] + b.pos[2], b.w, b.d, b.name })
			end
		elseif zoneId == "B" then
			local g = Config.get("Greywood")
			local pitch = g.blockSize + g.road
			local total = g.blocks * pitch + g.road
			for _, b in g.buildings do
				local x = c[1] - total / 2 + g.road + g.blockSize / 2 + (b.bx - 1) * pitch
				local z = c[2] - total / 2 + g.road + g.blockSize / 2 + (b.bz - 1) * pitch
				table.insert(out, { x, z, b.w, b.d, b.name })
			end
		end
		for _, sh in Config.get("Shelter").safehouses do
			if sh.zone == zoneId then
				local x, z = S.world(zones, sh.zone, sh.pos)
				table.insert(out, { x, z, sh.w, sh.d, sh.id })
			end
		end
		return out
	end

	local function overlap(a: { any }, b: { any }): boolean
		return math.abs(a[1] - b[1]) < (a[3] + b[3]) / 2 and math.abs(a[2] - b[2]) < (a[4] + b[4]) / 2
	end

	t.test("landmarks don't overlap buildings, safe houses or each other", function()
		local rects = {}
		for _, l in cfg.landmarks do
			local x, z = S.world(zones, l.zone, l.pos)
			local r = { x, z, l.size[1], l.size[2], l.id }
			for _, o in occupied(l.zone) do
				t.ok(not overlap(r, o), l.id .. " overlaps " .. tostring(o[5]))
			end
			for _, o in rects do
				t.ok(not overlap(r, o), l.id .. " overlaps " .. tostring(o[5]))
			end
			table.insert(rects, r)
		end
	end)

	t.test("landmarks stay off the highways", function()
		local roads = Config.get("Roads")
		for _, l in cfg.landmarks do
			local x, z = S.world(zones, l.zone, l.pos)
			for _, dx in { -0.5, 0, 0.5 } do
				for _, dz in { -0.5, 0, 0.5 } do
					local px, pz = x + dx * l.size[1], z + dz * l.size[2]
					t.ok(not Roads.onRoad(roads, px, pz, 2), l.id .. " sits on a road at " .. px .. "," .. pz)
				end
			end
		end
	end)

	t.test("landmarks are POIs and every collectible points at a real POI", function()
		for _, l in cfg.landmarks do
			t.ok(Pois.get(l.id) ~= nil, l.id .. " registered")
			t.ok(Loc.has(l.locKey), l.locKey)
		end
		for _, c in Config.get("Story").collectibles do
			t.ok(Pois.get(c.poi) ~= nil, c.id .. " -> " .. c.poi)
			t.ok(Loc.has(c.titleKey) and Loc.has(c.textKey), c.id .. " text")
		end
	end)

	t.test("landmark settings and lines are complete", function()
		local items = Config.get("Items")
		t.ok(items[cfg.camp.gift.item] ~= nil and items[cfg.camp.giftWater.item] ~= nil, "gift items exist")
		for i = 1, cfg.camp.barks do
			t.ok(Loc.has("camp.bark." .. i), "bark " .. i)
		end
		for _, k in
			{ "power.restore", "power.restored", "power.already", "camp.talk", "camp.gift", "npc.survivor" }
		do
			t.ok(Loc.has(k), k)
		end
		t.ok(Config.get("LootTables").scrapyard ~= nil, "scrapyard loot table")
		t.ok(cfg.port.open > 0 and cfg.port.open < 1, "port maze density")
	end)
end
