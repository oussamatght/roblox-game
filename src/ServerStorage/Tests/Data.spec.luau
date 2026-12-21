--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ProfileStore = require(game:GetService("ServerScriptService").Server.Lib.ProfileStore)
local ProfileSchema = require(Shared.Logic.ProfileSchema)
local Prog = require(Shared.Logic.Progression)
local Ledger = require(Shared.Logic.Ledger)
local Table = require(Shared.Util.Table)
local Config = require(Shared.Config)

local function fakeStore(failures: number)
	local s = { data = {}, fail = failures }
	function s.UpdateAsync(self, key, fn)
		if self.fail > 0 then
			self.fail -= 1
			error("simulated datastore failure")
		end
		local new = fn(Table.deepClone(self.data[key]))
		if new ~= nil then
			self.data[key] = Table.deepClone(new)
		end
		return self.data[key]
	end
	return s
end

return function(t)
	local clock = 1000
	local function mk(store, job)
		return ProfileStore.new(store, {
			jobId = job,
			now = function()
				return clock
			end,
			wait = function() end,
			retries = 4,
			lockRetries = 2,
		})
	end

	t.test("new player gets default profile; save then reload preserves data", function()
		local store = fakeStore(0)
		local ps = mk(store, "A")
		local p = ps:load("k")
		t.ok(p and p.level == 1)
		p.credits = 777
		t.ok(ps:save("k", p, true))
		local p2 = mk(store, "B"):load("k")
		t.eq(p2.credits, 777)
	end)
	t.test("datastore failures are retried without losing data", function()
		local store = fakeStore(2)
		local p = mk(store, "A"):load("k")
		t.ok(p ~= nil)
		store.fail = 3
		p.credits = 5
		t.ok(mk(store, "A"):save("k", p, false))
		t.eq(store.data.k.data.credits, 5)
	end)
	t.test("persistent failure returns datastore error, never corrupts", function()
		local store = fakeStore(99)
		local p, why = mk(store, "A"):load("k")
		t.ok(p == nil and why == "datastore")
	end)
	t.test("session lock blocks second server until it expires", function()
		local store = fakeStore(0)
		t.ok(mk(store, "A"):load("k") ~= nil)
		local p, why = mk(store, "B"):load("k")
		t.ok(p == nil and why == "locked")
		clock += 4000
		t.ok(mk(store, "B"):load("k") ~= nil)
	end)
	t.test("stale session cannot overwrite after losing lock", function()
		local store = fakeStore(0)
		local a = mk(store, "A")
		local p = a:load("k")
		clock += 4000
		mk(store, "B"):load("k")
		local ok, why = a:save("k", p, false)
		t.ok(not ok and why == "lost-lock")
	end)
	t.test("migration v0 -> current repairs legacy data", function()
		local d = ProfileSchema.migrate({ coins = 90 })
		t.eq(d.credits, 90)
		t.eq(d.coins, nil)
		t.eq(d.version, ProfileSchema.CURRENT_VERSION)
		t.ok(d.loadout ~= nil)
	end)
	t.test("xp curve monotonic and levels up", function()
		local cfg = Config.get("Progression")
		t.ok(Prog.xpForLevel(cfg, 2) > Prog.xpForLevel(cfg, 1))
		local l, xp, g = Prog.addXp(cfg, 1, 0, Prog.xpForLevel(cfg, 1) + 5)
		t.eq(l, 2)
		t.eq(xp, 5)
		t.eq(g, 1)
		local l2 = Prog.addXp(cfg, cfg.maxLevel - 1, 0, 1e12)
		t.eq(l2, cfg.maxLevel)
	end)
	t.test("ledger rejects overdraft, NaN and bad currency", function()
		local p = { credits = 10 }
		t.ok(not Ledger.apply(p, "credits", -11, "x", 0))
		t.eq(p.credits, 10)
		t.ok(not Ledger.apply(p, "credits", 0 / 0, "x", 0))
		t.ok(not Ledger.apply(p, "gold", 5, "x", 0))
		t.ok(Ledger.apply(p, "credits", -10, "x", 0))
		t.eq(p.credits, 0)
	end)
end
