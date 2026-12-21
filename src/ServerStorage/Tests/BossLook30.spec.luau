--!strict
-- Phase E30a: every world boss has its own look (aura, entrance film with its own camera move and effects, tagline)
-- and every easter egg has a film; the last egg plays the finale.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

local FX = {
	smoke = true,
	flash = true,
	explosion = true,
	sparks = true,
	lightning = true,
	fire = true,
	flare = true,
	ring = true,
	beam = true,
	relic = true,
}

return function(t)
	local look = Config.get("BossLook")
	local story = Config.get("Story")
	local camp = Config.get("Campaign")

	t.test("every world's boss is a different creature with its own colour, film and tagline", function()
		local eco = Config.get("Ecosystems").worlds
		local seenBoss: { [string]: number } = {}
		local seenColor: { [string]: string } = {}
		for n = 1, camp.finalWorld do
			local id = eco[n].boss
			t.ok(seenBoss[id] == nil, "world " .. n .. " boss " .. id .. " is not reused")
			seenBoss[id] = n
			local own = look.looks[id]
			t.ok(own ~= nil, id .. " has a look")
			local key = table.concat(own.aura, ",")
			t.ok(seenColor[key] == nil, id .. " colour differs from " .. tostring(seenColor[key]))
			seenColor[key] = id
			t.ok(Loc.has("boss.tag." .. id) and Loc.has("zombie." .. id), id .. " text")
			t.ok(Config.get("Zombies")[id].art ~= nil, id .. " has its own body art")
			local film = story.bossFilms[id]
			t.ok(film ~= nil and story.cutscenes[film.reveal] ~= nil, id .. " entrance film")
		end
		t.eq(story.bossFilms.TheOrigin.reveal, "origin_reveal", "the final boss keeps its hand-made film")
	end)

	t.test("boss entrance films use their own camera style and known effects", function()
		local styles: { [string]: number } = {}
		for id, own in look.looks do
			local film = story.cutscenes["reveal_" .. id]
			if film then
				t.eq(#film.shots, 3, id .. " shots")
				t.eq(film.shots[1].body, "boss.tag." .. id, id .. " card")
				styles[own.style] = (styles[own.style] or 0) + 1
				for _, s in film.shots do
					for _, f in s.fx or {} do
						t.ok(FX[f.kind] == true, id .. " fx " .. f.kind)
					end
				end
			end
		end
		for _, s in { "charge", "orbit", "crane", "rise" } do
			t.ok((styles[s] or 0) >= 3, "style " .. s .. " used")
		end
	end)

	t.test(
		"every easter egg has a film; the crown plays the finale; all found plays the collector's film",
		function()
			local list = Config.get("Secrets").list
			for _, sc in list do
				local f = story.cutscenes["egg_" .. sc.id]
				t.ok(f ~= nil and #f.shots >= 2, "egg film " .. sc.id)
			end
			t.eq(story.eggFilms.final, "crown", "the last egg")
			local fin = story.cutscenes[story.eggFilms.finale]
			t.ok(fin ~= nil and #fin.shots >= 5, "finale")
			t.ok(story.cutscenes[story.eggFilms.all] ~= nil, "collector film")
			for _, id in { story.eggFilms.finale, story.eggFilms.all } do
				for _, s in story.cutscenes[id].shots do
					for _, k in { s.card, s.body, s.line, s.title } do
						if type(k) == "string" and k ~= "@subject" then
							t.ok(Loc.has(k), "text " .. k)
						end
					end
					for _, f in s.fx or {} do
						t.ok(FX[f.kind] == true, "fx " .. f.kind)
					end
				end
			end
			local last = story.cutscenes["victory_" .. camp.finalWorld].shots
			t.eq(last[#last].card, "film.end", "the last world's victory is the ending")
		end
	)
end
