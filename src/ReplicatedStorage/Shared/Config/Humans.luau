--!strict
-- Phase E51 (owner: "some humans with guns in the world who shoot at us and at the zombies ... and NPCs who fight with
-- me"): armed people. HumanService runs them; Logic/Humans decides. Gangs hold the raider camps and survivors the
-- havens of Config/Ruins.
--   types : body (ArtLibrary/Creatures), what they carry, how they fight. side "foe" shoots players and infected, "ally"
--           shoots foes and infected. accuracy = chance to hit up close, standing, against someone who stands still.
--   gangs : who is in a camp, per world range (the last one is the leader)
-- All numbers are fictional game balance.
local function person(t: { [string]: any }): any
	local base = {
		side = "foe",
		scale = 1,
		hp = 130,
		armor = 0.1,
		walk = 7,
		run = 15,
		range = 130,
		prefer = 34, -- likes to fight from this far
		damage = 5,
		accuracy = 0.55,
		interval = 0.13,
		burst = { 3, 6 },
		pause = { 0.9, 1.9 },
		mag = 28,
		reload = 2.3,
		windup = 0.7, -- time from seeing somebody to the first shot
		xp = 45,
		credits = 40,
		outfit = "military",
		tier = "normal",
	}
	for k, v in t do
		base[k] = v
	end
	return base
end

return {
	schema = {
		types = "table",
		gangs = "table",
		friends = "table",
		perWorld = "table",
		brain = "table",
		company = "table",
		camp = "table",
		tuck = "table",
	},
	data = {
		types = {
			Raider = person({ nameKey = "human.Raider", art = "Raider", weapon = "WASP" }),
			RaiderShotgun = person({
				nameKey = "human.Raider",
				art = "Raider",
				weapon = "RIOT8",
				prefer = 14,
				range = 60,
				damage = 16,
				accuracy = 0.7,
				interval = 0.9,
				burst = { 1, 2 },
				mag = 6,
				hp = 170,
			}),
			RaiderBoss = person({
				nameKey = "human.RaiderBoss",
				art = "Raider",
				weapon = "BULWARK",
				scale = 1.16,
				hp = 900,
				armor = 0.3,
				damage = 6,
				accuracy = 0.5,
				burst = { 8, 14 },
				pause = { 1.2, 2.2 },
				mag = 80,
				reload = 4,
				run = 12,
				xp = 320,
				credits = 350,
				tier = "elite",
			}),
			Mercenary = person({
				nameKey = "human.Mercenary",
				art = "Mercenary",
				weapon = "ARX",
				hp = 190,
				armor = 0.25,
				damage = 6,
				accuracy = 0.6,
				range = 160,
				prefer = 44,
				xp = 70,
				credits = 65,
			}),
			MercenarySniper = person({
				nameKey = "human.Mercenary",
				art = "Mercenary",
				weapon = "LANCER",
				hp = 130,
				damage = 24,
				accuracy = 0.7,
				range = 230,
				prefer = 90,
				interval = 1.7,
				burst = { 1, 1 },
				pause = { 1.6, 2.6 },
				mag = 5,
				reload = 3,
				windup = 1.4,
				xp = 80,
				credits = 80,
			}),
			MercenaryBoss = person({
				nameKey = "human.MercenaryBoss",
				art = "Mercenary",
				weapon = "HAMMERFALL",
				scale = 1.14,
				hp = 1300,
				armor = 0.4,
				damage = 7,
				accuracy = 0.52,
				burst = { 8, 16 },
				mag = 90,
				reload = 4,
				run = 12,
				xp = 420,
				credits = 450,
				tier = "elite",
			}),
			RogueScientist = person({
				nameKey = "human.RogueScientist",
				art = "RogueScientist",
				weapon = "STINGER",
				hp = 120,
				damage = 5,
				prefer = 26,
				interval = 0.24,
				xp = 60,
				credits = 55,
			}),
			AlienSoldier = person({
				nameKey = "human.AlienSoldier",
				art = "AlienSoldier",
				weapon = "VANTAGE",
				hp = 240,
				armor = 0.3,
				damage = 6,
				accuracy = 0.62,
				range = 170,
				prefer = 40,
				run = 17,
				xp = 95,
				credits = 85,
			}),
			AlienBoss = person({
				nameKey = "human.AlienBoss",
				art = "AlienSoldier",
				weapon = "WARHAMMER",
				scale = 1.22,
				hp = 1700,
				armor = 0.45,
				damage = 7,
				accuracy = 0.54,
				burst = { 8, 16 },
				mag = 100,
				reload = 3.6,
				xp = 520,
				credits = 550,
				tier = "elite",
			}),
			Survivor = person({
				nameKey = "human.Survivor",
				art = "Ally",
				weapon = "T9",
				side = "ally",
				hp = 320,
				armor = 0.2,
				damage = 8, -- help, not a replacement for the player: two of them clear a nest in about a minute
				accuracy = 0.72,
				run = 18,
				range = 120,
				prefer = 24,
				windup = 0.35,
				xp = 0,
				credits = 0,
			}),
		},
		gangs = {
			{ from = 1, to = 6, team = { "Raider", "Raider", "RaiderShotgun", "Raider", "RaiderBoss" } },
			{
				from = 7,
				to = 12,
				team = { "Mercenary", "Mercenary", "MercenarySniper", "Mercenary", "MercenaryBoss" },
			},
			{
				from = 13,
				to = 13,
				team = { "RogueScientist", "RogueScientist", "Mercenary", "Mercenary", "MercenaryBoss" },
			},
			{
				from = 14,
				to = 18,
				team = { "AlienSoldier", "AlienSoldier", "AlienSoldier", "AlienSoldier", "AlienBoss" },
			},
		},
		friends = { "Survivor", "Survivor", "Survivor" },
		perWorld = { hp = 0.07, damage = 0.045 }, -- added per world after the first
		brain = {
			tick = 0.2,
			sleep = 240, -- nobody this close: they stand still and do not think
			sightCone = 150, -- degrees, before the fight starts
			sightNight = 0.65,
			crouchSight = 0.6, -- a crouched player is noticed from this share of the range
			infectedSight = 85,
			loseAfter = 6, -- seconds without seeing anybody before the search ends
			patrol = 20, -- wander radius around the post
			tellRange = 80, -- a comrade this close hears about the enemy
			coverSearch = { 7, 13, 20 }, -- rings (studs)
			coverEvery = 5, -- seconds between two cover searches
			coverLow = 1.6, -- heights checked against the enemy: hidden here ...
			coverHigh = 5.4, -- ... and able to shoot over it here
			falloff = 0.42, -- accuracy lost at full range
			moving = 0.24, -- accuracy lost against somebody running
			crouched = 0.12,
			least = 0.04,
			aimers = 2, -- this many shoot at one player in earnest; the others only keep heads down
			suppress = 0.25, -- their share of the accuracy
			warmup = 3, -- seconds of a fight until the aim is at its best
			warmupFrom = 0.3,
			vehicleShare = 0.35, -- of the damage goes through to an occupied vehicle
			zombieMult = 2.2, -- bullets of people hurt infected this much more
			noise = 80, -- how far their shots call the infected
			strafe = { 5, 11 },
		},
		-- survivors who came along with a player
		company = {
			max = 2, -- per player
			total = 8, -- on the whole server
			seconds = 600,
			follow = 12, -- keeps within
			catchUp = 110, -- further away: steps out of cover right behind the player
			down = 14, -- seconds on one knee before getting up again
			regen = 9, -- hp per second when nothing is near
		},
		tuck = { 0.32, 0.12 }, -- shoulders moved in and up (studs at scale 1), see HumanService straighten
		camp = { wake = 150, sleepRange = 250, sleepAfter = 12, rest = 540, spread = 16 },
	},
}
