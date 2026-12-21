--!strict
-- Classes and skill trees: 6 classes × 3 branches × 5 tiers. Fictional bonuses. A node's value is applied per tier
-- owned: mult stats multiply (1 + value × tiers), add stats add (value × tiers). Tier n of a branch requires tier n-1.
-- Points: Progression grants pointsPerLevel each level-up. Respec costs credits. Class switch is free at the Barracks.
local data: any = {
	pointsPerLevel = 1,
	-- Q ability per class (server: AbilityService). cooldown in seconds; all values fictional.
	abilities = {
		Assault = { id = "rush", cooldown = 45, duration = 6, speedMult = 1.25, nameKey = "ability.rush" },
		Medic = { id = "triage", cooldown = 60, radius = 18, heal = 35, nameKey = "ability.triage" },
		Engineer = {
			id = "fieldRepair",
			cooldown = 60,
			radius = 20,
			hpFrac = 0.2,
			fuelFrac = 0,
			nameKey = "ability.fieldRepair",
		},
		Marksman = {
			id = "mark",
			cooldown = 40,
			radius = 90,
			duration = 8,
			maxMarks = 20,
			nameKey = "ability.mark",
		},
		Pilot = {
			id = "refuel",
			cooldown = 60,
			radius = 20,
			hpFrac = 0,
			fuelFrac = 0.3,
			nameKey = "ability.refuel",
		},
		Heavy = { id = "resupply", cooldown = 60, radius = 18, ammoFrac = 0.35, nameKey = "ability.resupply" },
	},
	respecCost = 500,
	classes = {
		Assault = {
			nameKey = "class.Assault",
			branches = {
				{ id = "drills", stat = "ReloadMult", kind = "mult", value = -0.04 },
				{ id = "control", stat = "RecoilMult", kind = "mult", value = -0.03 },
				{ id = "mobility", stat = "SpeedMult", kind = "mult", value = 0.015 },
			},
		},
		Medic = {
			nameKey = "class.Medic",
			branches = {
				{ id = "triage", stat = "ReviveMult", kind = "mult", value = -0.08 },
				{ id = "pharma", stat = "HealMult", kind = "mult", value = 0.06 },
				{ id = "aura", stat = "HealAura", kind = "add", value = 0.6 }, -- hp/s to nearby squadmates
			},
		},
		Engineer = {
			nameKey = "class.Engineer",
			branches = {
				{ id = "mechanic", stat = "RepairMult", kind = "mult", value = 0.1 },
				{ id = "turrets", stat = "SentryMult", kind = "mult", value = 0.1 },
				{ id = "salvage", stat = "ScrapMult", kind = "mult", value = 0.06 },
			},
		},
		Marksman = {
			nameKey = "class.Marksman",
			branches = {
				{ id = "steady", stat = "SpreadMult", kind = "mult", value = -0.05 },
				{ id = "ghost", stat = "NoiseMult", kind = "mult", value = -0.06 },
				{ id = "precision", stat = "HeadshotMult", kind = "mult", value = 0.04 },
			},
		},
		Pilot = {
			nameKey = "class.Pilot",
			branches = {
				{ id = "economy", stat = "FuelMult", kind = "mult", value = -0.06 },
				{ id = "airframe", stat = "AirArmor", kind = "add", value = 0.03 },
				{ id = "startup", stat = "SpoolMult", kind = "mult", value = -0.08 },
			},
		},
		Heavy = {
			nameKey = "class.Heavy",
			branches = {
				{ id = "bandolier", stat = "AmmoCapMult", kind = "mult", value = 0.08 },
				{ id = "plates", stat = "ArmorBonus", kind = "add", value = 6 },
				{ id = "mule", stat = "LoadMult", kind = "mult", value = -0.05 },
			},
		},
	},
	tiers = 5,
}
-- flat node list for validation/UI: id = Class.branch.tier
data.nodes = {}
for cls, c in data.classes do
	for _, b in c.branches do
		for t = 1, data.tiers do
			data.nodes[cls .. "." .. b.id .. "." .. t] =
				{ class = cls, branch = b.id, tier = t, cost = t <= 2 and 1 or (t <= 4 and 2 or 3) }
		end
	end
end
return {
	schema = {
		pointsPerLevel = "number",
		respecCost = "number",
		abilities = "table",
		classes = "table",
		tiers = "number",
		nodes = "table",
	},
	data = data,
}
