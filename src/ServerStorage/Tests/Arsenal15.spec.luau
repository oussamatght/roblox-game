--!strict
-- Phase E15: the 40-weapon arsenal (10 pistols / 10 snipers / 10 shotguns / 10 assault rifles), the Ashfall Quarry
-- world (Zone I) and its boss chain, the mission guide helpers and the tester command set.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ServerStorage = game:GetService("ServerStorage")
local Config = require(Shared.Config)
local MapData = require(Shared.Logic.MapData)
local Pois = require(Shared.Logic.Pois)
local Loc = require(Shared.Localization)

return function(t)
	t.test("arsenal: at least 10 pistols, snipers, shotguns and assault rifles, all named", function()
		local count: { [string]: number } = {}
		for id, w in Config.get("Weapons") do
			count[w.category] = (count[w.category] or 0) + 1
			t.ok(Loc.has(w.nameKey), "weapon name key " .. id)
		end
		for _, cat in { "pistol", "sniper", "shotgun", "assault" } do
			t.ok((count[cat] or 0) >= 10, cat .. " has 10+ weapons (" .. tostring(count[cat]) .. ")")
			t.ok(Loc.has("shop.wcat." .. cat), "shop chip " .. cat)
		end
	end)

	t.test("arsenal: every new weapon builds with fitted art and a valid finish", function()
		local MFW = require(ServerStorage.ModelFactory.Weapons) :: any
		for id, w in Config.get("Weapons") do
			if w.finish then
				t.ok(MFW.FINISH[w.finish] ~= nil, id .. " finish exists")
			end
			if w.category ~= "melee" then
				local m = MFW.build(id, w)
				t.ok(m ~= nil and m.PrimaryPart ~= nil, id .. " builds")
				if m then
					if w.finish then
						t.eq(m:GetAttribute("Finish"), w.finish, id .. " finish applied")
					end
					m:Destroy()
				end
			end
		end
	end)

	t.test("zone I: Ashfall Quarry is World 8, inside no other zone, reachable by road", function()
		local zones = Config.get("Zones")
		local I = zones.I
		t.ok(I ~= nil, "zone I exists")
		t.eq(I.world, 11, "world number (E20: the Quarry hosts world 11)")
		local worlds: { [number]: string } = {}
		for id, z in zones do
			t.ok(z.world ~= nil, id .. " has a world number")
			t.ok(worlds[z.world] == nil, "world number unique " .. id)
			worlds[z.world] = id
			t.ok(Loc.has(z.nameKey), "zone name " .. id)
			if id ~= "I" then
				local apart = math.abs(z.center[1] - I.center[1]) >= (z.size[1] + I.size[1]) / 2
					or math.abs(z.center[2] - I.center[2]) >= (z.size[2] + I.size[2]) / 2
				t.ok(apart, "zone I does not overlap " .. id)
			end
		end
		local e = Config.get("Roads").entrances.I
		t.ok(e ~= nil, "road entrance")
		t.eq(MapData.zoneAt(e[1], e[2] + 1), "I", "entrance at the zone edge")
		t.ok(ServerStorage.WorldChunks:FindFirstChild("ZoneI") ~= nil, "ZoneI builder")
	end)

	t.test("zone I: missions, boss arena and points of interest line up", function()
		local missions = Config.get("Missions")
		for _, id in { "quarry_foothold", "quarry_charges", "quarry_colossus" } do
			local m = missions[id]
			t.ok(m ~= nil, id .. " exists")
			if m then
				t.ok(Loc.has(m.nameKey) and Loc.has(m.descKey), id .. " text")
				for _, o in m.objectives do
					if o.poi then
						local p = Pois.get(o.poi)
						t.ok(p ~= nil, id .. " poi " .. o.poi)
						if p then
							t.eq(MapData.zoneAt(p.X, p.Z), "I", o.poi .. " inside zone I")
						end
					end
				end
			end
		end
		local boss = Config.get("Zombies").QuarryColossus
		t.ok(boss ~= nil and boss.tier == "boss", "boss config")
		t.ok(Loc.has("zombie.QuarryColossus") and Loc.has("zombie.QuarryColossus.d"), "boss text")
		t.ok(boss.rockfall ~= nil and boss.rockfall.radius > 0, "rockfall tuning")
		local Boss = require(game:GetService("ServerScriptService").Server.Services.BossService) :: any
		t.ok(Boss.PLANS.QuarryColossus ~= nil, "boss plan")
		local LootTables = Config.get("LootTables")
		t.ok(LootTables.I ~= nil, "zone loot table")
	end)

	t.test("mission guide: compass words and world labels", function()
		-- north = +Z, east = -X
		t.eq(MapData.dirKey(0, 0, 0, 100), "dir.N", "north")
		t.eq(MapData.dirKey(0, 0, -100, 0), "dir.E", "east")
		t.eq(MapData.dirKey(0, 0, 0, -100), "dir.S", "south")
		t.eq(MapData.dirKey(0, 0, 100, 0), "dir.W", "west")
		t.eq(MapData.dirKey(0, 0, -100, 100), "dir.NE", "north-east")
		for _, d in { "N", "NE", "E", "SE", "S", "SW", "W", "NW" } do
			t.ok(Loc.has("dir." .. d), "dir key " .. d)
		end
		t.eq(MapData.zoneAt(0, 0), "A", "fort is zone A")
		t.eq(MapData.zoneAt(900, 1600), "I", "quarry centre")
		t.ok(Loc.has("zone.world") and Loc.has("zone.hub") and Loc.has("guide.between"), "guide keys")
	end)

	t.test("tester commands: every alias maps to a real vehicle", function()
		local vehicles = Config.get("Vehicles").vehicles
		for _, id in
			{
				"SEDAN",
				"PICKUP",
				"SCOUT",
				"WOLFHOUND",
				"MULE",
				"BASTION",
				"COBRA",
				"TITAN",
				"KESTREL",
				"ALBATROSS",
				"HORNET_H",
				"GUARDIAN",
				"SPARROW",
				"ATLAS",
			}
		do
			t.ok(vehicles[id] ~= nil, "vehicle " .. id)
			t.ok(Loc.has("veh." .. id), "vehicle name " .. id)
		end
		for _, k in { "test.result", "test.unknown", "test.button", "test.help.chat" } do
			t.ok(Loc.has(k), "key " .. k)
		end
	end)

	t.test("tester chat lines parse into admin commands", function()
		local TC = require(Shared.Logic.TestCommands)
		local c, a, b = TC.parse("/tank")
		t.eq(c, "vehicle", "/tank command")
		t.eq(a, "tank", "/tank alias")
		c, a = TC.parse("/weapon KODIAK")
		t.eq(c, "weapon", "/weapon")
		t.eq(a, "KODIAK", "/weapon id")
		c, a, b = TC.parse("/zombies 10")
		t.eq(c, "spawn", "/zombies")
		t.eq(a, "Walker", "zombie kind")
		t.eq(b, "10", "zombie count")
		c, a = TC.parse("/GOTO  I")
		t.eq(c, "goto", "case-insensitive word, extra spaces")
		t.eq(a, "I", "goto zone")
		t.eq(TC.parse("hello there"), nil, "normal chat ignored")
		t.eq(TC.parse("/dance"), nil, "unknown word ignored")
		t.eq(TC.panelWord("/test"), "test", "panel word")
		t.eq(TC.panelWord("/tank"), nil, "not a panel word")
		local Admin = require(game:GetService("ServerScriptService").Server.Services.AdminService) :: any
		local commandsSeen = 0
		for word, spec in TC.WORDS do
			commandsSeen += 1
			t.ok(type(spec[1]) == "string", "word " .. word)
		end
		t.ok(commandsSeen >= 20 and Admin.chat ~= nil, "chat words and server hook")
	end)

	t.test("E15b full map: footprints, boss lairs, outposts and names", function()
		local fp = MapData.footprints()
		t.ok(#fp >= 60, "many building footprints (" .. #fp .. ")")
		for _, b in fp do
			t.ok(b.w > 0 and b.d > 0, "footprint size " .. b.locKey)
			t.ok(Loc.has(b.locKey), "footprint name " .. b.locKey)
		end
		local kinds: { [string]: number } = {}
		for _, m in MapData.extras() do
			kinds[m.kind] = (kinds[m.kind] or 0) + 1
			t.ok(Loc.has(m.locKey), "marker name " .. m.id)
		end
		t.ok((kinds.boss or 0) >= 7, "boss lairs on the map")
		t.ok((kinds.outpost or 0) >= 4, "outposts on the map")
		t.ok((kinds.parking or 0) >= 9, "parking lots on the map")
		t.eq(MapData.bossOf("I"), "QuarryColossus", "quarry boss")
		local icfg = Config.get("Interface").map
		for id in Config.get("Zones") do
			t.ok(icfg.zoneColors[id] ~= nil, "map colour for zone " .. id)
		end
		for _, k in icfg.kinds do
			t.ok(Loc.has("map.kind." .. k.id), "legend name " .. k.id)
		end
	end)
	t.test("E15b audio: every weapon and zombie has a full sound set, test ammo command", function()
		local audio = Config.get("Audio")
		for id in Config.get("Weapons") do
			local set = audio.weapons[id]
			for _, k in { "fire", "fireSuppressed", "reload", "empty", "equip" } do
				t.ok(set and type(set[k]) == "string", "weapon sound " .. id .. "." .. k)
			end
		end
		for id in Config.get("Zombies") do
			local set = audio.zombies[id]
			for _, k in { "idle", "alert", "attack", "hurt", "death" } do
				t.ok(set and type(set[k]) == "string", "zombie sound " .. id .. "." .. k)
			end
		end
		t.ok(type(audio.mix.engineVolume) == "number" and type(audio.mix.ui.default) == "number", "audio mix")
		t.eq(require(Shared.Logic.TestCommands).WORDS.ammo[1], "ammo", "ammo chat word")
		t.ok(Loc.has("test.ammo"), "ammo button text")
	end)
	t.test("E15b Signal:Wait resumes with the fired values (intro cutscene waits for the menu)", function()
		local Signal = require(Shared.Util.Signal)
		local sig = Signal.new()
		local got: any = nil
		task.spawn(function()
			got = sig:Wait()
		end)
		sig:Fire(42)
		task.wait()
		t.eq(got, 42, "Wait returns the fired value")
	end)
	t.test("E15b intro film: every shot has its text, the specimen hall shows real infected", function()
		local story = Config.get("Story")
		local intro = story.cutscenes.intro
		local cards, moves, showcase = 0, 0, 0
		for _, shot in intro.shots do
			t.ok(type(shot.t) == "number" and shot.t > 0, "shot length")
			if shot.card then
				cards += 1
				t.ok(Loc.has(shot.card) and Loc.has(shot.body), "card text " .. shot.card)
			elseif shot.showcase then
				showcase += 1
			else
				moves += 1
				t.ok(Loc.has(shot.line), "line " .. tostring(shot.line))
				t.ok(shot.zone == nil or Config.get("Zones")[shot.zone] ~= nil, "shot zone")
			end
		end
		t.ok(cards >= 6 and moves >= 7 and showcase == 1, "story cards, world tour, specimen hall")
		for _, id in story.showcase.types do
			local z = Config.get("Zombies")[id]
			t.ok(z ~= nil and Loc.has(z.nameKey .. ".d"), "specimen " .. id)
		end
		local d = Config.get("Interface").map.detail
		t.ok(#d.waterNames > 0 and d.maxTrees > 0, "map detail config")
		t.ok(Config.get("Controls").layouts.azerty.Map == "Semicolon", "AZERTY M key opens the map")
	end)
	t.test(
		"E15b vehicles: helicopters and the jet are armed, tanks have a hull gun, chase camera sits back",
		function()
			local vc = Config.get("Vehicles")
			local v = vc.vehicles
			for _, id in { "KESTREL", "HORNET_H", "SPARROW" } do
				local g = v[id].pilotGun
				t.ok(g ~= nil and g.damage > 0 and g.rpm > 0 and g.cone > 0 and g.mag > 0, id .. " pilot gun")
			end
			t.ok(v.HORNET_H.rockets ~= nil and v.SPARROW.rockets ~= nil, "gunship and jet carry rockets")
			for id, c in v do
				if type(c) == "table" and c.turret and c.turret.kind == "cannon" then
					t.ok(c.hullGun ~= nil and c.hullGun.cone >= 60, id .. " hull gun reaches close zombies")
					t.ok(c.pilotGun == nil, id .. " turret stays with driver or gunner")
				end
			end
			local cc = vc.chaseCam
			t.ok(cc.minDist >= 12 and cc.lookAhead > 0 and cc.aimReach >= 300, "chase camera config")
			for _, k in
				{
					"veh.pilot.gun",
					"veh.pilot.rocket",
					"veh.pilot.hull",
					"veh.help.pilotArmed",
					"veh.help.planeArmed",
					"veh.help.driverGun",
				}
			do
				t.ok(Loc.has(k), "vehicle text " .. k)
			end
			local Defs = require(Shared.Net.Defs.Vehicles) :: any
			local check = Defs.VehiclePilotFire.check
			t.ok(
				check("gun", Vector3.new(1, 2, 3)) and not check("nuke", Vector3.zero),
				"pilot fire remote checks kind"
			)
			t.ok(not check("gun", "x"), "pilot fire remote needs a point")
		end
	)
	t.test("E15b realism: ground dressing and lighting configs are complete", function()
		local env = Config.get("Environment")
		local d = env.dressing
		local function mat(name: string): boolean
			local ok, m = pcall(function()
				return (Enum.Material :: any)[name]
			end)
			return ok and m ~= nil
		end
		for kind, n in d.counts do
			t.ok(n >= 0 and d.surfaces[kind] ~= nil, "dressing kind " .. kind .. " has surfaces")
		end
		for name, st in d.styles do
			t.ok(#st.grass > 0 and #st.patch > 0 and mat(st.puddleMat), "style " .. name)
			for _, p in st.patch do
				t.ok(mat(p.mat), "patch material " .. p.mat)
			end
		end
		for _, m in d.softMats do
			t.ok(mat(m), "soft material " .. m)
		end
		for _, m in d.pavedMats do
			t.ok(mat(m), "paved material " .. m)
		end
		t.ok(d.layerStep * d.layers < d.puddleLift + 0.05, "flat layers stay thin")
		local look = env.look
		t.ok(look.environmentDiffuse >= 0 and look.clouds.cover > 0 and #look.sunColor == 3, "lighting look")
		t.ok(ServerStorage.WorldChunks:FindFirstChild("Dressing") ~= nil, "dressing builder present")
	end)
	t.test("E15b voices: every story radio line is voiced in en and fr, slices fit their sheets", function()
		local v = Config.get("Voices")
		t.ok(v.languages[v.fallback] ~= nil, "fallback language")
		for lang, l in v.languages do
			t.ok(#l.sheets > 0, lang .. " has sheets")
			for key, line in l.lines do
				t.ok(Loc.has(key), lang .. " voiced key exists " .. key)
				t.ok(
					l.sheets[line.sheet] ~= nil and line.dur > 0 and line.start >= 0,
					lang .. " slice " .. key
				)
				t.ok(line.start + line.dur <= 330, lang .. " slice inside sheet " .. key)
			end
		end
		local count = 0
		for _, m in Config.get("Story").radio do
			for _, which in { "start", "done" } do
				local r = m[which]
				if r then
					count += 1
					t.ok(
						v.languages.en.lines[r[2]] ~= nil and v.languages.fr.lines[r[2]] ~= nil,
						"voiced " .. r[2]
					)
				end
			end
		end
		t.ok(count >= 30, "story radio lines checked (" .. count .. ")")
		local Voice = require(Shared.UI.Voice)
		t.ok(type(Voice.say) == "function" and type(Voice.stop) == "function", "voice player")
	end)
end
