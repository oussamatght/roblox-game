--!strict
-- Fort Sentinel tech tree. Each upgrade has tiers; cost = credits + scrap + tokens per tier. requires = other upgrade id + tier.
return {
	schema = {
		_each = {
			nameKey = "string",
			descKey = "string",
			maxTier = "number",
			cost = "table",
			level = "number",
			requires = "table?",
		},
	},
	data = {
		armory = {
			nameKey = "up.armory",
			descKey = "up.armory.d",
			maxTier = 4,
			level = 1,
			cost = {
				credits = { 800, 2500, 7000, 16000 },
				scrap = { 20, 60, 150, 300 },
				tokens = { 0, 0, 2, 4 },
			},
		},
		garage = {
			nameKey = "up.garage",
			descKey = "up.garage.d",
			maxTier = 3,
			level = 8,
			cost = { credits = { 3000, 9000, 24000 }, scrap = { 80, 200, 450 }, tokens = { 0, 1, 3 } },
		},
		medical = {
			nameKey = "up.medical",
			descKey = "up.medical.d",
			maxTier = 3,
			level = 3,
			cost = { credits = { 600, 2200, 6500 }, scrap = { 15, 50, 120 }, tokens = { 0, 0, 1 } },
		},
		radio = {
			nameKey = "up.radio",
			descKey = "up.radio.d",
			maxTier = 3,
			level = 5,
			cost = { credits = { 1000, 3500, 9000 }, scrap = { 30, 90, 200 }, tokens = { 0, 1, 2 } },
		},
		defenses = {
			nameKey = "up.defenses",
			descKey = "up.defenses.d",
			maxTier = 3,
			level = 6,
			requires = { radio = 1 },
			cost = { credits = { 1500, 5000, 12000 }, scrap = { 60, 150, 320 }, tokens = { 0, 1, 2 } },
		},
		workshop = {
			nameKey = "up.workshop",
			descKey = "up.workshop.d",
			maxTier = 3,
			level = 4,
			cost = { credits = { 700, 2600, 7500 }, scrap = { 25, 80, 180 }, tokens = { 0, 0, 2 } },
		},
		range = {
			nameKey = "up.range",
			descKey = "up.range.d",
			maxTier = 2,
			level = 2,
			cost = { credits = { 400, 1800 }, scrap = { 10, 40 }, tokens = { 0, 0 } },
		},
		mess = {
			nameKey = "up.mess",
			descKey = "up.mess.d",
			maxTier = 3,
			level = 3,
			cost = { credits = { 500, 2000, 6000 }, scrap = { 10, 40, 100 }, tokens = { 0, 0, 1 } },
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		for id, u in d do
			for _, k in { "credits", "scrap", "tokens" } do
				if #u.cost[k] ~= u.maxTier then
					table.insert(errs, string.format("%s: cost.%s needs %d entries", id, k, u.maxTier))
				end
			end
			for req in u.requires or {} do
				if not d[req] then
					table.insert(errs, id .. ": unknown requirement " .. req)
				end
			end
		end
		return errs
	end,
}
