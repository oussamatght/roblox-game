--!strict
-- Phase E42: world checkpoints (saved place), short nights, defend waves that march on the point, crates only for
-- bought vehicles.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ProfileStore = require(game:GetService("ServerScriptService").Server.Lib.ProfileStore)
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local Schema = require(Shared.Logic.ProfileSchema)
local Table = require(Shared.Util.Table)

return function(t)
	t.test("every campaign world has a checkpoint on a known place", function()
		local cp = Config.get("Checkpoints")
		local camp = Config.get("Campaign")
		for n = 1, camp.finalWorld do
			local w = cp.worlds[n]
			t.ok(w ~= nil, "world " .. n .. " has a checkpoint")
			if w then
				local ok, at = pcall(Pois.get, w.poi)
				t.ok(ok and typeof(at) == "Vector3", "world " .. n .. " place " .. tostring(w.poi))
			end
		end
	end)

	t.test("a new and an old save both get a checkpoint slot", function()
		local fresh = Schema.default()
		t.eq(fresh.checkpoint.world, 0, "none yet")
		local old = Schema.default()
		old.checkpoint = nil :: any
		local migrated = Schema.migrate(old)
		t.ok(migrated.checkpoint ~= nil and migrated.checkpoint.world == 0, "old save reconciled")
	end)

	t.test("the checkpoint is saved and loaded back", function()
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
		local p = a:load("u_42")
		p.checkpoint = { world = 3, x = -874, y = 0.35, z = 676 }
		t.ok(a:save("u_42", p, true))
		local q = mk("B"):load("u_42")
		t.eq(q.checkpoint.world, 3)
		t.eq(q.checkpoint.x, -874)
		t.eq(q.checkpoint.z, 676)
	end)

	t.test("nights are short and defend waves march on the point", function()
		local b = Config.get("Balance")
		t.ok(b.nightLengthMinutes <= 3, "night 3 minutes or less")
		t.eq(b.dayLengthMinutes + b.nightLengthMinutes, 30, "cycle stays 30 minutes")
		local s = Config.get("MissionRules").siege
		t.ok(s.radius > 0 and s.contestHold > 0 and s.spawnMax > s.spawnMin, "siege rules")
	end)

	t.test("E42 text exists in every language", function()
		local keys = {
			"checkpoint.name",
			"checkpoint.use",
			"checkpoint.saved",
			"checkpoint.back",
			"guide.next.checkpoint",
			"mission.contested",
			"supply.notBought",
		}
		for _, key in keys do
			for _, lang in { "en", "ar", "fr" } do
				local tbl = require(Shared.Localization:FindFirstChild(lang) :: ModuleScript) :: any
				t.ok(tbl[key] ~= nil, key .. " in " .. lang)
			end
		end
	end)
end
