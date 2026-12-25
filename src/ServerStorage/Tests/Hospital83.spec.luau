--!strict
-- Phase H8: chapter 2 (Config/Chapters/Hospital) and what every chapter after the first one needs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local L = require(Shared.Logic.Chapter)

return function(t)
	local cfg = Config.get("Chapters")

	t.test("campaign: every chapter names its films, person, boss gear and the way on", function()
		local cut = Config.get("Story").cutscenes
		for i, def in cfg.list do
			t.eq(def.n, i, def.id .. " number")
			t.ok(cut[def.film] ~= nil, def.id .. " opening")
			for _, k in { "boss", "person", "take", "leave" } do
				t.ok(cut[def.films[k]] ~= nil, def.id .. " film " .. k)
			end
			if def.next then
				t.eq(L.byId(cfg, def.next), cfg.list[i + 1], def.id .. " goes on")
			end
			t.ok(cfg.look[def.id] ~= nil, def.id .. " light")
			t.ok(Loc.has(def.person.name), def.id .. " person name")
			local kit = {}
			for _, row in (require(ServerStorage.Levels[def.id]) :: any).meshes do
				kit[row[2]] = true
			end
			local who = def.person
			t.ok(
				if who.piece
					then kit[who.piece]
					else ServerStorage.ArtLibrary.Folk:FindFirstChild(who.body) ~= nil,
				def.id .. " person"
			)
			for _, g in def.boss.gear do
				t.ok(kit[g[1]] ~= nil, "gear " .. g[1])
			end
			for _, u in def.use do
				t.ok(u.glow ~= true or kit["item_" .. u.id] ~= nil, "thing " .. u.id)
			end
			for _, k in { "name", "action", "wait" } do
				t.ok(Loc.has(def.boss.panel[k]), def.boss.kind .. " " .. k)
			end
			for _, k in
				{
					"ask",
					"ask.take",
					"ask.take.d",
					"ask.leave",
					"ask.leave.d",
					"say.take",
					"say.leave",
					"card",
					"card.d",
				}
			do
				t.ok(Loc.has("ch." .. def.id .. "." .. k), def.id .. " " .. k)
			end
			for _, who in def.voices do
				t.ok(Loc.has("ch.voice." .. who), "speaker " .. who)
			end
			for needs in def.doors do
				if needs ~= "end" and needs ~= "keycard" then
					t.ok(Loc.has("ch.door." .. needs), "why the door stays shut: " .. needs)
				end
			end
			local supply = 0
			for kind, n in def.boss.supply do
				t.ok(Config.get("Ammo")[kind] ~= nil, "boss supply " .. kind)
				supply += n
			end
			t.ok(supply > 0, def.id .. ": the boss room never leaves anybody without bullets")
			local found = false
			for _, u in def.use do
				found = found or u.id == def.gift.use
			end
			t.ok(found and Config.get("Ammo")[def.gift.ammo] ~= nil, def.id .. " weapon inside")
		end
	end)

	t.test("saves: a new chapter is on the card as soon as it is begun", function()
		local Saves = require(Shared.Logic.SaveSlots)
		local p = require(Shared.Logic.ProfileSchema).default()
		p.slot.created = true
		local one, two = L.new(), L.new()
		for _, g in cfg.list[1].goals do
			one.flags[g.flag] = true
		end
		p.story.chapters.Station, p.story.chapters.Hospital = one, two
		t.eq(Saves.preview(cfg, 1, p).chapter, "Station", "chapter 1 is finished")
		two.flags.register = true
		local v = Saves.preview(cfg, 1, p)
		t.eq(v.chapter, "Hospital", "chapter 2 is running")
		t.eq(v.step, 2, "at its second goal")
	end)

	t.test("campaign: later films have words and stay short", function()
		for _, films in require(Shared.Config.Chapters).later do
			local n = 0
			for id, film in films :: any do
				n += 1
				local total = 0
				for _, shot in film.shots do
					total += shot.t
					for _, k in { "line", "body", "card", "caption", "title" } do
						t.ok(shot[k] == nil or Loc.has(shot[k]), id .. " " .. k)
					end
				end
				t.ok(total >= 5 and total <= 40, id .. " length")
				t.ok(Config.get("Story").cutscenes[id] ~= nil, id .. " is known to the film player")
			end
			t.eq(n, 5, "five films")
		end
	end)

	t.test("hospital: rooms, marks and stairs of the level", function()
		local level, slopes = require(ServerStorage.Levels.Hospital) :: any, 0
		for name, m in level.marks do
			local p, inside = m[1], name == "Street"
			for _, r in level.rooms do
				local ok = true
				for k = 1, 3 do
					ok = ok and p[k] > r[1][k] - 1 and p[k] < r[2][k] + 1
				end
				inside = inside or ok
			end
			t.ok(inside, name .. " stands in a room")
		end
		for i, w in level.solids do
			t.ok(#w[1] == 3 and #w[2] == 3 and type(w[4]) == "number", "solid " .. i)
			if w[4] ~= 0 then
				slopes += 1
				t.ok(math.abs(w[4]) < 45, "a person can walk up")
			end
		end
		t.ok(slopes >= 1, "the ramp of the stairs is there")
	end)

	t.test("levels: narrow doors stand on whole studs, or the infected find no way through them", function()
		for _, def in cfg.list do
			for _, d in (require(ServerStorage.Levels[def.id]) :: any).doors do
				if d[4] < 6 then
					local along = if d[3] % 180 == 0 then d[2][1] else d[2][3]
					t.ok(math.abs(along - math.round(along)) < 0.01, def.id .. " " .. d[1] .. " at " .. along)
				end
			end
		end
	end)

	t.test("hospital: the way through, step by step", function()
		local def = L.byId(cfg, "Hospital")
		local s = L.new()
		local function use(id: string): string?
			for _, u in def.use do
				if u.id == id then
					return (L.blocked(u, s))
				end
			end
			return "missing"
		end
		t.eq((L.goal(def, s) :: any).id, "register", "first the register")
		t.ok(not L.door(def, "boiler", s) and not L.door(def, "power", s), "boiler room and stairs are shut")
		t.eq(use("boiler"), "need", "no wheel")
		s.flags.register = true
		t.ok(L.code(def, "2146") and not L.code(def, "2141"), "room 214, bed 6")
		s.flags.keycard = true
		t.ok(L.door(def, "boiler", s), "boiler room")
		s.flags.valve = true
		t.eq(use("boiler"), nil, "wheel on")
		s.flags.power = true
		t.ok(L.door(def, "power", s) and not L.door(def, "wardkey", s), "stairs, but not the ward")
		s.flags.tape = true
		t.ok(L.door(def, "wardkey", s) and not L.door(def, "matron", s), "the ward, but not the chapel")
		s.flags.warden = true
		t.ok(L.door(def, "matron", s) and not L.door(def, "release", s), "the chapel, but not the garage")
		s.flags.ines, s.flags.choice = true, true
		t.ok(L.door(def, "release", s) and not L.door(def, "end", s), "the garage")
		s.flags.out = true
		t.ok(L.done(def, s), "finished")
	end)

	t.test("hospital: the Matron cannot be hurt from any side while she is fed", function()
		local b = L.byId(cfg, "Hospital").boss
		local look = Vector3.new(0, 0, -1)
		for _, from in
			{ Vector3.new(0, 0, -9), Vector3.new(0, 0, 9), Vector3.new(9, 0, 0), Vector3.new(-6, 3, 6) }
		do
			t.eq(L.shield(b, look, from, false), b.shield, "fed")
			t.eq(L.shield(b, look, from, true), b.stunned, "cut off")
		end
		t.ok(#b.panels * b.stun >= 20, "three pumps give enough time")
		t.ok(b.recharge / #b.panels <= 10, "there is always a pump soon")
	end)
end
