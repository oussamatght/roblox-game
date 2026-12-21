--!strict
-- Phase E5: road network, parking lots, civilian vehicles, paint jobs, trunk rules.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Roads = require(Shared.Logic.Roads)
local Market = require(Shared.Logic.Market)
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

return function(t)
	local roads = Config.get("Roads")
	local zones = Config.get("Zones")
	local vehicles = Config.get("Vehicles")

	t.test("every region is reachable by road from Fort Sentinel", function()
		local reach = Roads.reachable(roads, "A")
		for id, z in zones do
			if z.altitude then
				-- E26: a sky region is reached by its sky lift (or by air), and has a landing pad instead
				t.ok(roads.entrances[id] ~= nil, "zone " .. id .. " landing pad")
			else
				t.ok(reach[id] == true, "zone " .. id .. " reachable")
			end
		end
	end)

	t.test("roads stay in the gaps between regions (except at their entrances)", function()
		for _, s in roads.segments do
			local len = math.abs(s.b[1] - s.a[1]) + math.abs(s.b[2] - s.a[2])
			local dx, dz = (s.b[1] - s.a[1]) / len, (s.b[2] - s.a[2]) / len
			for d = 0, len, 10 do
				local x, z = s.a[1] + dx * d, s.a[2] + dz * d
				local inside = Roads.inZone(zones, x, z)
				if inside then
					local e = roads.entrances[inside]
					t.ok(
						e and math.abs(x - e[1]) + math.abs(z - e[2]) <= 6,
						s.id .. " enters zone " .. inside .. " at " .. x .. "," .. z
					)
				end
			end
		end
	end)

	t.test("parking bays are off the road, outside regions and face the road", function()
		for _, lot in roads.lots do
			local bays = Roads.bays(lot)
			t.eq(#bays, lot.bays, lot.id)
			for _, b in bays do
				t.ok(not Roads.onRoad(roads, b.x, b.z, 1), lot.id .. " bay " .. b.index .. " off road")
				t.ok(Roads.inZone(zones, b.x, b.z) == nil, lot.id .. " bay outside regions")
				-- nose (local -Z rotated by yaw) points toward the road edge
				local noseZ = -math.cos(b.yaw)
				t.ok(
					Roads.onRoad(roads, b.x, b.z + noseZ * (lot.size[2] / 2 + 6), 0),
					lot.id .. " bay faces the road"
				)
			end
			t.ok(Roads.lotNear(roads, lot.pos[1], lot.pos[2], 1) == lot, lot.id .. " found by lotNear")
		end
		t.ok(Roads.lotNear(roads, 5000, 5000, 30) == nil, "nothing near the void")
	end)

	t.test("centre dashes skip junctions", function()
		local j = Roads.junctions(roads)
		t.ok(#j >= 10, "junction count " .. #j)
		for _, s in roads.segments do
			for _, p in Roads.dashes(roads, s, j) do
				for _, q in j do
					t.ok(
						math.abs(p[1] - q[1]) >= roads.width / 2 or math.abs(p[2] - q[2]) >= roads.width / 2,
						s.id .. " dash clear of junction"
					)
				end
			end
		end
	end)

	t.test("civilian vehicles: parking, trunk, unarmed, localized", function()
		for _, id in { "SEDAN", "PICKUP" } do
			local v = vehicles.vehicles[id]
			t.ok(v ~= nil, id)
			t.ok(v.parking == true and (v.trunk or 0) > 0, id .. " parking + trunk")
			t.ok(v.turret == nil and v.armor <= 0.1, id .. " is civilian")
			t.ok(Loc.has(v.nameKey), id .. " name key")
		end
		for _, p in vehicles.paints do
			t.ok(Loc.has(p.nameKey), "paint key " .. p.id)
		end
		for _, k in { "trunk.title", "parking.title", "paint.title", "garage.paint", "veh.trunk" } do
			t.ok(Loc.has(k), k)
		end
	end)

	t.test("trunk limits use the market storage rules", function()
		local fake =
			{ storage = { slots = vehicles.vehicles.SEDAN.trunk, stackMult = vehicles.trunk.stackMult } }
		local items = Config.get("Items")
		local trunk = {}
		t.ok((Market.canDeposit(fake, trunk, "MEDKIT", items.MEDKIT, 1, 1)))
		t.eq(select(2, Market.canDeposit(fake, trunk, "MEDKIT", items.MEDKIT, 0, 1)), "none")
		trunk.MEDKIT = items.MEDKIT.stack * vehicles.trunk.stackMult
		t.eq(select(2, Market.canDeposit(fake, trunk, "MEDKIT", items.MEDKIT, 1, 1)), "full")
	end)

	t.test("test fleet lists one vehicle of each kind with loc keys", function()
		local fleet = vehicles.testFleet
		t.ok(fleet ~= nil and #fleet.vehicles > 0, "fleet configured")
		local classes = {}
		for _, id in fleet.vehicles do
			local v = vehicles.vehicles[id]
			t.ok(v ~= nil, id)
			classes[v.class] = true
			t.ok(Loc.has("test.class." .. v.class), "class key " .. v.class)
		end
		for _, c in { "wheeled", "tracked", "heli", "plane" } do
			t.ok(classes[c] == true, "fleet has a " .. c)
		end
		t.ok(fleet.studioOnly == true, "free fleet is a Studio test tool, not on published servers (E34)")
		for _, k in { "test.title", "test.desc", "test.drive", "test.off" } do
			t.ok(Loc.has(k), k)
		end
	end)
end
