--!strict
-- Phase E69: parachute, zip line and gate race in every frontier (Config/Thrills).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local L = require(Shared.Logic.Thrills)
local Frontiers = require(Shared.Logic.Frontiers)
local Schema = require(Shared.Logic.ProfileSchema)
local Factory = require(ServerStorage.ModelFactory.Thrills)

return function(t)
	local cfg = Config.get("Thrills")
	local fr = Config.get("Frontiers")
	local village = Config.get("Ruins").radius

	t.test("parachute: opens only high up and falling, the balloon is high enough", function()
		local c = cfg.chute
		t.ok(L.opens(c, 80, 60), "from the balloon")
		t.ok(not L.opens(c, 10, 60), "not from a roof")
		t.ok(not L.opens(c, 80, 5), "not while flying level")
		t.ok(Config.get("Adventures").balloon.height > c.minHeight * 2, "room under the balloon")
		t.ok(c.sink < c.minFall, "slower than falling")
	end)

	t.test("target: better rings pay more and it can be reached from the balloon", function()
		local c = cfg.target
		t.eq(L.ring(c, 0), 1, "middle")
		t.eq(L.ring(c, c.rings[2].r), 2, "second")
		t.eq(L.ring(c, 60), nil, "beside")
		for i = 2, #c.rings do
			t.ok(
				c.rings[i].r > c.rings[i - 1].r and c.rings[i].credits < c.rings[i - 1].credits,
				"ring " .. i
			)
		end
		local b = Config.get("Adventures").balloon
		local away = b.radius - math.sqrt(c.spot[1] ^ 2 + c.spot[2] ^ 2)
		t.ok(away < b.height / cfg.chute.sink * cfg.chute.glide, "within gliding distance")
		t.ok(c.drop < b.height, "a jump from the balloon counts")
	end)

	t.test("zip line: starts on the tower, ends at the ground, never jumps, clears the giant", function()
		local c = cfg.zip
		local a, b = L.zipEnds(c)
		local total = L.zipTime(c)
		t.near((L.zipAt(c, 0) - a).Magnitude, 0, 1e-6)
		t.near((L.zipAt(c, total) - b).Magnitude, 0, 0.01)
		t.ok(a.Y > b.Y + 20 and total > 3 and total < 12, "downhill, a short ride")
		local last = a
		local widest = 0
		for _, s in fr.sites do
			widest = math.max(widest, s.size)
		end
		for i = 1, 100 do
			local p = L.zipAt(c, total * i / 100)
			t.ok((p - last).Magnitude <= c.speed * total / 100 + 0.01, "smooth")
			t.ok(Vector2.new(p.X, p.Z).Magnitude > widest * 0.72, "past the giant")
			last = p
		end
	end)

	t.test("race: the same ten open gates in every land, medals follow the clock", function()
		local c = cfg.rally
		local gates = L.gates(c, fr, village)
		t.eq(#gates, c.gates, "all gates find a place")
		for i, g in gates do
			t.ok(Frontiers.free(fr, g.X, g.Y, 4, village), "gate " .. i .. " stands free")
			local q = gates[i % #gates + 1]
			t.ok((q - g).Magnitude > c.radius * 2, "gate " .. i .. " is a way from the next")
		end
		local n = L.length(gates)
		t.ok(n > 600 and n < 1600, "length " .. math.floor(n))
		for _, wheels in { false, true } do
			for _, medal in { "gold", "silver", "bronze" } do
				t.eq(L.medal(c, n, L.limit(c, n, medal, wheels) - 0.1, wheels), medal, medal)
			end
			t.ok(L.limit(c, n, "bronze", wheels) < c.longest, "time enough")
		end
		t.eq(L.medal(c, n, 9999, false), "done", "slow")
		t.ok(L.passes(Vector2.new(0, 0), Vector2.new(-50, 3), Vector2.new(50, 3), 12), "a fast car is seen")
		t.ok(
			not L.passes(Vector2.new(0, 0), Vector2.new(-50, 30), Vector2.new(50, 30), 12),
			"beside the gate"
		)
	end)

	t.test("race: a better medal pays in full, the same one a share", function()
		local c = cfg.rally
		local full = L.pay(c, 1, "gold", nil)
		t.eq(full, c.pay.gold, "first")
		t.eq(L.pay(c, 1, "gold", "silver"), full, "better")
		t.eq(L.pay(c, 1, "gold", "gold"), math.floor(full * c.again), "again")
		t.ok(L.pay(c, 18, "bronze", nil) > L.pay(c, 1, "bronze", nil), "later worlds pay more")
	end)

	t.test("thrills: places are kept open, texts exist, old saves load, models stay small", function()
		local function open(p: { number }, name: string)
			local found = false
			for _, q in fr.spots.free do
				found = found or (q[1] == p[1] and q[2] == p[2])
			end
			t.ok(found, name .. " is in Frontiers.spots.free")
		end
		open(cfg.zip.tower, "tower")
		open(cfg.zip.finish, "end of the line")
		open(cfg.target.spot, "target")
		open(cfg.rally.board, "board")
		for _, k in L.MEDALS do
			t.ok(Loc.has("thrill.medal." .. k), k)
		end
		local old = Schema.default()
		old.story.runs = nil :: any
		t.ok(Schema.migrate(old).story.runs ~= nil, "old save")
		local tint = Color3.new(1, 1, 1)
		for name, m in
			{
				zip = Factory.zip(cfg.zip, tint),
				target = Factory.target(cfg.target, tint),
				rally = Factory.rally(tint),
				chute = Factory.chute(tint),
				handle = Factory.handle(cfg.zip),
			}
		do
			local parts = 0
			for _, d in m:GetDescendants() do
				parts += if d:IsA("BasePart") then 1 else 0
			end
			t.ok(parts > 0 and parts < (if name == "zip" then 80 else 50), name .. " " .. parts)
			m:Destroy()
		end
	end)
end
