--!strict
-- Phase E24: a film for every world (chapter + victory), boss entrance / death scenes, story menu and guide text.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

return function(t)
	local story = Config.get("Story")
	local scenes = story.cutscenes
	local FX = {
		explosion = true,
		fire = true,
		smoke = true,
		sparks = true,
		flare = true,
		flash = true,
		lightning = true,
	}
	local ACTORS = { infected = true, soldier = true, survivor = true }

	local function checkShots(id: string)
		local def = scenes[id]
		t.ok(def ~= nil, "film " .. id)
		if not def then
			return
		end
		for i, s in def.shots do
			local where = id .. " shot " .. i
			if s.card then
				t.ok(Loc.has(s.card) and Loc.has(s.body), where .. " card text")
			elseif s.arrival then
				-- spliced region shots: the world must have a region with an arrival scene
				local found = false
				for zid, z in Config.get("Zones") do
					if z.world == def.world and scenes["arrive_" .. zid] then
						found = true
					end
				end
				t.ok(found, where .. " arrival shots")
			else
				t.ok(s.t and s.t > 0, where .. " length")
				if s.line and s.line ~= "@subject" then
					t.ok(Loc.has(s.line), s.line)
				end
				if s.caption then
					t.ok(Loc.has(s.caption), s.caption)
				end
				if s.title and s.title ~= "@subject" then
					t.ok(Loc.has(s.title), s.title)
				end
				for _, f in s.fx or {} do
					t.ok(FX[f.kind] == true, where .. " fx " .. tostring(f.kind))
				end
				for _, a in s.actors or {} do
					t.ok(ACTORS[a.kind] == true and a.n > 0, where .. " actors")
				end
			end
		end
	end

	t.test("every world has a chapter film and a victory film", function()
		for n = 1, 20 do
			checkShots("world_" .. n)
			checkShots("victory_" .. n)
			t.eq(scenes["world_" .. n].world, n, "chapter world")
		end
		checkShots("boss_down")
		checkShots("boss_reveal")
		t.ok(#story.film.looks == 20, "a film look per world")
	end)

	t.test("every world's final boss has an entrance line and a name", function()
		for _, w in Config.get("Ecosystems").worlds do
			t.ok(Config.get("Zombies")[w.boss] ~= nil, "boss " .. w.boss)
			t.ok(Loc.has("cs.boss." .. w.boss), "entrance line " .. w.boss)
		end
	end)

	t.test("story menu and guide text", function()
		for _, k in
			{
				"pause.open.Story",
				"story.hint",
				"story.film.chapter",
				"story.film.boss",
				"story.film.down",
				"story.film.victory",
				"story.err.fort",
				"story.err.unseen",
				"guide.next.mission",
				"guide.next.boss",
				"guide.next.trial",
				"film.down",
				"film.next.d",
				"film.end.d",
			}
		do
			t.ok(Loc.has(k), k)
		end
		t.ok(story.film.fade > 0 and story.film.actors.max <= 40, "film budget")
	end)
end
