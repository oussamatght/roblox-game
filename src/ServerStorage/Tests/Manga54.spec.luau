--!strict
-- Phase E54: the manga films (Config/Manga, Logic/Manga) are complete, readable in three languages and reachable.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Manga = require(Shared.Logic.Manga)

return function(t)
	local cfg = Config.get("Manga")
	local story = Config.get("Story")

	t.test("manga: every film has pages, every panel a drawing, a text and a place on the page", function()
		local used: { [string]: boolean } = {}
		for film, f in cfg.films do
			t.ok(Config.get("Audio").ambience[f.music] ~= nil, film .. " music")
			t.ok(Loc.has("manga.t." .. film), film .. " title")
			t.ok(#f.pages > 0, film .. " pages")
			for _, id in f.pages do
				local page = cfg.pages[id]
				t.ok(page ~= nil and #page.panels > 0, id)
				for i, p in page.panels do
					local where = id .. " panel " .. i
					used[p.art] = true
					t.ok(string.match(cfg.art[p.art] or "", "^rbxassetid://%d+$") ~= nil, where .. " drawing")
					t.ok(Loc.has(p.line), where .. " line")
					t.ok(p.who == nil or Loc.has(p.who), where .. " speaker")
					t.ok(p.sfx == nil or Loc.has(p.sfx.key), where .. " sound word")
					if p.sound then
						t.eq(type(Manga.find(Config.get("Audio"), p.sound)), "string", where .. " sound")
					end
					local r = p.rect
					t.ok(
						r[1] >= 0 and r[2] >= 0 and r[1] + r[3] <= 1.001 and r[2] + r[4] <= 1.001,
						where .. " inside"
					)
					t.ok(p.bubble[1] >= 0 and p.bubble[1] + p.bubble[3] <= 1, where .. " bubble inside")
				end
			end
		end
		for art in cfg.art do
			t.ok(used[art] == true, "drawing used: " .. art)
		end
	end)

	t.test("manga: panels of a page never cover each other, in both reading directions", function()
		for id, page in cfg.pages do
			for _, rtl in { false, true } do
				for i = 1, #page.panels do
					for j = i + 1, #page.panels do
						local a = Manga.place(page.panels[i].rect, rtl)
						local b = Manga.place(page.panels[j].rect, rtl)
						local apart = a.x + a.w <= b.x + 1e-6
							or b.x + b.w <= a.x + 1e-6
							or a.y + a.h <= b.y + 1e-6
							or b.y + b.h <= a.y + 1e-6
						t.ok(apart, string.format("%s %d/%d", id, i, j))
					end
				end
			end
		end
	end)

	t.test("manga: panels arrive at their place and the camera never shows an empty border", function()
		for _, how in { "left", "right", "up", "pop" } do
			for _, rtl in { false, true } do
				local x, y, s = Manga.enter(cfg.look, how, 1, rtl)
				t.near(x, 0, 1e-6, how)
				t.near(y, 0, 1e-6, how)
				t.near(s, 1, 1e-6, how)
			end
		end
		t.ok(
			Manga.enter(cfg.look, "left", 0, false) < 0 and Manga.enter(cfg.look, "left", 0, true) > 0,
			"mirrored"
		)
		for id, page in cfg.pages do
			for _, p in page.panels do
				for a = 0, 1.2, 0.1 do
					t.ok(Manga.zoom(p, a) >= 1, id)
				end
				t.near(Manga.zoom(p, 1), math.max(1, p.zoom[2]), 1e-6, id .. " end of the move")
			end
		end
		local sx, sy = Manga.shake(cfg.look, 1, cfg.look.shakeTime)
		t.ok(sx == 0 and sy == 0, "the shake ends")
	end)

	t.test("manga: a drawing covers its whole panel and keeps the important point in view", function()
		for id, page in cfg.pages do
			for i, p in page.panels do
				local frame = cfg.look.aspect * p.rect[3] / p.rect[4]
				for a = 0, 1, 0.25 do
					local fx, fy = Manga.focus(p, a)
					local w, h, x, y = Manga.cover(cfg.look, frame, Manga.zoom(p, a), fx, fy)
					local where = id .. " panel " .. i
					t.ok(x - w / 2 <= 1e-6 and x + w / 2 >= 1 - 1e-6, where .. " covers sideways")
					t.ok(y - h / 2 <= 1e-6 and y + h / 2 >= 1 - 1e-6, where .. " covers up and down")
					t.near(w * frame / h, cfg.look.pictureAspect, 1e-6, where .. " not squashed")
					local sx, sy = x + (fx - 0.5) * w, y + (fy - 0.5) * h
					t.ok(sx > 0.02 and sx < 0.98 and sy > 0.02 and sy < 0.98, where .. " focus visible")
				end
			end
		end
	end)

	t.test("manga: a panel waits for its voice, and the player is protected for the whole film", function()
		local p = { t = 4 }
		t.eq(Manga.duration(cfg.look, p, nil, 10), 4, "short text")
		t.ok(Manga.duration(cfg.look, p, 9, 10) > 9, "long speech")
		t.ok(Manga.duration(cfg.look, p, nil, 200) > 10, "long text without a voice")
		for film in cfg.films do
			local def = story.cutscenes["manga_" .. film]
			t.ok(def ~= nil, "cutscene manga_" .. film)
			local sum = 0
			for _, s in def.shots do
				sum += s.t
			end
			t.near(sum, Manga.filmLength(cfg, film), 1e-6, film .. " length")
		end
	end)

	t.test("manga: every film can be reached in the game and in the menus", function()
		local reached: { [string]: boolean } = { [cfg.first] = true }
		for id, film in cfg.missions do
			t.ok(Config.get("Missions")[id] ~= nil, "mission " .. id)
			reached[film] = true
		end
		for choice, film in cfg.endings do
			t.ok(story.endingRewards[choice] ~= nil, "ending " .. choice)
			reached[film] = true
		end
		for world, film in cfg.victories do
			t.ok(story.cutscenes["victory_" .. world] ~= nil, "world " .. world)
			reached[film] = true
		end
		local listed = 0
		for _, film in cfg.order do
			t.ok(cfg.films[film] ~= nil and reached[film] == true, film)
			listed += 1
		end
		local n = 0
		for _ in cfg.films do
			n += 1
		end
		t.eq(listed, n, "all films are listed")
	end)

	t.test("people: every named person in the world has a full 3D body", function()
		local art = game:GetService("ServerStorage").ArtLibrary.Creatures
		local cfg54 = story.npcArt
		for id in story.npcs do
			t.ok(cfg54.bodies[id] ~= nil, id .. " has a body")
		end
		for id in Config.get("MissionRules").npcs do
			t.ok(cfg54.bodies[id] ~= nil, "escort " .. id .. " has a body")
		end
		local Npc = require(game:GetService("ServerStorage").ModelFactory.Npc)
		for id, key in cfg54.bodies do
			local model = art:FindFirstChild(key)
			t.ok(model ~= nil and type(model:GetAttribute("Height")) == "number", key)
			local m = Npc.build(workspace, CFrame.new(0, -900, 0), id, Color3.new(1, 1, 1))
			local body = m:FindFirstChild("Body") :: Model
			t.ok(body ~= nil and #body:GetChildren() == 6, id .. " six parts")
			local cf, size = body:GetBoundingBox()
			t.near(size.Y, cfg54.height, 0.6, id .. " height")
			t.near(cf.Position.Y - size.Y / 2, -900, 0.4, id .. " stands on the ground")
			for _, d in m:GetChildren() do
				if d:IsA("BasePart") then
					t.eq(d.Transparency, 1, id .. " box hidden")
				end
			end
			t.ok(#m:GetDescendants() < 60, id .. " part budget")
			m:Destroy()
		end
	end)

	t.test("people: everybody in the Fort stands on the ground in front of a door", function()
		local fort = Config.get("Fort").facilities
		for id, n in story.npcs do
			local found = false
			for _, f in fort do
				found = found or f.id == n.facility
			end
			t.ok(found, id .. " belongs to a building of the Fort")
		end
		t.ok(
			story.npcArt.beforeDoor >= 2 and math.abs(story.npcArt.besideDoor) >= 4,
			"the doorway stays free"
		)
	end)

	t.test("ready signal: a service that starts late still hears of the player, exactly once", function()
		local ReplaySignal = require(Shared.Util.ReplaySignal)
		local sig = ReplaySignal.new()
		local early, late, gone = {}, {}, {}
		sig:Connect(function(key, value)
			table.insert(early, key .. value)
		end)
		t.eq(sig:Fire("ann", 1), true, "first time")
		t.eq(sig:Fire("ann", 2), false, "only once per player")
		sig:Fire("bob", 3)
		sig:Connect(function(key, value)
			table.insert(late, key .. value)
		end)
		task.wait()
		t.eq(table.concat(early, " "), "ann1 bob3", "early listener")
		t.eq(table.concat(late, " "), "ann1 bob3", "late listener, in order")
		sig:Forget("ann")
		local conn = sig:Connect(function(key)
			table.insert(gone, key)
		end)
		conn:Disconnect()
		task.wait()
		t.eq(#gone, 0, "a listener that left is not called")
		t.eq(sig:Fire("ann", 4), true, "a player who rejoins is new again")
		t.eq(late[3], "ann4", "late listener hears new players")
	end)
end
