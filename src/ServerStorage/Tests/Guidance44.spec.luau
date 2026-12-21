--!strict
-- Phase E44 (Phase 4): campaign order per world ending in the boss fight, the objective beam settings, and the
-- mini-boss lairs spread across every world (Config/MiniBosses).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local MapData = require(Shared.Logic.MapData)
local Underworld = require(Shared.Logic.Underworld)

return function(t)
	local camp = Config.get("Campaign")
	local missions = Config.get("Missions")

	local function hasBoss(def: any): boolean
		for _, o in def.objectives do
			if o.kind == "boss" then
				return true
			end
		end
		return false
	end

	t.test(
		"each world: missions in order 1 → 2 → 3 …, the last one is the world's boss fight",
		function()
			local prevLast: string? = nil
			for n = 1, camp.finalWorld do
				local req = camp.worlds[n].required
				t.ok(#req >= 1, "world " .. n .. " has missions")
				for i, id in req do
					local def = missions[id]
					t.ok(def ~= nil, id .. " exists")
					if def then
						local want = if i == 1 then prevLast else req[i - 1]
						t.eq(def.requires, want, id .. " comes after " .. tostring(want))
						if i == #req then
							t.ok(hasBoss(def), id .. " (last) is the world's boss fight")
						end
					end
				end
				prevLast = req[#req]
			end
		end
	)

	t.test("objective beam: numbers in config, its own setting", function()
		local g = camp.beams.guide
		for _, k in { "height", "width", "maxWidth", "perStud", "near", "edgeInset" } do
			t.ok(type(g[k]) == "number" and g[k] > 0, "guide." .. k)
		end
		t.ok(g.maxWidth >= g.width, "max width >= width")
		t.ok(camp.beams.colors.boss ~= nil, "boss colour")
	end)

	t.test("every world has mini-boss lairs of its own mini-bosses, at a real place in that world", function()
		local cfg = Config.get("MiniBosses")
		local zombies = Config.get("Zombies")
		local perWorld: { [number]: number } = {}
		local seen: { [string]: boolean } = {}
		for _, l in cfg.lairs do
			t.ok(not seen[l.id], l.id .. " unique")
			seen[l.id] = true
			local z = zombies[l.mob]
			t.ok(z ~= nil and z.tier == "miniboss", l.id .. ": " .. l.mob .. " is a mini-boss")
			t.eq(z and z.world, l.world, l.id .. ": the mini-boss belongs to that world")
			local p = Pois.get(l.poi)
			t.ok(p ~= nil, l.id .. ": place " .. l.poi .. " exists")
			if p then
				local zone = if p.Y < -60
					then (Underworld.regionAt(p) or {}).zone
					else MapData.zoneAt(p.X, p.Z)
				local zc = zone and Config.get("Zones")[zone]
				t.eq(zc and zc.world, l.world, l.id .. ": place is in world " .. l.world)
			end
			perWorld[l.world] = (perWorld[l.world] or 0) + 1
		end
		for n = 1, camp.finalWorld do
			t.ok((perWorld[n] or 0) >= 2, "world " .. n .. " has at least 2 lairs")
		end
		t.ok(cfg.wake < cfg.sleepRange, "wakes closer than it sleeps")
	end)

	t.test("lairs are not on mission places (they stay clear of objectives)", function()
		local used: { [string]: boolean } = {}
		for _, m in missions do
			for _, o in m.objectives do
				for _, k in { "poi", "to", "id" } do
					if type(o[k]) == "string" then
						used[o[k]] = true
					end
				end
			end
		end
		for _, l in Config.get("MiniBosses").lairs do
			if Pois.get(l.poi) and (Pois.get(l.poi) :: Vector3).Y > -60 then
				t.ok(not used[l.poi], l.id .. ": " .. l.poi .. " is not a mission place")
			end
		end
	end)

	t.test("E44 text exists in every language", function()
		local keys = { "guide.boss", "set.missionBeam", "map.kind.miniboss", "mb.awake", "mb.slain" }
		for _, l in Config.get("MiniBosses").lairs do
			table.insert(keys, "zombie." .. l.mob)
		end
		for _, key in keys do
			for _, lang in { "en", "ar", "fr" } do
				local tbl = require(Shared.Localization:FindFirstChild(lang) :: ModuleScript) :: any
				t.ok(tbl[key] ~= nil, key .. " in " .. lang)
			end
		end
	end)
end
