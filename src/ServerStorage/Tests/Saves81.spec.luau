--!strict
-- Phase H3: five independent save slots (Logic/SaveSlots, Lib/ProfileStore) on a pretend DataStore.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local HttpService = game:GetService("HttpService")
local ProfileStore = require(game:GetService("ServerScriptService").Server.Lib.ProfileStore)
local Schema = require(Shared.Logic.ProfileSchema)
local Chapter = require(Shared.Logic.Chapter)
local S = require(Shared.Logic.SaveSlots)
local Config = require(Shared.Config)

-- like the real thing: only JSON survives, nil aborts the write
local function fakeStore()
	local s = { data = {} :: { [string]: string }, fail = 0, writes = 0 }
	function s.UpdateAsync(self, key, fn)
		if self.fail > 0 then
			self.fail -= 1
			error("no answer")
		end
		local old = self.data[key]
		local new = fn(old and HttpService:JSONDecode(old))
		if new ~= nil then
			self.data[key] = HttpService:JSONEncode(new)
			self.writes += 1
			return HttpService:JSONDecode(self.data[key])
		end
		return nil
	end
	return s
end

return function(t)
	local cfg, chapters = Config.get("SaveSlots"), Config.get("Chapters")
	local ME = 7
	local clock = 1000
	local function server(store, job)
		return ProfileStore.new(store :: any, {
			jobId = job,
			now = function()
				return clock
			end,
			wait = function() end,
			retries = 3,
			lockRetries = 2,
		})
	end

	t.test("saves: five slots, the first one is the save everybody already has", function()
		t.eq(cfg.slots, 5, "five")
		t.eq(S.key(ME, 1), "u_7", "old save")
		local keys = {}
		for i = 1, 5 do
			t.ok(S.valid(cfg, i) and not keys[S.key(ME, i)], "own key " .. i)
			keys[S.key(ME, i)] = true
		end
		t.ok(not keys[S.pointer(ME)], "the pointer is no slot")
		for _, bad in { 0, 6, 1.5, "1", -1 } :: { any } do
			t.ok(not S.valid(cfg, bad), "bad slot " .. tostring(bad))
		end
	end)

	t.test("saves: a story in every slot, saved, left and loaded again on another server", function()
		local store = fakeStore()
		for i = 1, 5 do
			local a = server(store, "A")
			local p = a:load(S.key(ME, i))
			p.slot.created, p.slot.difficulty = true, cfg.order[(i - 1) % 3 + 1]
			p.level, p.credits = i * 10, i * 1000
			p.owned.weapons.COYOTE = i % 2 == 0 or nil
			local st = Chapter.new()
			for g = 1, i do
				st.flags[chapters.list[1].goals[g].flag] = true
			end
			st.loot.L_cap, st.dead.H_bull1, st.safe = true, true, i > 2
			p.story.chapters.Station = st
			t.ok(a:save(S.key(ME, i), p, true), "saved " .. i)
		end
		for i = 5, 1, -1 do
			local b = server(store, "B" .. i)
			local p = b:load(S.key(ME, i))
			t.eq(p.level, i * 10, "level of slot " .. i)
			t.eq(p.credits, i * 1000, "credits of slot " .. i)
			t.eq(p.slot.difficulty, cfg.order[(i - 1) % 3 + 1], "difficulty of slot " .. i)
			t.eq(p.owned.weapons.COYOTE == true, i % 2 == 0, "weapons of slot " .. i)
			local st = Chapter.read(p.story.chapters.Station)
			t.eq(select(2, Chapter.goal(chapters.list[1], st)), i + 1, "story of slot " .. i)
			t.ok(st.loot.L_cap and st.dead.H_bull1 and st.safe == (i > 2), "things of slot " .. i)
			b:save(S.key(ME, i), p, true)
		end
	end)

	t.test("saves: looking at a slot changes nothing and takes no lock", function()
		local store = fakeStore()
		local a = server(store, "A")
		local p = a:load(S.key(ME, 2))
		p.slot.created, p.level = true, 12
		a:save(S.key(ME, 2), p, false) -- still being played on server A
		local writes, raw = store.writes, store.data[S.key(ME, 2)]
		local seen = server(store, "B"):peek(S.key(ME, 2))
		t.eq(seen.level, 12, "seen")
		t.eq(server(store, "B"):peek(S.key(ME, 3)), nil, "nothing there")
		t.eq(store.writes, writes, "nothing written")
		t.eq(store.data[S.key(ME, 2)], raw, "same record")
		store.fail = 99
		local none, why = server(store, "B"):peek(S.key(ME, 2))
		t.ok(none == nil and why == "datastore", "a failure is told, never shown as empty")
	end)

	t.test("saves: deleting one slot leaves the others, and never one that is being played", function()
		local store = fakeStore()
		for i = 1, 3 do
			local a = server(store, "A")
			local p = a:load(S.key(ME, i))
			p.slot.created, p.level = true, i
			a:save(S.key(ME, i), p, i ~= 3) -- slot 3 stays open on A
		end
		local b = server(store, "B")
		t.ok(b:erase(S.key(ME, 2)), "deleted")
		t.ok(not S.used(b:peek(S.key(ME, 2))), "empty now")
		t.eq(b:peek(S.key(ME, 1)).level, 1, "slot 1 untouched")
		local ok, why = b:erase(S.key(ME, 3))
		t.ok(not ok and why == "locked", "slot 3 is being played")
		t.eq(b:peek(S.key(ME, 3)).level, 3, "slot 3 untouched")
		t.eq(b:load(S.key(ME, 2)).level, 1, "a deleted slot starts fresh")
	end)

	t.test("saves: the slot played last is remembered", function()
		local store = fakeStore()
		local a = server(store, "A")
		t.eq(a:pointer(S.pointer(ME)), nil, "new player")
		t.eq(a:pointer(S.pointer(ME), 4), 4, "set")
		local w = store.writes
		t.eq(server(store, "B"):pointer(S.pointer(ME)), 4, "read elsewhere")
		a:pointer(S.pointer(ME), 4)
		t.eq(store.writes, w, "the same slot is not written again")
	end)

	t.test("saves: a used slot is never replaced without a yes; old saves count as used", function()
		t.ok(S.canCreate(cfg, 2, "Normal", false, false), "empty slot")
		t.eq(select(2, S.canCreate(cfg, 2, "Normal", true, false)), "used", "used slot")
		t.eq(select(2, S.canCreate(cfg, 2, "Normal", true, nil)), "used", "no answer is no yes")
		t.ok(S.canCreate(cfg, 2, "Hardcore", true, true), "with a yes")
		t.ok(
			not S.canCreate(cfg, 9, "Normal", false, false) and not S.canCreate(cfg, 1, "God", false, false),
			"nonsense"
		)
		t.ok(not S.used(nil) and not S.used(Schema.default()), "fresh")
		local old = Schema.default()
		old.slot, old.level = nil, 30
		t.ok(S.used(old), "a save from before the slots")
		t.ok(Schema.migrate(old).slot.created, "is marked when it is loaded")
		local blank = Schema.default()
		blank.slot = nil
		t.ok(not Schema.migrate(blank).slot.created, "an unused one is not")
	end)

	t.test("saves: the preview tells the truth", function()
		t.ok(S.preview(chapters, 3, nil).empty, "nothing")
		local p = Schema.default()
		p.slot.created, p.slot.time, p.slot.difficulty, p.slot.saved, p.level = true, 3725, "Hardcore", 99, 8
		local v = S.preview(chapters, 3, p)
		t.ok(
			not v.empty and v.slot == 3 and v.level == 8 and v.difficulty == "Hardcore" and v.saved == 99,
			"values"
		)
		t.eq(v.step, 1, "first goal")
		t.eq(S.clock(v.time or 0), "1:02", "time played")
		local st = Chapter.new()
		for _, g in chapters.list[1].goals do
			st.flags[g.flag] = true
		end
		p.story.chapters.Station = st
		t.eq(S.preview(chapters, 3, p).progress, 1, "finished")
	end)

	t.test("saves: difficulties are ordered", function()
		local d = cfg.difficulties
		t.ok(d.Assisted.damage < d.Normal.damage and d.Normal.damage < d.Hardcore.damage, "damage")
		t.ok(d.Assisted.loot > d.Normal.loot and d.Normal.loot > d.Hardcore.loot, "supplies")
		t.eq(d[cfg.default].damage, 1, "normal changes nothing")
		-- how many ordinary hits a new player survives: nobody dies at once
		local hit = Config.get("Zombies").Walker.damage * Config.get("Balance").ease.damage.zombie
		t.ok(100 / (hit * d.Assisted.damage) > 25, "assisted")
		t.ok(100 / (hit * d.Normal.damage) > 15, "normal")
		t.ok(100 / (hit * d.Hardcore.damage) > 8, "hardcore")
	end)
end
