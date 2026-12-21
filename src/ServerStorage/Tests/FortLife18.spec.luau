--!strict
-- Phase E18: the living Fort. A* pathfinding (Logic/GridPath), routine rules and poses (Logic/FortLife) and the
-- resident config (Config/FortLife). The residents themselves are client-only and checked in a Studio playtest.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local GridPath = require(Shared.Logic.GridPath)
local Life = require(Shared.Logic.FortLife)
local Loc = require(Shared.Localization)

return function(t)
	t.test(
		"E18 pathfinding: A* goes around walls, never cuts corners, and smooths to straight lines",
		function()
			-- 10x10 with a wall at x = 5 from y = 1..8 (gap at y = 9..10)
			local g = GridPath.new(10, 10)
			for y = 1, 8 do
				g.blocked[GridPath.index(g, 5, y)] = true
			end
			local path = GridPath.find(g, 2, 2, 8, 2)
			t.ok(path ~= nil, "route exists")
			local p = path :: { { number } }
			t.eq(p[1][1], 2, "starts at start")
			t.eq(p[#p][1], 8, "ends at goal")
			local maxY = 0
			for i, c in p do
				t.ok(GridPath.free(g, c[1], c[2]), "on free cells")
				maxY = math.max(maxY, c[2])
				if i > 1 then
					local a = p[i - 1]
					local dx, dy = c[1] - a[1], c[2] - a[2]
					t.ok(math.abs(dx) <= 1 and math.abs(dy) <= 1, "neighbouring steps")
					if dx ~= 0 and dy ~= 0 then
						t.ok(
							GridPath.free(g, a[1] + dx, a[2]) and GridPath.free(g, a[1], a[2] + dy),
							"no corner cutting"
						)
					end
				end
			end
			t.ok(maxY >= 9, "goes through the gap")
			local s = GridPath.smooth(g, p)
			t.ok(#s < #p and #s >= 3, "smoothed (" .. #s .. " of " .. #p .. ")")
			for i = 2, #s do
				t.ok(
					GridPath.lineFree(g, s[i - 1][1], s[i - 1][2], s[i][1], s[i][2]),
					"smoothed legs stay free"
				)
			end
			-- sealed: no route
			g.blocked[GridPath.index(g, 5, 9)] = true
			g.blocked[GridPath.index(g, 5, 10)] = true
			t.eq(GridPath.find(g, 2, 2, 8, 2), nil, "no route through a sealed wall")
			local nx, ny = GridPath.nearestFree(g, 5, 5, 2)
			t.ok(nx ~= nil and ny ~= nil and GridPath.free(g, nx :: number, ny :: number), "snaps off a wall")
			t.eq(math.abs((nx :: number) - 5), 1, "to the closest free cell")
		end
	)

	t.test("E18 routines: day / night / siege selection and poses", function()
		local cfg = Config.get("FortLife")
		t.eq(Life.mode(12, nil, cfg.day), "day", "noon")
		t.eq(Life.mode(23, nil, cfg.day), "night", "late")
		t.eq(Life.mode(3, "", cfg.day), "night", "no siege")
		t.eq(Life.mode(12, "wave", cfg.day), "siege", "siege wins")
		t.eq(Life.mode(12, "warn", cfg.day), "siege", "warning counts")
		for act in Life.ACTS do
			local p = Life.pose(act, 1.3, 0.7, false)
			for k, v in p :: any do
				t.ok(type(v) == "number" and v == v, act .. "." .. k .. " is a number")
			end
		end
		local w1 = Life.pose("walk", 0, math.pi / 2)
		t.ok(w1.legL > 0 and w1.legR < 0, "walking legs swing opposite")
		t.ok(Life.pose("run", 0, math.pi / 2).legL > w1.legL, "running strides further")
		t.ok(Life.pose("walk", 0, math.pi / 2, true).armL > 60, "carrying holds the arms forward")
		t.ok(Life.pose("sit", 0, 0).drop > Life.pose("kneel", 0, 0).drop, "sitting is lower than kneeling")
		t.eq(Life.pose("lie", 0, 0).pitch, 90, "lying down")
		t.eq(
			Life.pick({ "a", "b", "c" }, 5, 2),
			Life.pick({ "a", "b", "c" }, 5, 2),
			"seeded picks are stable"
		)
	end)

	t.test("E18 residents: every routine uses known spots and acts, and every line is localized", function()
		local cfg = Config.get("FortLife")
		local half = cfg.grid.half
		for name, s in cfg.spots do
			t.ok(math.abs(s.x) < half and math.abs(s.z) < half, "spot inside the Fort " .. name)
		end
		local ids = {}
		local roles = {}
		for _, r in cfg.residents do
			t.ok(not ids[r.id], "unique id " .. r.id)
			ids[r.id] = true
			roles[r.role] = (roles[r.role] or 0) + 1
			t.ok(cfg.looks[r.role] ~= nil, r.id .. " has a look")
			t.ok(cfg.barks[r.role] ~= nil, r.id .. " has lines")
			for _, m in { "day", "night", "siege" } do
				local routine = Life.routine(r, m)
				if routine == "wander" then
					t.ok(m == "day", r.id .. " wanders by day only")
				else
					t.ok(type(routine) == "table" and #routine > 0, r.id .. " " .. m .. " routine")
					for _, step in routine do
						t.ok(cfg.spots[step.spot] ~= nil, r.id .. " spot " .. tostring(step.spot))
						t.ok(Life.ACTS[step.act] == true, r.id .. " act " .. tostring(step.act))
						t.ok(step.dur > 0, r.id .. " duration")
					end
				end
			end
		end
		for _, role in { "guard", "patrol", "mechanic", "medic", "cook", "runner", "refugee" } do
			t.ok((roles[role] or 0) > 0, "Fort has a " .. role)
		end
		t.ok(#cfg.residents <= 30, "resident budget")
		for _, s in cfg.wander.spots do
			t.ok(cfg.spots[s] ~= nil, "wander spot " .. s)
		end
		for _, a in cfg.wander.acts do
			t.ok(Life.ACTS[a] == true, "wander act " .. a)
		end
		for group, keys in cfg.barks do
			for _, k in keys do
				t.ok(Loc.has(k), group .. " line " .. k)
			end
		end
	end)
end
