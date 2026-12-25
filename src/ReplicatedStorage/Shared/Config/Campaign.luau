--!strict
-- Phase E23: the campaign rules (E29: the game ends at world 18, `finalWorld`; worlds 19-20 stay in the data, off). A world is complete when every mission in `required` is done (the last one is
-- always the world's final-boss mission); completing world n unlocks world n+1. Worlds without an open region yet
-- (12-20, see Config/WorldProgression status "trial") have no missions: beating their boss in the Proving Ground
-- completes them. `side` missions are optional replayable content in that world. `level` = recommended player level.
-- World access is enforced by WorldAccessService on position (walking, any vehicle, any teleport). The Fort (world 0)
-- and the roads between regions are always open.
local Weapons = require(script.Parent.Weapons).data
-- Phase E29 (owner: "do just 18 worlds, not 20"): the last playable world; it ends with the final boss. Worlds above it
-- keep their data (creatures, trials, films) but are not in the catalogue and can never be unlocked.
local FINAL_WORLD = 18
local Attachments = require(script.Parent.Attachments).data

local worlds = {
	[1] = {
		level = 1,
		required = { "lost_signal", "first_horde", "find_kessler", "hospital_generator", "mall_abomination" },
		side = {
			"clear_downtown",
			"supply_run",
			"school_rescue",
			"camp_medic",
			"metro_sweep",
			"radio_defense",
			"convoy_run",
			"police_cache",
			"armored_assault",
			"rooftop_rescue",
			"og_expedition", -- E43 underground
		},
	},
	[2] = {
		level = 9,
		required = { "iron_foothold", "iron_fuel", "iron_rails", "iron_juggernaut" },
		side = { "dm_expedition" }, -- E43 underground
	},
	[3] = {
		level = 13,
		required = { "blackpine_outpost", "logging_camp", "signal_source", "blackpine_stalker" },
		side = {},
	},
	[4] = {
		level = 17,
		required = { "raven_recon", "raven_power", "find_tanaka", "raven_screamer" },
		side = { "recon_flight" },
	},
	[5] = { level = 21, required = { "frost_outpost", "frost_station", "frost_beast" }, side = {} },
	[6] = { level = 24, required = { "deadwater_leviathan" }, side = {} },
	[7] = {
		level = 25,
		required = {
			"aegis_gate",
			"aegis_cryo",
			"aegis_containment",
			"aegis_datacore",
			"aegis_fabrication",
			"aegis_prototype",
		},
		side = {},
	},
	[8] = { level = 33, required = { "bunker_foothold", "bunker_codes", "bunker_general" }, side = {} },
	[9] = { level = 36, required = { "waste_foothold", "waste_coolant", "waste_meltdown" }, side = {} },
	[10] = { level = 39, required = { "metro_foothold", "metro_power", "metro_maw" }, side = {} },
	[11] = { level = 42, required = { "quarry_foothold", "quarry_charges", "quarry_colossus" }, side = {} },
	-- Phase E26: worlds 12-14 have regions and mission chains
	[12] = { level = 45, required = { "village_foothold", "village_bells", "village_reaper" }, side = {} },
	[13] = { level = 48, required = { "lab_foothold", "lab_samples", "lab_genesis" }, side = {} },
	[14] = { level = 51, required = { "sky_foothold", "sky_rods", "sky_tyrant" }, side = {} },
	[15] = { level = 54, required = { "plant_foothold", "plant_grid", "plant_dynamo" }, side = {} },
	[16] = { level = 57, required = { "prison_foothold", "prison_riot", "prison_warden" }, side = {} },
	[17] = { level = 60, required = { "sunken_foothold", "sunken_pumps", "sunken_king" }, side = {} },
	[18] = { level = 63, required = { "final_foothold", "final_eclipse", "final_origin" }, side = {} },
	[19] = { level = 66, required = {}, side = {} },
	[20] = { level = 69, required = {}, side = {} },
}

-- Phase E48: every world's horror place is a side mission of that world
for _, s in require(script.Parent.Horror).data.sites do
	table.insert((worlds :: any)[s.world].side, "horror_" .. s.world)
end
-- Phase E49: and so is its tank hunt
for _, s in require(script.Parent.Siege).data.sites do
	table.insert((worlds :: any)[s.world].side, "siege_" .. s.world)
end

-- Attachments by world (the brief: world 2 improved magazines, world 3 suppressor + improved optics, world 4 red dot...)
local attachmentWorld: { [string]: number } = {
	FLASHLIGHT = 1,
	GRIP = 2,
	EXT_MAG = 2,
	SUPPRESSOR = 3,
	SCOPE4 = 3,
	RED_DOT = 4,
	LASER = 5,
	HOLO = 6,
	COMPENSATOR = 7,
	THERMAL = 9,
	-- Phase E30
	STABILIZER = 2,
	FAST_MAG = 4,
	MUZZLE_BRAKE = 5,
	SCOPE8 = 8,
}

-- Weapons by world: the free starters belong to world 1; the rest are spread over the 20 worlds in order of their
-- level requirement (then price), so every world brings two or three new weapons.
local weaponWorld: { [string]: number } = {}
do
	local list = {}
	for id, w in Weapons do
		if type(w) == "table" and type(w.level) == "number" then
			if (w.price or 0) <= 0 then
				weaponWorld[id] = 1
			else
				table.insert(list, { id = id, level = w.level, price = w.price })
			end
		end
	end
	table.sort(list, function(a, b)
		if a.level ~= b.level then
			return a.level < b.level
		end
		if a.price ~= b.price then
			return a.price < b.price
		end
		return a.id < b.id
	end)
	for i, w in list do
		weaponWorld[w.id] = math.min(FINAL_WORLD, 1 + math.floor((i - 1) * FINAL_WORLD / #list))
	end
	for id in Attachments do
		if attachmentWorld[id] == nil then
			attachmentWorld[id] = 1
		end
	end
end

local function validate(data: any): { string }
	local errs = {}
	local seen: { [string]: number } = {}
	for n = 1, 20 do
		local w = data.worlds[n]
		if not w then
			table.insert(errs, "Campaign: world " .. n .. " missing")
			continue
		end
		for _, list in { w.required, w.side } do
			for _, id in list do
				if seen[id] then
					table.insert(
						errs,
						"Campaign: mission " .. id .. " listed in worlds " .. seen[id] .. " and " .. n
					)
				end
				seen[id] = n
			end
		end
		if n > 1 and w.level < data.worlds[n - 1].level then
			table.insert(errs, "Campaign: world " .. n .. " recommended level below world " .. (n - 1))
		end
	end
	return errs
end

return {
	schema = {
		finalWorld = "number",
		openWorlds = "boolean",
		finalBoss = "string",
		worlds = "table",
		weaponWorld = "table",
		attachmentWorld = "table",
		travel = "table",
		access = "table",
		warn = "table",
		beams = "table",
		autoStart = "table",
	},
	validate = validate,
	data = {
		finalWorld = FINAL_WORLD,
		finalBoss = "TheOrigin", -- the final world's last mission (its own world-20 ecosystem stays as data)
		worlds = worlds,
		weaponWorld = weaponWorld,
		attachmentWorld = attachmentWorld,
		-- fast travel between unlocked worlds opens once this many worlds are unlocked; it is used at a travel point
		-- (the Fort or a captured outpost) and lands at the region's road entrance
		-- E31: teleport between unlocked worlds from anywhere (the map's Travel button); locked worlds stay refused
		-- E66 (owner: "the player does not need to complete missions, he can travel to any world"): every world is open
		-- from the start, for travel, walking, missions and trials. false = the old way, one world after the other.
		openWorlds = true,
		travel = { expandedAt = 1, pointRange = 40, arrivalHeight = 6, cooldown = 20 },
		-- position checks: how often, how far behind the border a turned-back player is put, notice throttle
		access = { checkEvery = 0.5, noticeEvery = 4 },
		-- entry warnings (never blocking): player level below the recommendation, or reserve ammo for the equipped
		-- weapon below this many magazines
		warn = { magazines = 2, levelGap = 0 },
		-- E39 (owner: "I go where the gold beam says and nothing happens"): the campaign's next mission starts by
		-- itself when you reach its place (radius in studs); a refusal (level too low...) is said at most every
		-- `notice` seconds
		autoStart = { radius = 40, every = 1, notice = 20 },
		-- client sky beams: colour per kind, height, width, visible range, fade distance
		beams = {
			height = 600,
			width = 6,
			range = 2600,
			lairRange = 900, -- E66: boss lairs further away than this get no beam (every world is open)
			near = 60,
			colors = {
				main = { 255, 214, 64 },
				side = { 80, 160, 255 },
				boss = { 235, 60, 50 },
				safe = { 70, 220, 110 },
				secret = { 170, 90, 255 }, -- E25: found easter eggs
			},
			-- E44 (Phase 4): the current objective's beam (MissionController). Gold, red from the moment the next
			-- step is a world's boss fight. Wider far away so it stays readable: width = clamp(distance * perStud,
			-- width, maxWidth). near = hidden this close; edgeInset = px of the off-screen arrow from the edge.
			-- Settings → Interface → Objective beam turns it off (the guide line and arrow stay).
			guide = { height = 420, width = 3, maxWidth = 14, perStud = 0.012, near = 30, edgeInset = 70 },
		},
	},
}
