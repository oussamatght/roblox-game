--!strict
-- Phase E25: every boss has its own weak points and a "how to beat it" hint, the final boss its own films and taunts,
-- and 20 easter eggs (one per world) sit at real points of interest.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Pois = require(Shared.Logic.Pois)

return function(t)
	local kit = Config.get("BossKit")

	t.test("every boss has a unique kit: weak points, effect and hint", function()
		local signatures: { [string]: string } = {}
		for id, z in Config.get("Zombies") do
			if z.tier == "boss" then
				local k = kit.kits[id]
				t.ok(k ~= nil, "kit for " .. id)
				if k then
					t.ok(#k.weak >= 1, id .. " weak points")
					t.ok(Loc.has(k.hint), k.hint)
					local parts = {}
					for _, w in k.weak do
						table.insert(parts, w.name .. ":" .. w.effect)
						t.ok(Loc.has("boss.effect." .. w.effect), "effect text " .. w.effect)
						-- a node must sit where a shot at the body can reach it (inside the hit capsule's reach)
						t.ok(
							math.abs(w.at[1]) <= 1.25 and math.abs(w.at[3]) <= 1.4,
							id .. " " .. w.name .. " reachable"
						)
					end
					local sig = table.concat(parts, ",")
					t.ok(
						signatures[sig] == nil,
						id .. " weak points differ from " .. tostring(signatures[sig])
					)
					signatures[sig] = id
				end
			end
		end
	end)

	t.test("the final boss: last world, shielded cores, own films and taunts", function()
		local eco = Config.get("Ecosystems").worlds
		t.eq(eco[20].boss, "TheOrigin", "final boss in the last world")
		local o = kit.kits.TheOrigin
		t.ok(o.shield and o.shield < 1 and #o.weak == 3, "three cores shield it")
		local films = Config.get("Story").bossFilms.TheOrigin
		for _, id in { films.reveal, films.down } do
			local def = Config.get("Story").cutscenes[id]
			t.ok(def ~= nil, "film " .. id)
			for _, s in def.shots do
				for _, k in { s.card, s.body, s.caption, s.line, s.title } do
					if type(k) == "string" and k ~= "@subject" then
						t.ok(Loc.has(k), k)
					end
				end
			end
		end
		for n = 1, o.phaseLines do
			t.ok(Loc.has("boss.phase.TheOrigin." .. n), "taunt " .. n)
		end
		local phases = Config.get("Zombies").TheOrigin.phases
		t.ok(#phases >= 5, "five phases")
	end)

	t.test("20 easter eggs, one per world, at real places, with their text", function()
		local list = Config.get("Secrets").list
		t.eq(#list, 20, "secrets")
		for _, s in list do
			t.ok(Pois.get(s.poi) ~= nil, s.id .. " place " .. s.poi)
			t.ok(Loc.has("secret." .. s.id) and Loc.has("secret." .. s.id .. ".d"), s.id .. " text")
		end
		t.ok(Config.get("Campaign").beams.colors.secret ~= nil, "purple beam colour")
		t.ok(Loc.has("secret.found") and Loc.has("secret.all"), "secret notices")
	end)

	t.test("a shot whose line passes through a node hits it, even a node inside the body", function()
		local WeakPoints = require(game:GetService("ServerScriptService").Server.Lib.WeakPoints)
		local node = Instance.new("Part")
		node.Position = Vector3.new(0, 10, 0)
		local st: any = {
			kit = { mult = 2, shield = 0.35 },
			nodes = { { name = "heart", part = node, hp = 100, radius = 1, effect = "stagger" } },
			scale = 1,
		}
		-- straight through the node from 30 studs away
		local info: any = { ray = { origin = Vector3.new(0, 10, -30), dir = Vector3.new(0, 0, 1) } }
		local dealt, broke = WeakPoints.filter(st, 10, info)
		t.eq(dealt, 20, "weak hit doubles")
		t.ok(info.weak == true and broke == nil, "marked weak, not broken yet")
		-- a miss well above it: the shield cuts the damage while a node stands
		local miss: any = { ray = { origin = Vector3.new(0, 20, -30), dir = Vector3.new(0, 0, 1) } }
		local d2 = WeakPoints.filter(st, 10, miss)
		t.ok(math.abs(d2 - 3.5) < 1e-6 and miss.weak == nil, "shielded miss")
		-- enough damage breaks it, then the shield is gone
		local _, broken = WeakPoints.filter(st, 100, info)
		t.ok(broken ~= nil and broken.name == "heart", "node broken")
		t.eq(WeakPoints.filter(st, 10, {}), 10, "no shield once every node is down")
		-- a node outside the body (a crown above the head) is still found along the shot's line
		local crown = Instance.new("Part")
		crown.Position = Vector3.new(0, 30, 0)
		local st2: any = {
			kit = { mult = 2 },
			nodes = { { name = "crown", part = crown, hp = 50, radius = 1, effect = "silence" } },
			scale = 1,
		}
		local entity = {
			alive = function()
				return true
			end,
		}
		WeakPoints.track(st2, { entity = entity })
		local e, dist = WeakPoints.rayHit(Vector3.new(0, 30, -20), Vector3.new(0, 0, 1), 100)
		t.ok(e == entity and math.abs(dist - 18.6) < 0.05, "crown found along the line")
		t.ok(
			WeakPoints.rayHit(Vector3.new(0, 40, -20), Vector3.new(0, 0, 1), 100) == nil,
			"line above misses"
		)
		WeakPoints.release(st2)
		t.ok(
			WeakPoints.rayHit(Vector3.new(0, 30, -20), Vector3.new(0, 0, 1), 100) == nil,
			"released boss not found"
		)
		node:Destroy()
		crown:Destroy()
	end)
end
