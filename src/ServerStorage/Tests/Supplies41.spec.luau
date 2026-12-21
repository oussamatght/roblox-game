--!strict
-- Phase E41: vehicle supply crates (buy, carry, load by hand) and missions that survive a squad wipe.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ProfileStore = require(game:GetService("ServerScriptService").Server.Lib.ProfileStore)
local Config = require(Shared.Config)
local S = require(Shared.Logic.Supplies)
local Rules = require(Shared.Logic.MissionRules)
local ItemModels = require(Shared.Models.ItemModels)
local Table = require(Shared.Util.Table)

return function(t)
	local sup = Config.get("Supplies")
	local vcfg = Config.get("Vehicles")
	local g = vcfg.gunnery

	t.test("every vehicle's fuel and guns have a crate, and every crate fits some vehicle", function()
		local kinds: { [string]: boolean } = {}
		for _, c in sup.crates do
			kinds[c.kind] = true
		end
		for id, v in vcfg.vehicles do
			for kind in sup.kinds do
				if S.accepts(v, g, kind) then
					t.ok(kinds[kind], id .. " takes " .. kind .. " and a crate sells it")
				end
			end
			t.ok(S.accepts(v, g, "fuel"), id .. " can be refuelled")
		end
		for id, c in sup.crates do
			t.ok(#S.vehiclesFor(vcfg.vehicles, g, c.kind) > 0, id .. " fits at least one vehicle")
		end
	end)

	t.test("the wrong crate is refused", function()
		local v = vcfg.vehicles
		t.ok(not S.accepts(v.SEDAN, g, "shell"), "no cannon on a car")
		t.ok(not S.accepts(v.SEDAN, g, "heavy"), "no gun on a car")
		t.ok(S.accepts(v.COBRA, g, "shell") and S.accepts(v.COBRA, g, "heavy"), "tank: cannon + hull gun")
		t.ok(not S.accepts(v.COBRA, g, "rocket"), "no rockets on a tank")
		t.ok(
			S.accepts(v.HORNET_H, g, "rocket") and S.accepts(v.HORNET_H, g, "heavy"),
			"gunship: rockets + gun"
		)
		t.ok(not S.accepts(v.KESTREL, g, "rocket"), "transport heli has no rockets")
	end)

	t.test("loading fills only what is missing; the rest stays in the crate", function()
		local moved, left = S.transfer(40, 25)
		t.eq(moved, 25)
		t.eq(left, 15)
		moved, left = S.transfer(40, 100)
		t.eq(moved, 40)
		t.eq(left, 0)
		moved, left = S.transfer(40, 0)
		t.eq(moved, 0)
		t.eq(left, 40)
	end)

	t.test("buying respects the stack, the per-press cap and the wallet", function()
		local c = sup.crates.FUEL_CAN
		t.eq(S.canBuy(c, 0, 1, sup.carry.buyMax, 1e6), 1)
		t.eq(S.canBuy(c, c.stack, 1, sup.carry.buyMax, 1e6), 0, "stack full")
		t.eq(S.canBuy(c, 0, 1, sup.carry.buyMax, c.price - 1), 0, "cannot afford")
		t.eq(S.canBuy(c, 0, 99, sup.carry.buyMax, 1e6), math.min(sup.carry.buyMax, c.stack))
	end)

	t.test("buying never fills a vehicle by itself", function()
		t.ok(sup.carry.serviceRearm == false, "no credits-for-refill at service points")
		t.ok(sup.carry.fieldFromReserve == false, "gun ammo is not poured into vehicles")
	end)

	t.test("crate models are procedural and inside the prop budget", function()
		for id in sup.crates do
			local m = ItemModels.forItem("supply", id)
			t.ok(m ~= nil, id .. " has a model")
			if m then
				local n = 0
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						n += 1
					end
				end
				t.ok(n < 40, id .. " parts " .. n)
				m:Destroy()
			end
		end
	end)

	t.test("supply and mission texts in every language", function()
		local keys = {
			"garage.supplies",
			"supply.intro",
			"supply.hint",
			"supply.load",
			"supply.refuel",
			"supply.reload",
			"supply.needCrate",
			"supply.notYours",
			"supply.wrongKind",
			"supply.full",
			"supply.loaded",
			"veh.rearm.crates",
			"inv.crates",
			"mission.wipeWait",
			"mission.resumed",
		}
		for id, c in sup.crates do
			table.insert(keys, c.nameKey)
			table.insert(keys, c.descKey)
			t.ok(c.nameKey ~= "", id)
		end
		for _, k in sup.kinds do
			table.insert(keys, k.nameKey)
			table.insert(keys, k.unitKey)
		end
		for _, key in keys do
			for _, lang in { "en", "ar", "fr" } do
				local tbl = require(Shared.Localization:FindFirstChild(lang) :: ModuleScript) :: any
				t.ok(tbl[key] ~= nil, key .. " in " .. lang)
			end
		end
	end)

	t.test("a squad wipe does not fail a mission; a run restarts at its checkpoint", function()
		local mr = Config.get("MissionRules")
		t.ok(mr.wipeFails == false, "wipe does not fail")
		t.ok(mr.checkpoints, "checkpoints on")
		t.ok(
			table.find(Rules.failConditions({ objectives = {} }, mr), "wipe") == nil,
			"briefing no longer lists it"
		)
		local def = { objectives = { {}, {}, {} } }
		t.eq(Rules.resumeIndex(def, nil), 1)
		t.eq(Rules.resumeIndex(def, 2), 2)
		t.eq(Rules.resumeIndex(def, 9), 1, "out of range starts over")
		t.eq(Rules.resumeIndex(def, 1.5), 1, "not a whole objective")
	end)

	t.test("crates and mission checkpoints are saved", function()
		local store = { data = {} }
		function store.UpdateAsync(self: any, key: string, fn: any)
			local new = fn(Table.deepClone(self.data[key]))
			if new ~= nil then
				self.data[key] = Table.deepClone(new)
			end
			return self.data[key]
		end
		local function mk(job: string)
			return ProfileStore.new(store :: any, {
				jobId = job,
				now = function()
					return 1000
				end,
				wait = function() end,
				retries = 2,
				lockRetries = 1,
			})
		end
		local a = mk("A")
		local p = a:load("u_9")
		p.supplies.have.FUEL_CAN = 3
		p.supplies.left.FUEL_CAN = 12
		p.story.resume.find_kessler = 3
		t.ok(a:save("u_9", p, true))
		local q = mk("B"):load("u_9")
		t.eq(q.supplies.have.FUEL_CAN, 3)
		t.eq(q.supplies.left.FUEL_CAN, 12)
		t.eq(q.story.resume.find_kessler, 3)
	end)
end
