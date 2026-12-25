--!strict
-- Profile defaults + versioned migrations. Pure.
local Table = require(script.Parent.Parent.Util.Table)
local Config = require(script.Parent.Parent.Config)

local Slots = require(script.Parent.SaveSlots)

local S = {}
S.CURRENT_VERSION = 1

function S.default(): any
	local prog = Config.get("Progression")
	return {
		version = S.CURRENT_VERSION,
		level = 1,
		xp = 0,
		credits = prog.startingCredits,
		tokens = 0,
		scrap = 0,
		unlocks = {},
		owned = { weapons = { P9 = true, KNIFE = true, HORNET = true }, vehicles = {}, cosmetics = {} },
		loadout = {
			primary = "HORNET",
			secondary = "P9",
			melee = "KNIFE",
			slot4 = "",
			slot5 = "",
			slot6 = "",
		},
		stats = {
			kills = 0,
			deaths = 0,
			revives = 0,
			missions = 0,
			headshots = 0,
			distanceDriven = 0,
			distanceFlown = 0,
			bossKills = 0,
			opsClaimed = 0,
			creditsEarned = 0,
			dawnBest = 0,
			courseBest = 0, -- Phase E4 obstacle course (seconds, 0 = none)
			rangeBest = 0, -- Phase E4 range drill score
			bosses = {},
			zones = {},
		},
		settings = {},
		story = {
			chapter = 1,
			missions = {},
			collected = {},
			seen = {},
			secrets = {}, -- E25 easter eggs found (Config/Secrets)
			worlds = { unlocked = { [1] = true }, completed = {} },
			tutorial = "look",
			tutorialDone = false,
			ending = "",
			endings = {},
			replay = {},
			resume = {}, -- E41: { [missionId] = objective index reached } (checkpoint after a failed / left run)
			flags = {}, -- E65: checkpoint flags found { ["<world>:<kind>"] = true }
			treasures = {}, -- E68: treasures dug up { ["FR<world>"] = how many }
			fish = {}, -- E68: catch { [fish] = how many }; "w<world>" = the fish of that world
			runs = {}, -- E69: races { ["FR<world>"] = { medal, foot = best seconds, wheels = best seconds } }
			stamps = {}, -- E70: the Explorer's Book { ["FR<world>"] = { [stamp] = true, page = reward taken } }
			folk = {}, -- E72: survivors { ["w<world>"] = { s = step, h = infected put down } } (Logic/Folk)
			animals = {}, -- E71: animals tamed { [kind] = true }
			mount = "", -- E71: the animal ridden last
			chapters = {}, -- H2: story chapters { [chapterId] = state } (Logic/Chapter)
			paid = {}, -- H2: chapter rewards taken { [chapterId] = true, ["guest_" .. chapterId] = true }
			frontiers = {}, -- E67: frontiers held { ["FR<world>"] = true }
			passages = {}, -- E43: secret underground entrances found { [entranceId] = true }
			lairs = {}, -- E44: mini-boss lairs cleared at least once { [lairId] = true }
		},
		skills = { class = "Assault", points = 0, unlocked = {} },
		reputation = { Command = 0, Armory = 0, Garage = 0, Medical = 0, Pilots = 0 },
		mastery = {},
		base = {},
		fort = { plots = {}, started = false }, -- E61: { [plotId] = { k, l, h, w, t } } (Logic/FortBuild)
		discovered = {},
		ops = { day = -1, week = -1, progress = {}, claimed = {} },
		achievements = {},
		outposts = {},
		storage = {}, -- Phase E3 warehouse: { [itemId] = count }
		cosmetic = { helmet = "", vest = "" }, -- Phase E3 equipped operator gear
		-- H3: this save slot (Logic/SaveSlots). created = a story was begun here; time = seconds played
		slot = { created = false, difficulty = "Normal", time = 0, saved = 0 },
		supplies = { have = {}, left = {} }, -- E41 vehicle supply crates: count per crate id, rest in the opened one
		checkpoint = { world = 0, x = 0, y = 0, z = 0 }, -- E42: the last world checkpoint used (world 0 = none)
		vehiclePaint = {}, -- Phase E5: { [vehicleId] = { owned = { [paintId] = true }, current = paintId } }
		attachments = {}, -- Phase E30: { [weaponId] = { [slot] = attachmentId } } fitted attachments, saved
		trunks = {}, -- Phase E5: { [vehicleId] = { [itemId] = count } } saved trunk contents per vehicle type
	}
end

-- migrations[n] upgrades data from version n-1 to n.
local migrations: { [number]: (any) -> () } = {
	[1] = function(d) -- v0 -> v1: legacy `coins` became `credits`
		if d.coins ~= nil and d.credits == nil then
			d.credits = d.coins
		end
		d.coins = nil
	end,
}

function S.migrate(data: any): any
	local v = data.version or 0
	while v < S.CURRENT_VERSION do
		v += 1
		local m = migrations[v]
		if m then
			m(data)
		end
		data.version = v
	end
	if type(data.slot) ~= "table" then
		data.slot = { created = Slots.used(data) } -- H3: saves from before the slots
	end
	Table.reconcile(data, S.default())
	return data
end

-- Phase E13: makes a profile safe for DataStore JSON before every save. Mutates in place:
-- non-finite numbers (NaN, inf) become 0; values JSON cannot hold (Instances, Vector3s, functions), keys that are not
-- strings or numbers, and reference cycles are dropped. Tables mixing array and string keys are reported, not changed.
-- Returns "path: problem" strings, empty when the profile was already clean.
function S.sanitize(data: any): { string }
	local issues: { string } = {}
	local onPath: { [any]: boolean } = {}
	local function walk(t: { [any]: any }, path: string)
		onPath[t] = true
		local hasNum, hasStr = false, false
		for k, v in t do
			local kt = type(k)
			local here = path .. "." .. tostring(k)
			if kt ~= "string" and kt ~= "number" then
				t[k] = nil
				table.insert(issues, here .. ": key type " .. kt)
				continue
			end
			if kt == "number" then
				hasNum = true
			else
				hasStr = true
			end
			local vt = type(v)
			if vt == "number" then
				if v ~= v or v == math.huge or v == -math.huge then
					t[k] = 0
					table.insert(issues, here .. ": non-finite number")
				end
			elseif vt == "table" then
				if onPath[v] then
					t[k] = nil
					table.insert(issues, here .. ": cycle")
				else
					walk(v, here)
				end
			elseif vt ~= "string" and vt ~= "boolean" then
				t[k] = nil
				table.insert(issues, here .. ": unsavable " .. typeof(v))
			end
		end
		if hasNum and hasStr then
			table.insert(issues, path .. ": mixed array/dictionary keys")
		end
		onPath[t] = nil
	end
	if type(data) == "table" then
		walk(data, "profile")
	end
	return issues
end

return S
