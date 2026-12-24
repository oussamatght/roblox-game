--!strict
-- Phase E61: base building (Config/FortBuild, Logic/FortBuild, Models/FortStructures)
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local L = require(Shared.Logic.FortBuild)
local Structures = require(Shared.Models.FortStructures)
local ProfileSchema = require(Shared.Logic.ProfileSchema)

return function(t: any)
	local cfg = Config.get("FortBuild")

	t.test("every structure has a model for every level, within the part budget, and it grows", function()
		for _, kind in cfg.order do
			local before = 0
			for level = 1, cfg.maxLevel do
				local m = Structures.build(kind, level)
				local n = #Structures.order(m)
				for _, p in Structures.order(m) do -- (crane arms and turbine blades may reach out above head height)
					local r = p.CFrame:VectorToWorldSpace(p.Size)
					if p.Position.Y - math.abs(r.Y) / 2 < 9 then
						t.ok(
							math.max(math.abs(p.Position.X), math.abs(p.Position.Z)) <= 8.6,
							kind .. " fits its plot: " .. p.Name .. " " .. tostring(p.Position)
						)
					end
				end
				t.ok(n > before, kind .. " level " .. level .. " has more than the level before")
				t.ok(n <= 150, kind .. " parts " .. n)
				before = n
				m:Destroy()
			end
		end
		t.eq(#Structures.kinds(), #cfg.order, "no model without a card, no card without a model")
	end)

	t.test("plots do not touch each other, the road or the walls", function()
		for id, p in cfg.plots do
			for other, q in cfg.plots do
				if id ~= other then
					t.ok(math.max(math.abs(p.x - q.x), math.abs(p.z - q.z)) >= 18, id .. " / " .. other)
				end
			end
			t.ok(
				math.abs(math.abs(p.z) - 180) > 10 and math.abs(math.abs(p.x) - 180) > 10,
				id .. " clear of the wall"
			)
			t.ok(p.type == "yard" or math.abs(p.x) >= 23, id .. " leaves the road free")
			for _, f in Config.get("Fort").facilities do
				t.ok(
					math.abs(p.x - f.pos[1]) >= f.w / 2 + 8 or math.abs(p.z - f.pos[2]) >= f.d / 2 + 8,
					id .. " clear of " .. f.id
				)
			end
		end
	end)

	t.test("a site rises blow by blow and is finished after the promised number", function()
		for level = 1, cfg.maxLevel do
			local p: L.Plot = { k = "tower", l = level, h = 1, w = cfg.work.start, t = 0 }
			local n, last = 0, L.pieces(p.w, 80)
			t.eq(L.state(p), "site", "starts as a site")
			repeat
				n += 1
				local done = L.blow(cfg, p)
				local now = L.pieces(p.w, 80)
				t.ok(now > last, "every blow shows")
				last = now
			until done or n > 50
			t.eq(n, cfg.work.blows[level], "blows of level " .. level)
			t.eq(last, 80, "all of it stands")
			t.eq(L.state(p), "standing", "finished")
		end
	end)

	t.test("who may build what", function()
		t.eq(L.canPlace(cfg, "field1", "tower", 1, {}), true, "a tower outside")
		t.eq(select(2, L.canPlace(cfg, "yard1", "tower", 99, {})), "plot", "no tower in the yard")
		t.eq(select(2, L.canPlace(cfg, "field1", "tesla", 1, { power = 1 })), "level", "level")
		t.eq(select(2, L.canPlace(cfg, "field1", "tesla", 99, {})), "needs", "no coil without power")
		t.eq(L.canPlace(cfg, "field1", "tesla", 99, { power = 1 }), true, "with power")
		t.eq(select(2, L.canPlace(cfg, "yard1", "power", 99, { power = 1 })), "one", "one power house")
		t.eq(select(2, L.canPlace(cfg, "nowhere", "power", 99, {})), "plot", "unknown plot")
		t.eq(select(2, L.canPlace(cfg, "yard1", "castle", 99, {})), "plot", "unknown kind")
	end)

	t.test("no way of building and taking down earns money", function()
		for kind in cfg.kinds do
			for level = 1, cfg.maxLevel do
				local p: L.Plot = { k = kind, l = level, h = 1, w = 1, t = 0 }
				local back, again = L.refund(cfg, p), L.rebuildCost(cfg, p)
				t.ok(back.credits < again.credits, kind .. " credits")
				t.ok(back.scrap <= again.scrap, kind .. " scrap")
				p.h = 0
				t.eq(L.refund(cfg, p).credits, 0, "a wreck gives nothing")
				t.ok(level > 1 or again.scrap == 0, "a first building can be rebuilt without scrap")
			end
		end
	end)

	t.test("goods grow while you are away, stop at the cap and lose nothing when taken", function()
		local y = cfg.kinds.recycler.yields
		local p: L.Plot = { k = "recycler", l = 1, h = 1, w = 1, t = 1000 }
		t.eq(L.ready(cfg, p, 1000), 0, "nothing yet")
		local n, at = L.ready(cfg, p, 1000 + y.every[1] * 3 + 7)
		t.eq(n, 3, "three")
		t.eq(at, 1000 + y.every[1] * 3, "the 7 seconds are kept")
		t.eq(L.ready(cfg, p, 1000 + 86400 * 30), y.cap[1], "a month away = the cap")
		t.eq(L.ready(cfg, p, 0), 0, "a clock that went back gives nothing")
		p.h = 0
		t.eq(L.ready(cfg, p, 1000 + 86400), 0, "a wreck makes nothing")
	end)

	t.test("a stronger base draws bigger waves, up to a limit; wrecks and the yard draw nobody", function()
		local plots = { field1 = { k = "tower", l = 2, h = 1, w = 1, t = 0 } } :: { [string]: L.Plot }
		t.near(L.strength(cfg, plots), 2 * cfg.siege.draw, 1e-6, "a tower of level 2")
		plots.yard1 = { k = "power", l = 3, h = 1, w = 1, t = 0 }
		plots.field2 = { k = "tower", l = 3, h = 0, w = 1, t = 0 }
		t.near(L.strength(cfg, plots), 2 * cfg.siege.draw, 1e-6, "still only the tower")
		for i = 1, 6 do
			plots["field" .. i] = { k = "tower", l = 3, h = 1, w = 1, t = 0 }
		end
		t.eq(L.strength(cfg, plots), cfg.siege.drawMax, "capped")
	end)

	t.test("a broken save cannot break the base", function()
		t.eq(L.clean(cfg, "yard1", nil), nil, "nothing")
		t.eq(L.clean(cfg, "yard1", { k = "tower" }), nil, "wrong plot type")
		t.eq(L.clean(cfg, "gone", { k = "power" }), nil, "unknown plot")
		local p = L.clean(cfg, "yard1", { k = "power", l = 99, h = 0 / 0, w = -4, t = "x" }) :: L.Plot
		t.eq(p.l, cfg.maxLevel, "level")
		t.eq(p.h, 1, "health")
		t.eq(p.w, 0, "work")
		t.eq(p.t, 0, "time")
		local old = { version = 1, level = 3 } -- a profile from before E61
		t.eq(type(ProfileSchema.migrate(old).fort.plots), "table", "old profiles get an empty base")
	end)

	t.test("a wreck lies on the ground and keeps no light, dog or soldier", function()
		for _, kind in cfg.order do
			local m = Structures.wreck(Structures.build(kind, 3), 7)
			for _, d in m:GetDescendants() do
				t.ok(not d:IsA("Light"), kind .. " dark")
				t.ok(d.Name ~= "Dog" and d.Name ~= "Gunner", kind .. " nobody left")
			end
			t.ok(#Structures.order(m) >= 5, kind .. " leaves something to see")
			m:Destroy()
		end
	end)

	t.test("the plots stand in the world with a board to press", function()
		local seen = {}
		for _, p in CollectionService:GetTagged("Interactable") do
			if p:GetAttribute("InteractId") == "FortPlot" then
				t.ok(p:FindFirstChildOfClass("ProximityPrompt") ~= nil, "prompt")
				seen[p:GetAttribute("Plot")] = true
			end
		end
		if next(seen) then -- (unit tests may run before the service has started)
			for id in cfg.plots do
				t.ok(seen[id], id)
			end
		end
	end)
end
