--!strict
-- Phase E43: the underground regions under worlds 1 and 2 (Config/Underworld, Logic/Underworld).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local U = require(Shared.Logic.Underworld)
local Pois = require(Shared.Logic.Pois)
local MapData = require(Shared.Logic.MapData)

return function(t)
	local cfg = Config.get("Underworld")

	t.test("pilot: worlds 1 and 2 only, deep below their own region", function()
		local worlds = {}
		for _, r in cfg.regions do
			table.insert(worlds, r.world)
			t.eq(Config.get("Zones")[r.zone].world, r.world, r.id .. " sits under its world's region")
			-- deeper than the spawn ring (markers 55-170 studs from a player) plus a margin
			t.ok(r.depth >= 200, r.id .. " deep enough that surface players never pull spawns from below")
		end
		table.sort(worlds)
		t.eq(#worlds, 2)
		t.eq(worlds[1], 1)
		t.eq(worlds[2], 2)
	end)

	t.test("rooms fit inside the region and never overlap", function()
		for _, r in cfg.regions do
			local z = Config.get("Zones")[r.zone]
			local hx, hz = z.size[1] / 2, z.size[2] / 2
			for i, a in r.rooms do
				local ra = U.rect(r, a)
				t.ok(ra.x0 >= z.center[1] - hx and ra.x1 <= z.center[1] + hx, a.id .. " inside (x)")
				t.ok(ra.z0 >= z.center[2] - hz and ra.z1 <= z.center[2] + hz, a.id .. " inside (z)")
				for j = i + 1, #r.rooms do
					local b = r.rooms[j]
					t.ok(not U.overlap(ra, U.rect(r, b)), a.id .. " does not overlap " .. b.id)
				end
			end
		end
	end)

	t.test("every room is reachable through tunnels from every entrance", function()
		for _, r in cfg.regions do
			local links: { [string]: { string } } = {}
			for _, tn in r.tunnels do
				t.ok(U.room(r, tn.a) ~= nil and U.room(r, tn.b) ~= nil, tn.a .. "-" .. tn.b .. " rooms exist")
				t.ok(U.tunnel(r, tn) ~= nil, tn.a .. "-" .. tn.b .. " has a shape")
				links[tn.a] = links[tn.a] or {}
				links[tn.b] = links[tn.b] or {}
				table.insert(links[tn.a], tn.b)
				table.insert(links[tn.b], tn.a)
			end
			local seen = { [r.rooms[1].id] = true }
			local queue = { r.rooms[1].id }
			while #queue > 0 do
				local id = table.remove(queue) :: string
				for _, n in links[id] or {} do
					if not seen[n] then
						seen[n] = true
						table.insert(queue, n)
					end
				end
			end
			for _, room in r.rooms do
				t.ok(seen[room.id], room.id .. " connected")
			end
		end
	end)

	t.test("entrances: known places, rooms exist, at least one open and one secret per region", function()
		for _, r in cfg.regions do
			local open, hidden = 0, 0
			for _, e in r.entrances do
				t.ok(U.room(r, e.room) ~= nil, e.id .. " leads to a room")
				t.ok(U.entranceSpot(e, Pois.get) ~= nil, e.id .. " place " .. e.poi)
				if e.secret then
					hidden += 1
				else
					open += 1
				end
			end
			t.ok(open >= 1 and hidden >= 1, r.id .. " has open and secret ways in")
		end
	end)

	t.test(
		"rooms are mission places; the guide finds the way down; the map shows open entrances only",
		function()
			for _, r in cfg.regions do
				for _, room in r.rooms do
					local p = Pois.get(room.id)
					t.ok(p ~= nil and p.Y == -r.depth, room.id .. " is a point of interest at its depth")
					t.ok(U.wayDown(p :: Vector3, Pois.get) ~= nil, room.id .. " has a way down")
					local region = U.regionAt(p :: Vector3)
					t.eq(region and region.id, r.id)
				end
			end
			t.ok(U.wayDown(Vector3.new(0, 0, 650), Pois.get) == nil, "surface targets need no detour")
			local caves, secrets = 0, 0
			for _, m in MapData.extras() do
				if m.kind == "cave" then
					caves += 1
				end
			end
			for _, r in cfg.regions do
				for _, e in r.entrances do
					if e.secret then
						secrets += 1
					end
				end
			end
			t.ok(caves >= 2, "open entrances on the map")
			for _, m in MapData.extras() do
				for _, r in cfg.regions do
					for _, e in r.entrances do
						if e.secret then
							t.ok(m.id ~= "uw_" .. e.id, e.id .. " stays secret")
						end
					end
				end
			end
			t.ok(secrets >= 2)
		end
	)

	t.test("the expeditions use underground rooms and are side missions of worlds 1 and 2", function()
		local m = Config.get("Missions")
		local camp = Config.get("Campaign").worlds
		t.ok(table.find(camp[1].side, "og_expedition") ~= nil)
		t.ok(table.find(camp[2].side, "dm_expedition") ~= nil)
		for _, id in { "og_expedition", "dm_expedition" } do
			for _, o in m[id].objectives do
				if o.poi then
					t.ok(Pois.get(o.poi) ~= nil, id .. " " .. o.poi)
				end
			end
		end
	end)

	t.test("E43 text exists in every language", function()
		local keys =
			{ "uw.down", "uw.up", "uw.grate", "uw.inspect", "uw.entered", "uw.secretFound", "map.kind.cave" }
		for _, r in cfg.regions do
			table.insert(keys, r.nameKey)
			for _, room in r.rooms do
				table.insert(keys, room.locKey)
			end
		end
		for _, id in { "og_expedition", "dm_expedition" } do
			table.insert(keys, "m." .. id)
			table.insert(keys, "m." .. id .. ".d")
		end
		for _, key in keys do
			for _, lang in { "en", "ar", "fr" } do
				local tbl = require(Shared.Localization:FindFirstChild(lang) :: ModuleScript) :: any
				t.ok(tbl[key] ~= nil, key .. " in " .. lang)
			end
		end
	end)
end
