--!strict
-- Phase E39 (missions + saving): every campaign mission can be started by walking to its gold marker, big progress
-- is saved soon after it happens, and the new messages exist in every language.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)

return function(t)
	t.test("auto-start settings are sane", function()
		local a = Config.get("Campaign").autoStart
		t.ok(a.radius >= 10 and a.radius <= 120, "radius reachable on foot")
		t.ok(a.every > 0 and a.every <= 5, "checks often")
		t.ok(a.notice >= a.every, "refusal message is not spammed")
	end)

	t.test("every required campaign mission has a place the gold marker points to", function()
		local missions = Config.get("Missions")
		for w, world in Config.get("Campaign").worlds do
			for _, id in world.required do
				local def = missions[id]
				t.ok(def ~= nil, "world " .. tostring(w) .. " mission " .. id .. " exists")
				if def then
					local place = false
					for _, o in def.objectives do
						if type(o.poi) == "string" then
							local ok, pos = pcall(Pois.get, o.poi)
							place = place or (ok and typeof(pos) == "Vector3")
						elseif o.kind == "interact" and type(o.id) == "string" then
							place = true -- a world prompt (checked in Studio by the mission bot)
						end
					end
					t.ok(place, id .. " has a starting place")
				end
			end
		end
	end)

	t.test("every campaign mission's level exists and the main missions earn it", function()
		local P = require(Shared.Logic.Progression)
		local prog = Config.get("Progression")
		local missions = Config.get("Missions")
		local camp = Config.get("Campaign")
		local earned = 0
		for w = 1, #camp.worlds do
			local world = camp.worlds[w]
			t.ok((world.level or 1) <= prog.maxLevel, "world " .. w .. " gate is a real level")
			for _, id in world.required do
				local def = missions[id]
				local need = def.level or 1
				t.ok(
					need <= prog.maxLevel,
					id .. " level " .. need .. " is reachable (cap " .. prog.maxLevel .. ")"
				)
				-- every main mission before this one, no kills or side missions counted
				t.ok(
					earned >= P.totalXpToReach(prog, need),
					string.format(
						"%s: main missions give %d of %d XP",
						id,
						earned,
						P.totalXpToReach(prog, need)
					)
				)
				earned += def.xp or 0
			end
		end
	end)

	t.test("progress is saved soon, inside the DataStore write budget", function()
		local b = Config.get("Balance")
		t.ok(b.saveSoonGap >= 7, "at most ~8 writes per player a minute")
		t.ok(b.saveSoonGap < b.autosaveSeconds, "sooner than the autosave")
	end)

	t.test("mission start messages in every language", function()
		for _, key in
			{ "mission.autoStarted", "mission.autoRefused", "guide.next.mission", "guide.missions.1" }
		do
			for _, lang in { "en", "ar", "fr" } do
				local tbl = require(Shared.Localization:FindFirstChild(lang) :: ModuleScript) :: any
				t.ok(tbl[key] ~= nil, key .. " in " .. lang)
			end
		end
	end)
end
