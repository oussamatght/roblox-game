--!strict
-- Phase E10: client-side immersion tuning. Footsteps (surface categories, cadence, prints and splashes), wind,
-- wildlife (crows, rats) and interior lights. Sound ids live in Config/Audio (footsteps / world); empty = silent.
return {
	schema = {
		surfaces = "table",
		footsteps = "table",
		wind = "table",
		crows = "table",
		rats = "table",
		interior = "table",
	},
	data = {
		-- Enum.Material name -> footstep category (anything not listed is "hard")
		surfaces = {
			Concrete = "hard",
			Asphalt = "hard",
			Brick = "hard",
			Cobblestone = "hard",
			Pavement = "hard",
			Slate = "hard",
			Rock = "hard",
			Basalt = "hard",
			Granite = "hard",
			Marble = "hard",
			Limestone = "hard",
			SmoothPlastic = "hard",
			Plastic = "hard",
			Metal = "metal",
			DiamondPlate = "metal",
			CorrodedMetal = "metal",
			Foil = "metal",
			Wood = "wood",
			WoodPlanks = "wood",
			Ground = "dirt",
			Mud = "dirt",
			Fabric = "dirt",
			Grass = "grass",
			LeafyGrass = "grass",
			Sand = "sand",
			Salt = "sand",
			Sandstone = "sand",
			Snow = "snow",
			Glacier = "snow",
			Ice = "snow",
			Water = "water",
		},
		footsteps = {
			stride = 4.2, -- studs travelled per step while walking (shorter when crouched, longer sprinting)
			crouchStride = 0.75,
			sprintStride = 1.3,
			minSpeed = 2, -- below this horizontal speed no steps
			hearRange = 70, -- other players' steps are played/printed within this range
			volume = { walk = 0.35, crouch = 0.12, sprint = 0.6 },
			prints = { snow = true, sand = true, dirt = true }, -- categories that leave footprints
			printLife = 30, -- seconds before a print fades out
			maxPrints = 48,
			splash = { water = true }, -- categories (and wading in hazard water) that splash
		},
		wind = {
			weather = { Clear = 6, Fog = 3, Rain = 14, Storm = 30 }, -- GlobalWind strength (studs/s)
			zone = { A = 0.8, B = 0.7, C = 1, D = 1, E = 1.4, F = 0, G = 1.1, H = 1.8 }, -- zone multiplier (F is underground)
			gust = 0.35, -- +/- share of strength over a gust cycle
			gustPeriod = 9,
			debris = 18, -- debris particles per second at strength 10 (outdoors only)
		},
		crows = {
			zones = { "B", "C", "D", "E", "G" },
			flocks = 3, -- active flocks around the camera
			perFlock = 5,
			spawnMin = 80, -- flock centres spawn this far from the camera...
			spawnMax = 220, -- ...but not further
			radius = 14, -- circling radius
			height = { 22, 38 },
			flushRange = 26, -- a player this close (or any shot in range) flushes the flock
			despawn = 320,
			respawn = 25, -- seconds before a flushed flock is replaced
		},
		rats = {
			zones = { "B", "C" },
			nightOnly = true,
			count = 6,
			range = { 18, 55 }, -- they scurry around this far from the camera
			speed = 16,
			flee = 9,
		},
		interior = {
			poweredZones = { "A" }, -- always powered (Fort Sentinel)
			gridZones = { "B", "C" }, -- powered once the Substation is restored (workspace attribute GridPower)
			dead = 0.5, -- share of unpowered bulbs that are dead...
			flicker = 0.32, -- ...flicker (the rest glow red on emergency batteries)
			color = { 255, 236, 200 },
			emergency = { 190, 40, 30 },
			brightness = 0.9,
			emergencyBrightness = 0.45,
			flickerRange = 90,
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		local i = d.interior
		if i.dead + i.flicker > 1 then
			table.insert(errs, "interior.dead + interior.flicker must be <= 1")
		end
		local known = {
			hard = true,
			metal = true,
			wood = true,
			dirt = true,
			grass = true,
			sand = true,
			snow = true,
			water = true,
		}
		for mat, cat in d.surfaces do
			if not known[cat] then
				table.insert(errs, "surfaces." .. mat .. ": unknown category " .. tostring(cat))
			end
		end
		return errs
	end,
}
