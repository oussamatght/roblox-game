--!strict
-- Phase E16 (owner brief: test end to end, more fun, more realism, more scenes and story, complete map):
-- countryside + quarantine wall + mountains (Config.Outskirts / WorldChunks.Outskirts), the Mayhem extras
-- (Config.Mayhem), world arrival and boss reveal scenes (Config.Story.cutscenes / cinematics), tiled ground.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ServerStorage = game:GetService("ServerStorage")
local Config = require(Shared.Config)
local MapData = require(Shared.Logic.MapData)
local Pois = require(Shared.Logic.Pois)
local Loc = require(Shared.Localization)

local function inZone(x: number, z: number, margin: number): string?
	for id, zc in Config.get("Zones") do
		if
			math.abs(x - zc.center[1]) <= zc.size[1] / 2 + margin
			and math.abs(z - zc.center[2]) <= zc.size[2] / 2 + margin
		then
			return id
		end
	end
	return nil
end

local function onRoad(x: number, z: number, margin: number): string?
	local roads = Config.get("Roads")
	local half = roads.width / 2 + margin
	for _, s in roads.segments do
		local x0, x1 = math.min(s.a[1], s.b[1]), math.max(s.a[1], s.b[1])
		local z0, z1 = math.min(s.a[2], s.b[2]), math.max(s.a[2], s.b[2])
		if x >= x0 - half and x <= x1 + half and z >= z0 - half and z <= z1 + half then
			return s.id
		end
	end
	return nil
end

return function(t)
	t.test(
		"E16 map: countryside sites sit between the regions, off the roads, inside the wall, named",
		function()
			local osk = Config.get("Outskirts")
			local b = osk.border
			for _, s in osk.sites do
				local x, z = s.pos[1], s.pos[2]
				t.ok(
					inZone(x, z, 10) == nil,
					s.id .. " outside every region (" .. tostring(inZone(x, z, 10)) .. ")"
				)
				t.ok(onRoad(x, z, 4) == nil, s.id .. " not on a road (" .. tostring(onRoad(x, z, 4)) .. ")")
				t.ok(
					x > b.minX and x < b.maxX and z > b.minZ and z < b.maxZ,
					s.id .. " inside the quarantine wall"
				)
				t.ok(Loc.has(s.locKey), s.id .. " name " .. s.locKey)
				t.ok(Pois.get(s.id) ~= nil, s.id .. " is a map place")
			end
			-- the wall is outside every region on the ground (E26: a sky region floats beyond it)
			for id, zc in Config.get("Zones") do
				if zc.altitude then
					continue
				end
				t.ok(
					zc.center[1] - zc.size[1] / 2 > b.minX and zc.center[1] + zc.size[1] / 2 < b.maxX,
					id .. " inside wall X"
				)
				t.ok(
					zc.center[2] - zc.size[2] / 2 > b.minZ and zc.center[2] + zc.size[2] / 2 < b.maxZ,
					id .. " inside wall Z"
				)
			end
			for _, k in
				{ "osk.wall", "osk.gate", "osk.sign.quarantine", "osk.barn", "osk.crypt", "osk.gas.canopy" }
			do
				t.ok(Loc.has(k), "name " .. k)
			end
		end
	)

	t.test("E16 map: the full map frames the whole country and draws its buildings", function()
		local minX, maxX, minZ, maxZ = Pois.bounds()
		local b = Config.get("Outskirts").border
		t.ok(
			minX <= b.minX and maxX >= b.maxX and minZ <= b.minZ and maxZ >= b.maxZ,
			"map bounds include the wall"
		)
		local keys: { [string]: boolean } = {}
		for _, f in MapData.footprints() do
			keys[f.locKey] = true
		end
		for _, k in { "osk.barn", "osk.farmhouse", "osk.cabin", "osk.gas.store", "osk.crypt", "osk.wall" } do
			t.ok(keys[k] == true, "footprint " .. k)
		end
	end)

	t.test("E16 map: ground tiles fit the 2048-stud part limit and cover the wall and mountains", function()
		local g = Config.get("Outskirts").ground
		local b = Config.get("Outskirts").border
		local nx = math.ceil((g.maxX - g.minX) / g.tile)
		local nz = math.ceil((g.maxZ - g.minZ) / g.tile)
		t.ok((g.maxX - g.minX) / nx <= 2048 and (g.maxZ - g.minZ) / nz <= 2048, "tile size <= 2048")
		local m = b.mountains
		local reach = math.sqrt((m.width[2] * 1.4) ^ 2 + m.width[2] ^ 2) / 2
		t.ok(g.maxX >= b.maxX + m.to + reach, "ground reaches the farthest mountain centre (east)")
		t.ok(g.minZ <= b.minZ - m.to - reach, "ground reaches the farthest mountain centre (south)")
	end)

	t.test(
		"E16 map: the countryside builds within budget, no mountain inside the wall, trees off roads",
		function()
			local O = require(ServerStorage.WorldChunks.Outskirts) :: any
			local root = Instance.new("Folder")
			local parts = O.build(root)
			t.ok(parts > 1000 and parts < 8000, "outskirts part count " .. parts)
			local b = Config.get("Outskirts").border
			local inside, trees, badTrees = 0, 0, 0
			for _, d in root:GetDescendants() do
				if d:IsA("Model") and d.Name == "Mountain" then
					local cf, size = d:GetBoundingBox()
					local hx = math.abs(cf.RightVector.X) * size.X / 2
						+ math.abs(cf.LookVector.X) * size.Z / 2
					local hz = math.abs(cf.RightVector.Z) * size.X / 2
						+ math.abs(cf.LookVector.Z) * size.Z / 2
					local p = cf.Position
					if
						p.X + hx > b.minX
						and p.X - hx < b.maxX
						and p.Z + hz > b.minZ
						and p.Z - hz < b.maxZ
					then
						inside += 1
					end
				elseif d:IsA("Model") and string.find(d.Name, "Tree", 1, true) and d.PrimaryPart then
					trees += 1
					local p = d:GetPivot().Position
					if onRoad(p.X, p.Z, 2) or inZone(p.X, p.Z, 2) then
						badTrees += 1
					end
				end
			end
			t.eq(inside, 0, "mountains reaching inside the wall")
			t.ok(trees > 500, "forest trees " .. trees)
			t.eq(badTrees, 0, "trees on a road or inside a region")
			root:Destroy()
		end
	)

	t.test("E16 fun: Mayhem config is complete and every callout is localized", function()
		local mc = Config.get("Mayhem")
		local total = 0
		for id, k in mc.drops.kinds do
			t.ok(k.weight > 0, id .. " weight")
			total += k.weight
			t.ok(Loc.has(k.key) and Loc.has(k.key .. ".d"), id .. " name + description")
			t.eq(#k.color, 3, id .. " colour")
		end
		t.ok(total > 0 and mc.drops.chance > 0 and mc.drops.chance < 0.5, "drop chance sane")
		local last = 0
		for _, tier in mc.streaks.tiers do
			t.ok(tier.n > last, "streak tiers ascend")
			last = tier.n
			t.ok(Loc.has(tier.key), tier.key)
		end
		for i = 2, #mc.multi.keys do
			t.ok(Loc.has(mc.multi.keys[i]), mc.multi.keys[i])
		end
		t.ok(Config.get("Zombies")[mc.golden.type] ~= nil, "golden runner type exists")
		for _, k in
			{
				"mh.golden",
				"mh.golden.d",
				"mh.golden.escaped",
				"mh.golden.caught",
				"mh.bounty.left",
				"mh.shout",
			}
		do
			t.ok(Loc.has(k), k)
		end
		t.ok(mc.barrels.playerDamage < 100, "a barrel does not one-shot a full-health player")
		t.ok(mc.corpse.seconds >= 4, "bodies stay at least as long as before")
		t.ok(
			Config.get("Balance").fireJitterSlack > 0 and Config.get("Balance").fireJitterSlack < 1,
			"fire slack"
		)
	end)

	t.test("E16 story: every world has an arrival scene, every boss a reveal line", function()
		local story = Config.get("Story")
		for id, z in Config.get("Zones") do
			if (z.world or 0) > 0 then
				local cs = story.cutscenes["arrive_" .. id]
				t.ok(cs ~= nil, "arrival scene for " .. id)
				if cs then
					for i, s in cs.shots do
						t.ok(Config.get("Zones")[s.zone] ~= nil, id .. " shot " .. i .. " zone")
						t.ok(Loc.has(s.line), s.line)
						if s.title then
							t.ok(Loc.has(s.title), s.title)
						end
					end
				end
			end
		end
		t.ok(story.cutscenes.boss_reveal ~= nil, "boss reveal scene")
		t.ok(Loc.has("cs.boss.caption"), "boss caption")
		for id, z in Config.get("Zombies") do
			if z.tier == "boss" then
				t.ok(Loc.has("cs.boss." .. id), "reveal line for " .. id)
			end
		end
		local c = story.cinematics
		t.ok(c.calmRadius > 0 and c.bossRadius > 0 and c.checkEvery > 0, "cinematic timing")
	end)
end
