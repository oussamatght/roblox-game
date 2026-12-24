--!strict
-- Phase E61: build your own base. Marked plots inside Fort Sentinel ("yard") and in front of its gate ("field") take a
-- structure of your choice. You pay, a building site appears, and every hammer blow raises more of it; each structure
-- has three levels with its own look. Field structures fight and get attacked during a Gate Assault, yard structures
-- are smashed when the gate is breached; what falls leaves a wreck you can rebuild for part of the price.
-- Coordinates are zone-A local (the gate is at x 0, z 180); yaw in degrees, a structure's front is its local -Z.
-- Models: Shared/Models/FortStructures. Rules: Shared/Logic/FortBuild. Service: FortBuildService.
return {
	schema = {
		maxLevel = "number",
		reach = "number",
		plots = "table",
		kinds = "table",
		order = "table",
		work = "table",
		crew = "table",
		repair = "table",
		rebuildShare = "number",
		refundShare = "number",
		siege = "table",
		breach = "table",
		tick = "number",
		fx = "table",
	},
	data = {
		maxLevel = 3,
		reach = 24, -- studs from the plot centre to use its board
		plots = {
			-- old = what stood here once: its wreck lies on the plot from the start and is cheap to rebuild
			yard1 = { x = -50, z = -100, yaw = 180, type = "yard", old = "power" },
			yard2 = { x = 50, z = -100, yaw = 180, type = "yard" },
			yard3 = { x = -50, z = -12, yaw = 180, type = "yard" },
			yard4 = { x = 150, z = 32, yaw = 90, type = "yard" },
			yard5 = { x = 150, z = -46, yaw = 90, type = "yard" },
			yard6 = { x = 30, z = 66, yaw = 180, type = "yard" },
			field1 = { x = -28, z = 207, yaw = 180, type = "field", old = "tower" },
			field2 = { x = 28, z = 207, yaw = 180, type = "field" },
			field3 = { x = -51, z = 205, yaw = 180, type = "field" },
			field4 = { x = 51, z = 205, yaw = 180, type = "field" },
			field5 = { x = -74, z = 202, yaw = 180, type = "field" },
			field6 = { x = 74, z = 202, yaw = 180, type = "field" },
		},
		-- cards in this order on the Build screen
		order = {
			"power",
			"crew",
			"greenhouse",
			"recycler",
			"foundry",
			"kennel",
			"hall",
			"spikes",
			"tower",
			"flame",
			"tesla",
			"mortar",
		},
		-- level = player level needed; every list holds one value per structure level
		kinds = {
			power = {
				type = "yard",
				level = 1,
				credits = { 250, 700, 1800 },
				scrap = { 10, 30, 70 },
				hp = { 700, 1100, 1600 },
				boost = { 0.1, 0.2, 0.3 }, -- all field weapons hit this much harder
				one = true, -- one per base is enough: a second would do nothing
			},
			crew = {
				type = "yard",
				level = 1,
				credits = { 200, 600, 1500 },
				scrap = { 10, 25, 60 },
				hp = { 600, 900, 1300 },
				workEvery = { 7, 5, 3 }, -- seconds per hammer blow the engineers add on every site
				mend = { 0.004, 0.007, 0.012 }, -- share of its health every structure regains per second in peace
				one = true,
			},
			greenhouse = {
				type = "yard",
				level = 2,
				credits = { 300, 800, 2000 },
				scrap = { 8, 25, 60 },
				hp = { 400, 600, 900 },
				yields = { what = "CANNED_FOOD", every = { 300, 220, 150 }, cap = { 3, 5, 8 } },
			},
			recycler = {
				type = "yard",
				level = 3,
				credits = { 400, 1000, 2600 },
				scrap = { 5, 20, 50 },
				hp = { 700, 1000, 1500 },
				yields = { what = "scrap", every = { 60, 40, 25 }, cap = { 20, 40, 70 } },
			},
			foundry = {
				type = "yard",
				level = 4,
				credits = { 450, 1200, 3000 },
				scrap = { 15, 40, 90 },
				hp = { 700, 1000, 1500 },
				-- one charge refills this share of the reserve of both your guns
				yields = { what = "ammo", every = { 260, 200, 140 }, cap = { 1, 2, 3 }, share = 0.5 },
			},
			kennel = {
				type = "yard",
				level = 2,
				credits = { 250, 700, 1600 },
				scrap = { 5, 15, 40 },
				hp = { 400, 600, 900 },
				warn = { 10, 20, 30 }, -- the dogs smell them: more seconds before a Gate Assault
				one = true,
			},
			hall = {
				type = "yard",
				level = 5,
				credits = { 500, 1500, 4000 },
				scrap = { 10, 30, 80 },
				hp = { 900, 1300, 2000 },
				morale = { 0.1, 0.2, 0.35 }, -- more credits for every assault wave held
				statues = { 1, 3, 5 }, -- stone figures of bosses you have beaten
				one = true,
			},
			spikes = {
				type = "field",
				level = 1,
				credits = { 150, 450, 1200 },
				scrap = { 10, 30, 70 },
				hp = { 1200, 2000, 3200 },
				attack = { kind = "touch", damage = { 7, 12, 20 }, every = 0.5, range = 11 },
			},
			tower = {
				type = "field",
				level = 1,
				credits = { 350, 900, 2400 },
				scrap = { 15, 35, 80 },
				hp = { 900, 1500, 2400 },
				attack = {
					kind = "shot",
					damage = { 16, 18, 22 },
					every = { 1.1, 0.7, 0.45 },
					range = 85,
					y = 15,
				},
			},
			flame = {
				type = "field",
				level = 4,
				credits = { 400, 1100, 2800 },
				scrap = { 15, 40, 90 },
				hp = { 900, 1400, 2200 },
				-- burns in front for `burn` seconds, then rests
				attack = {
					kind = "flame",
					damage = { 9, 14, 20 },
					every = 0.4,
					range = 20,
					burn = 3,
					rest = 4,
				},
			},
			tesla = {
				type = "field",
				level = 7,
				credits = { 700, 1800, 4500 },
				scrap = { 25, 60, 140 },
				hp = { 800, 1300, 2000 },
				needs = "power", -- needs a standing power house
				attack = {
					kind = "chain",
					damage = { 34, 46, 60 },
					every = 3.2,
					range = 45,
					y = 12,
					links = { 3, 4, 6 },
					jump = 18,
				},
			},
			mortar = {
				type = "field",
				level = 6,
				credits = { 600, 1600, 4000 },
				scrap = { 20, 50, 120 },
				hp = { 900, 1400, 2200 },
				attack = {
					kind = "shell",
					damage = { 60, 75, 95 },
					every = { 9, 7, 5 },
					range = 130,
					min = 30,
					radius = 11,
					flight = 1.6,
				},
			},
		},
		work = {
			blows = { 5, 7, 9 }, -- hammer blows to finish each level
			blowEvery = 0.45, -- a player cannot hammer faster than this
			hold = 0.5, -- seconds the prompt is held per blow
			start = 0.12, -- share that stands as soon as you pay
			upgradeStart = 0.5, -- an upgrade keeps half of the old structure standing
			rebuildStart = 0.3,
			xp = 4, -- per blow
		},
		crew = { everyAlone = 20 }, -- without an engineers' hut a site still gets one blow this often
		repair = {
			share = 0.12, -- health per hammer blow
			scrap = { 1, 2, 3 }, -- per blow, by level
			below = 0.985, -- a structure with less health than this can be repaired
		},
		rebuildShare = 0.4, -- a wreck is rebuilt at its level for this share of everything it cost
		refundShare = 0.35, -- back when you take a structure down (below rebuildShare, or wrecks would earn money)
		siege = {
			share = 0.55, -- share of an assault wave that goes for the field structures first
			radius = 11, -- how close they come to hit one (structures are 16 wide)
			-- a strong base draws bigger waves (and better pay): each level of each standing field structure adds this share
			draw = 0.08,
			drawMax = 1.2,
			payShare = 0.6, -- share of the growth added to the pay
		},
		breach = { share = 0.6, damage = { 0.35, 0.9 } }, -- yard structures hit when the gate falls, and how hard
		tick = 0.2,
		fx = { range = 260, dogRange = 90, smokeBelow = 0.5, barBelow = 0.985 },
	},
	validate = function(d: any): { string }
		local errs = {}
		for id, k in d.kinds do
			for _, f in { "credits", "scrap", "hp" } do
				if #k[f] ~= d.maxLevel then
					table.insert(errs, id .. "." .. f .. " needs one value per level")
				end
			end
			if not table.find(d.order, id) then
				table.insert(errs, id .. " is missing in order")
			end
		end
		if d.refundShare >= d.rebuildShare then
			table.insert(errs, "refundShare must stay below rebuildShare")
		end
		for id, p in d.plots do
			if p.old and (not d.kinds[p.old] or d.kinds[p.old].type ~= p.type) then
				table.insert(errs, id .. ": wrong old structure")
			end
		end
		return errs
	end,
}
