--!strict
-- Phase E4: Fort Sentinel base development. Gate defenses + Gate Assault siege, comms room intel, training area
-- (range drill + obstacle course) and the per-tier decorations that make upgrades visible. Coordinates are zone-A
-- local (x, z); the gate is on +Z at z = Fort.size / 2.
return {
	schema = {
		tiers = "table",
		slots = "table",
		siege = "table",
		comms = "table",
		drill = "table",
		course = "table",
		decor = "table",
	},
	data = {
		-- defenses upgrade tier -> what the gate gets. The fort is shared, so the BEST tier among players present counts.
		-- Sentries SUPPORT the defenders: ranges stop well short of the spawn band (gate z 180 + spawnMin 90) and the
		-- total DPS (tier 3: 4 x 27.5) cannot clear a wave alone before it reaches the barricade (playtest-tuned, E4).
		tiers = {
			[0] = { slots = {}, damage = 0, rpm = 0, range = 0, searchlights = false },
			[1] = { slots = { "gateL", "gateR" }, damage = 10, rpm = 90, range = 70, searchlights = false },
			[2] = {
				slots = { "gateL", "gateR", "wallL", "wallR" },
				damage = 12,
				rpm = 100,
				range = 78,
				searchlights = false,
			},
			[3] = {
				slots = { "gateL", "gateR", "wallL", "wallR" },
				damage = 15,
				rpm = 110,
				range = 85,
				searchlights = true,
			},
		},
		-- turret positions: x, z, y (height of the mount)
		slots = {
			gateL = { x = -60, z = 166, y = 0.4 },
			gateR = { x = 60, z = 166, y = 0.4 },
			wallL = { x = -22, z = 180, y = 16.4 },
			wallR = { x = 22, z = 180, y = 16.4 },
		},
		siege = {
			firstDelay = 480, -- seconds after the server starts before the first assault can happen
			interval = 1500, -- minimum seconds between assaults
			nightOnly = true,
			warnSeconds = 20, -- warning before the first wave...
			warnPerRadioTier = 20, -- ...plus this per comms (radio) tier of the best player present
			gateHp = 2500,
			gateHpPerDefenseTier = 750,
			spawnMin = 90, -- spawn distance outside the gate
			spawnMax = 140,
			spawnSpread = 70, -- half-width across the gate axis
			waveGap = 18,
			maxPerType = 20, -- a strong base (E61) draws bigger waves; the zombie cap stays the limit
			waves = {
				{ Walker = 8, Runner = 2 },
				{ Walker = 10, Runner = 4, Brute = 1 },
				{ Walker = 10, Runner = 5, Armored = 2, Brute = 1 },
			},
			rewardCredits = 120, -- per wave cleared, to every player inside the fort
			rewardXp = 60,
			attackRadius = 9, -- zombies within this of the gate front hit the gate
			breachLoss = 0.5, -- when breached, players lose nothing; rewards for remaining waves are forfeited
		},
		comms = {
			intelTier = 1, -- zone activity + current world event
			bossTier = 2, -- live boss locations
			dropTier = 3, -- request a supply beacon
			dropCooldown = 1200,
		},
		drill = {
			seconds = 45,
			eliteTier = 2, -- range upgrade tier that unlocks the elite drill (faster targets, double headshot score)
			eliteSpeedMult = 1.8,
			minScore = 12, -- score needed for the reward
			rewardXp = 40,
			rewardCredits = 50,
			rewardCooldown = 600,
		},
		-- obstacle course (training area): checkpoints in order; laser bars must be passed crouched
		course = {
			start = { x = -30, z = 150 },
			checkpoints = {
				{ x = -45, z = 150 },
				{ x = -60, z = 150 },
				{ x = -75, z = 140 },
				{ x = -75, z = 118 },
				{ x = -60, z = 108 },
				{ x = -40, z = 108 },
			},
			radius = 6,
			lasers = { { x = -67.5, z = 145, seg = 3 }, { x = -75, z = 121.5, seg = 4 } }, -- crouch under these; seg = route segment (1 = start->cp1)
			laserPenalty = 3,
			timeout = 120,
			par = 35, -- seconds; finishing under par earns the reward
			rewardXp = 30,
			rewardCooldown = 600,
		},
		-- which world object shows each upgrade's tier (facility building id from Config.Fort, or a special anchor)
		decor = {
			armory = { facility = "armory", color = { 200, 70, 50 } },
			garage = { facility = "garage", color = { 200, 160, 40 } },
			medical = { facility = "medical", color = { 210, 50, 50 } },
			radio = { facility = "radio", color = { 70, 150, 210 } },
			workshop = { facility = "workshop", color = { 200, 120, 40 } },
			mess = { facility = "mess", color = { 120, 170, 80 } },
			range = { anchor = { x = -156, z = 160 }, color = { 235, 160, 30 } },
			defenses = { anchor = { x = -40, z = 166 }, color = { 90, 110, 70 } },
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		for t = 0, 3 do
			local tier = d.tiers[t]
			if not tier then
				table.insert(errs, "missing defense tier " .. t)
			else
				for _, s in tier.slots do
					if not d.slots[s] then
						table.insert(errs, "tier " .. t .. ": unknown slot " .. s)
					end
				end
			end
		end
		if #d.course.checkpoints < 2 then
			table.insert(errs, "course needs at least 2 checkpoints")
		end
		return errs
	end,
}
