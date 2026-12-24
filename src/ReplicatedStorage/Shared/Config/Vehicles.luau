--!strict
-- Ground vehicles (fictional numbers). class: wheeled | tracked | bike. Speeds in studs/s, turn in rad/s.
-- seats: role + offset from hull centre {x,y,z}. turret: gun config used by VehicleService (server authority).
-- components: share of incoming damage routed to each component (weights) and its own hp.
local data: any = {
	-- E15b driving camera: behind and above the vehicle, looking down the road. dist = max(length * distMult, minDist),
	-- height = max(vehicle height * liftMult, liftMin); the camera looks `lookAhead` studs ahead of the vehicle.
	chaseCam = {
		distMult = 1.5,
		minDist = 16,
		liftMult = 1.1,
		liftMin = 5,
		lookAhead = 40,
		pitchMin = -55,
		pitchMax = 20,
		airDistMult = 1.6, -- helicopters and planes sit further back
		aimReach = 600, -- crosshair ray length for turret / pilot-gun aiming
		-- E52: without a look around for followAfter seconds the camera comes back behind a moving vehicle
		followAfter = 1.1,
		followSpeed = 8,
		followRate = 3.2,
		speedFov = 14, -- degrees wider at top speed
		speedDist = 0.16, -- ... and this share further back
		bump = 9, -- how fast the camera follows bumps up and down (lower = calmer)
		bumpMax = 1.6,
	},
	shells = {
		Standard = { nameKey = "vammo.Standard", damage = 260, radius = 8, ammo = "shell" },
		HeavyImpact = {
			nameKey = "vammo.HeavyImpact",
			damage = 520,
			radius = 5,
			ammo = "shell",
			reloadMult = 1.4,
			plateBreaker = true,
		},
		Smoke = { nameKey = "vammo.Smoke", damage = 0, radius = 18, ammo = "shell", smoke = 20 },
	},
	vehicles = {
		-- civilian vehicles (Phase E5): found/bought cars for getting around, no armour or guns. style picks the body
		-- builder, trunk = storage slots (saved per vehicle type), parking = can be called to any road parking lot.
		SEDAN = {
			nameKey = "veh.SEDAN",
			class = "wheeled",
			style = "sedan",
			price = 900,
			level = 1,
			garageTier = 0,
			hp = 450,
			armor = 0,
			maxSpeed = 88,
			reverse = 22,
			accel = 34,
			turn = 1.9,
			fuel = 60,
			burn = 0.3,
			crush = 40,
			size = { 6, 4, 13 },
			color = "CivBlue",
			ride = 2.1,
			trunk = 6,
			parking = true,
			seats = {
				{ role = "Driver", offset = { -1.2, -0.1, -0.5 } },
				{ role = "Passenger", offset = { 1.2, -0.1, -0.5 } },
				{ role = "Passenger", offset = { -1.2, -0.1, 2.0 } },
				{ role = "Passenger", offset = { 1.2, -0.1, 2.0 } },
			},
			components = {
				wheels = { weight = 3, hp = 140 },
				engine = { weight = 2, hp = 160 },
				fuelTank = { weight = 1, hp = 90 },
			},
		},
		PICKUP = {
			nameKey = "veh.PICKUP",
			class = "wheeled",
			style = "pickup",
			price = 1600,
			level = 2,
			garageTier = 0,
			hp = 700,
			armor = 0.05,
			maxSpeed = 80,
			reverse = 22,
			accel = 28,
			turn = 1.6,
			fuel = 80,
			burn = 0.38,
			crush = 70,
			size = { 7, 5, 16 },
			color = "CivCream",
			ride = 2.5,
			trunk = 12,
			parking = true,
			openSeats = { 3, 4 }, -- E47: riders in these seats are seen, the others are inside
			seats = {
				{ role = "Driver", offset = { -1.4, -0.3, -1.6 } },
				{ role = "Passenger", offset = { 1.4, -0.3, -1.6 } },
				{ role = "Passenger", offset = { -2.2, 1.4, 4.2 } },
				{ role = "Passenger", offset = { 2.2, 1.4, 4.2 } },
			},
			components = {
				wheels = { weight = 3, hp = 200 },
				engine = { weight = 2, hp = 220 },
				fuelTank = { weight = 1, hp = 120 },
			},
		},
		SCOUT = {
			nameKey = "veh.SCOUT",
			class = "bike",
			price = 1800,
			level = 4,
			garageTier = 0,
			hp = 260,
			armor = 0,
			maxSpeed = 95,
			reverse = 20,
			accel = 45,
			turn = 2.4,
			fuel = 40,
			burn = 0.35,
			crush = 30,
			size = { 2, 3, 7 },
			color = "DarkOlive",
			ride = 2.2,
			parking = true,
			openSeats = { 1, 2 }, -- E47: riders in these seats are seen, the others are inside
			seats = {
				{ role = "Driver", offset = { 0, 2.2, 0.6 } },
				{ role = "Passenger", offset = { 0, 2.4, 2.2 } },
			},
			components = {
				wheels = { weight = 3, hp = 100 },
				engine = { weight = 2, hp = 120 },
				fuelTank = { weight = 1, hp = 60 },
			},
		},
		WOLFHOUND = {
			nameKey = "veh.WOLFHOUND",
			class = "wheeled",
			price = 5200,
			level = 6,
			garageTier = 0,
			hp = 900,
			armor = 0.25,
			maxSpeed = 78,
			reverse = 25,
			accel = 30,
			turn = 1.6,
			fuel = 90,
			burn = 0.4,
			crush = 90,
			size = { 8, 5, 15 },
			color = "Olive",
			ride = 2.6,
			trunk = 4,
			openSeats = { 2 }, -- E47: riders in these seats are seen, the others are inside
			seats = {
				{ role = "Driver", offset = { -1.6, 3.2, -1.5 } },
				{ role = "Gunner", offset = { 0, 5.4, 1.5 } },
				{ role = "Passenger", offset = { 1.6, 3.2, -1.5 } },
				{ role = "Passenger", offset = { 1.6, 3.2, 2 } },
			},
			turret = {
				kind = "mg",
				damage = 34,
				rpm = 520,
				spread = 1.2,
				range = 450,
				yawSpeed = 3.5,
				pitchMin = -10,
				pitchMax = 40,
				mag = 100,
				ammo = "heavy",
				reload = 4.5,
				height = 6.6,
			},
			components = {
				wheels = { weight = 3, hp = 260 },
				engine = { weight = 3, hp = 320 },
				turretRing = { weight = 1, hp = 200 },
				fuelTank = { weight = 1, hp = 160 },
			},
		},
		MULE = {
			nameKey = "veh.MULE",
			class = "wheeled",
			price = 3600,
			level = 5,
			garageTier = 0,
			hp = 1200,
			armor = 0.15,
			maxSpeed = 60,
			reverse = 18,
			accel = 18,
			turn = 1.1,
			fuel = 140,
			burn = 0.5,
			crush = 110,
			size = { 9, 7, 22 },
			color = "Khaki",
			ride = 2.8,
			trunk = 16,
			seats = {
				{ role = "Driver", offset = { -1.8, 4.4, -7 } },
				{ role = "Passenger", offset = { 1.8, 4.4, -7 } },
				{ role = "Passenger", offset = { -2.5, 4.6, 3 } },
				{ role = "Passenger", offset = { 2.5, 4.6, 3 } },
			},
			components = {
				wheels = { weight = 3, hp = 320 },
				engine = { weight = 3, hp = 380 },
				fuelTank = { weight = 2, hp = 200 },
			},
		},
		BASTION = {
			nameKey = "veh.BASTION",
			class = "wheeled",
			price = 17000,
			level = 12,
			garageTier = 1,
			hp = 2600,
			armor = 0.45,
			maxSpeed = 62,
			reverse = 20,
			accel = 20,
			turn = 1.0,
			fuel = 160,
			burn = 0.6,
			crush = 160,
			size = { 10, 7, 22 },
			color = "DarkOlive",
			ride = 2.6,
			openSeats = { 2 }, -- E47: riders in these seats are seen, the others are inside
			seats = {
				{ role = "Driver", offset = { -2, 4.5, -7 } },
				{ role = "Gunner", offset = { 0, 7.6, -1 } },
				{ role = "Commander", offset = { 2, 4.5, -7 } },
				{ role = "Passenger", offset = { -2.6, 4.2, 2 } },
				{ role = "Passenger", offset = { 2.6, 4.2, 2 } },
				{ role = "Passenger", offset = { -2.6, 4.2, 6 } },
				{ role = "Passenger", offset = { 2.6, 4.2, 6 } },
			},
			turret = {
				kind = "mg",
				damage = 42,
				rpm = 450,
				spread = 1,
				range = 500,
				yawSpeed = 2.6,
				pitchMin = -8,
				pitchMax = 35,
				mag = 150,
				ammo = "heavy",
				reload = 5,
				height = 8.6,
			},
			components = {
				wheels = { weight = 3, hp = 600 },
				engine = { weight = 3, hp = 700 },
				turretRing = { weight = 1, hp = 400 },
				fuelTank = { weight = 1, hp = 380 },
			},
		},
		COBRA = {
			nameKey = "veh.COBRA",
			class = "tracked",
			price = 32000,
			level = 16,
			garageTier = 2,
			hp = 3600,
			armor = 0.55,
			maxSpeed = 52,
			reverse = 16,
			accel = 16,
			turn = 0.9,
			fuel = 180,
			burn = 0.75,
			crush = 220,
			size = { 11, 7, 20 },
			color = "Olive",
			ride = 1.8,
			seats = {
				{ role = "Driver", offset = { -2.2, 4.2, -6 } },
				{ role = "Gunner", offset = { 0, 7.8, 0 } },
				{ role = "Commander", offset = { 1.6, 7.8, 1.5 } },
				{ role = "Passenger", offset = { -2.5, 4.2, 5 } },
				{ role = "Passenger", offset = { 2.5, 4.2, 5 } },
			},
			-- E15b coaxial hull gun (right click): reaches zombies inside the cannon's dead zone
			hullGun = { damage = 26, rpm = 500, spread = 1.5, range = 300, cone = 80, mag = 200, reload = 6 },
			turret = {
				kind = "cannon",
				rpm = 150,
				range = 600,
				yawSpeed = 1.6,
				pitchMin = -8,
				pitchMax = 30,
				mag = 6,
				ammo = "shell",
				reload = 3.2,
				height = 8.4,
				shells = { "Standard", "HeavyImpact", "Smoke" },
			},
			components = {
				tracks = { weight = 3, hp = 900 },
				engine = { weight = 2, hp = 900 },
				turretRing = { weight = 1, hp = 600 },
				ammoRack = { weight = 1, hp = 500 },
				fuelTank = { weight = 1, hp = 500 },
			},
		},
		TITAN = {
			nameKey = "veh.TITAN",
			class = "tracked",
			price = 55000,
			level = 22,
			garageTier = 3,
			hp = 6000,
			armor = 0.7,
			maxSpeed = 42,
			reverse = 12,
			accel = 12,
			turn = 0.7,
			fuel = 220,
			burn = 1,
			crush = 400,
			size = { 13, 7, 24 },
			color = "DarkOlive",
			ride = 1.6,
			seats = {
				{ role = "Driver", offset = { -2.6, 4, -8 } },
				{ role = "Gunner", offset = { -1.4, 8.4, 0 } },
				{ role = "Commander", offset = { 1.6, 8.6, 0.5 } },
				{ role = "Loader", offset = { 1.4, 6.5, 2 } },
			},
			-- E15b coaxial hull gun (right click): reaches zombies inside the cannon's dead zone
			hullGun = { damage = 26, rpm = 500, spread = 1.5, range = 300, cone = 80, mag = 200, reload = 6 },
			turret = {
				kind = "cannon",
				rpm = 120,
				range = 700,
				yawSpeed = 1.1,
				pitchMin = -6,
				pitchMax = 22,
				mag = 1,
				ammo = "shell",
				reload = 4.2,
				height = 8.6,
				shells = { "Standard", "HeavyImpact", "Smoke" },
			},
			components = {
				tracks = { weight = 3, hp = 1500 },
				engine = { weight = 2, hp = 1500 },
				turretRing = { weight = 1, hp = 1000 },
				ammoRack = { weight = 1, hp = 900 },
				fuelTank = { weight = 1, hp = 900 },
			},
		},
		-- E49 (owner: "add Tiger H1 and Tiger 2 and TAM and German tanks"): historic shapes, fictional numbers
		TIGER1 = {
			nameKey = "veh.TIGER1",
			origin = "german",
			class = "tracked",
			price = 48000,
			level = 20,
			garageTier = 3,
			hp = 5800,
			armor = 0.7,
			maxSpeed = 40,
			reverse = 12,
			accel = 12,
			turn = 0.75,
			fuel = 220,
			burn = 1,
			crush = 380,
			size = { 13, 7, 24 },
			color = "DarkOlive",
			ride = 1.6,
			seats = {
				{ role = "Driver", offset = { -2.6, 4, -8 } },
				{ role = "Gunner", offset = { -1.4, 8.4, 0 } },
				{ role = "Commander", offset = { 1.6, 8.6, 0.5 } },
				{ role = "Loader", offset = { 1.4, 6.5, 2 } },
			},
			-- E15b coaxial hull gun (right click): reaches zombies inside the cannon's dead zone
			hullGun = { damage = 26, rpm = 500, spread = 1.5, range = 300, cone = 80, mag = 200, reload = 6 },
			turret = {
				kind = "cannon",
				rpm = 120,
				range = 760,
				yawSpeed = 1.1,
				pitchMin = -6,
				pitchMax = 22,
				mag = 1,
				ammo = "shell",
				reload = 3.8,
				height = 8.6,
				shells = { "Standard", "HeavyImpact", "Smoke" },
			},
			components = {
				tracks = { weight = 3, hp = 1500 },
				engine = { weight = 2, hp = 1500 },
				turretRing = { weight = 1, hp = 1000 },
				ammoRack = { weight = 1, hp = 900 },
				fuelTank = { weight = 1, hp = 900 },
			},
		},
		TIGER2 = {
			nameKey = "veh.TIGER2",
			origin = "german",
			class = "tracked",
			price = 82000,
			level = 26,
			garageTier = 3,
			hp = 7400,
			armor = 0.76,
			maxSpeed = 35,
			reverse = 12,
			accel = 10,
			turn = 0.62,
			fuel = 220,
			burn = 1,
			crush = 440,
			size = { 13, 7, 24 },
			color = "DarkOlive",
			ride = 1.6,
			seats = {
				{ role = "Driver", offset = { -2.6, 4, -8 } },
				{ role = "Gunner", offset = { -1.4, 8.4, 0 } },
				{ role = "Commander", offset = { 1.6, 8.6, 0.5 } },
				{ role = "Loader", offset = { 1.4, 6.5, 2 } },
			},
			-- E15b coaxial hull gun (right click): reaches zombies inside the cannon's dead zone
			hullGun = { damage = 26, rpm = 500, spread = 1.5, range = 300, cone = 80, mag = 200, reload = 6 },
			turret = {
				kind = "cannon",
				power = 1.35, -- the long gun: shell damage x this
				rpm = 120,
				range = 850,
				yawSpeed = 0.95,
				pitchMin = -6,
				pitchMax = 22,
				mag = 1,
				ammo = "shell",
				reload = 4.4,
				height = 8.6,
				shells = { "Standard", "HeavyImpact", "Smoke" },
			},
			components = {
				tracks = { weight = 3, hp = 1500 },
				engine = { weight = 2, hp = 1500 },
				turretRing = { weight = 1, hp = 1000 },
				ammoRack = { weight = 1, hp = 900 },
				fuelTank = { weight = 1, hp = 900 },
			},
		},
		PANTHER = {
			nameKey = "veh.PANTHER",
			origin = "german",
			class = "tracked",
			price = 38000,
			level = 18,
			garageTier = 3,
			hp = 4700,
			armor = 0.6,
			maxSpeed = 54,
			reverse = 12,
			accel = 17,
			turn = 0.95,
			fuel = 220,
			burn = 1,
			crush = 320,
			size = { 13, 7, 24 },
			color = "DarkOlive",
			ride = 1.6,
			seats = {
				{ role = "Driver", offset = { -2.6, 4, -8 } },
				{ role = "Gunner", offset = { -1.4, 8.4, 0 } },
				{ role = "Commander", offset = { 1.6, 8.6, 0.5 } },
				{ role = "Loader", offset = { 1.4, 6.5, 2 } },
			},
			-- E15b coaxial hull gun (right click): reaches zombies inside the cannon's dead zone
			hullGun = { damage = 26, rpm = 500, spread = 1.5, range = 300, cone = 80, mag = 200, reload = 6 },
			turret = {
				kind = "cannon",
				rpm = 120,
				range = 760,
				yawSpeed = 1.2,
				pitchMin = -6,
				pitchMax = 22,
				mag = 1,
				ammo = "shell",
				reload = 3.3,
				height = 8.6,
				shells = { "Standard", "HeavyImpact", "Smoke" },
			},
			components = {
				tracks = { weight = 3, hp = 1500 },
				engine = { weight = 2, hp = 1500 },
				turretRing = { weight = 1, hp = 1000 },
				ammoRack = { weight = 1, hp = 900 },
				fuelTank = { weight = 1, hp = 900 },
			},
		},
		TAM = {
			nameKey = "veh.TAM",
			class = "tracked",
			price = 30000,
			level = 16,
			garageTier = 3,
			hp = 3700,
			armor = 0.5,
			maxSpeed = 66,
			reverse = 12,
			accel = 22,
			turn = 1.15,
			fuel = 220,
			burn = 1,
			crush = 260,
			size = { 13, 7, 24 },
			color = "DarkOlive",
			ride = 1.6,
			seats = {
				{ role = "Driver", offset = { -2.6, 4, -8 } },
				{ role = "Gunner", offset = { -1.4, 8.4, 0 } },
				{ role = "Commander", offset = { 1.6, 8.6, 0.5 } },
				{ role = "Loader", offset = { 1.4, 6.5, 2 } },
			},
			-- E15b coaxial hull gun (right click): reaches zombies inside the cannon's dead zone
			hullGun = { damage = 26, rpm = 500, spread = 1.5, range = 300, cone = 80, mag = 200, reload = 6 },
			turret = {
				kind = "cannon",
				rpm = 120,
				range = 700,
				yawSpeed = 1.6,
				pitchMin = -6,
				pitchMax = 22,
				mag = 1,
				ammo = "shell",
				reload = 2.9,
				height = 8.6,
				shells = { "Standard", "HeavyImpact", "Smoke" },
			},
			components = {
				tracks = { weight = 3, hp = 1500 },
				engine = { weight = 2, hp = 1500 },
				turretRing = { weight = 1, hp = 1000 },
				ammoRack = { weight = 1, hp = 900 },
				fuelTank = { weight = 1, hp = 900 },
			},
		},
		LEOPARD = {
			nameKey = "veh.LEOPARD",
			origin = "german",
			class = "tracked",
			price = 68000,
			level = 24,
			garageTier = 3,
			hp = 5300,
			armor = 0.64,
			maxSpeed = 62,
			reverse = 12,
			accel = 20,
			turn = 1.05,
			fuel = 220,
			burn = 1,
			crush = 360,
			size = { 13, 7, 24 },
			color = "DarkOlive",
			ride = 1.6,
			seats = {
				{ role = "Driver", offset = { -2.6, 4, -8 } },
				{ role = "Gunner", offset = { -1.4, 8.4, 0 } },
				{ role = "Commander", offset = { 1.6, 8.6, 0.5 } },
				{ role = "Loader", offset = { 1.4, 6.5, 2 } },
			},
			-- E15b coaxial hull gun (right click): reaches zombies inside the cannon's dead zone
			hullGun = { damage = 26, rpm = 500, spread = 1.5, range = 300, cone = 80, mag = 200, reload = 6 },
			turret = {
				kind = "cannon",
				power = 1.15,
				rpm = 120,
				range = 850,
				yawSpeed = 1.5,
				pitchMin = -6,
				pitchMax = 22,
				mag = 1,
				ammo = "shell",
				reload = 2.8,
				height = 8.6,
				shells = { "Standard", "HeavyImpact", "Smoke" },
			},
			components = {
				tracks = { weight = 3, hp = 1500 },
				engine = { weight = 2, hp = 1500 },
				turretRing = { weight = 1, hp = 1000 },
				ammoRack = { weight = 1, hp = 900 },
				fuelTank = { weight = 1, hp = 900 },
			},
		},
		MARGARET = {
			nameKey = "veh.MARGARET",
			class = "tracked",
			price = 0,
			level = 14,
			garageTier = 1,
			hp = 5200,
			armor = 0.65,
			maxSpeed = 40,
			reverse = 12,
			accel = 12,
			turn = 0.75,
			fuel = 200,
			burn = 0.9,
			crush = 380,
			size = { 12, 7, 22 },
			color = "Rust",
			ride = 1.6,
			legendary = true,
			seats = {
				{ role = "Driver", offset = { -2.4, 4, -7 } },
				{ role = "Gunner", offset = { -1.2, 8.2, 0 } },
				{ role = "Commander", offset = { 1.6, 8.4, 0.5 } },
				{ role = "Loader", offset = { 1.4, 6.4, 2 } },
			},
			-- E15b coaxial hull gun (right click): reaches zombies inside the cannon's dead zone
			hullGun = { damage = 26, rpm = 500, spread = 1.5, range = 300, cone = 80, mag = 200, reload = 6 },
			turret = {
				kind = "cannon",
				rpm = 130,
				range = 650,
				yawSpeed = 1.3,
				pitchMin = -6,
				pitchMax = 24,
				mag = 1,
				ammo = "shell",
				reload = 3.8,
				height = 8.4,
				shells = { "Standard", "HeavyImpact", "Smoke" },
			},
			components = {
				tracks = { weight = 3, hp = 1300 },
				engine = { weight = 2, hp = 1300 },
				turretRing = { weight = 1, hp = 900 },
				ammoRack = { weight = 1, hp = 800 },
				fuelTank = { weight = 1, hp = 800 },
			},
		},
		-- helicopters (class "heli"): climb = vertical studs/s, tilt = visual cyclic degrees, ceiling = max altitude,
		-- spool = seconds to full rotor RPM. Driver seat = pilot. Winch / sling only on the airframes that have them.
		KESTREL = {
			nameKey = "veh.KESTREL",
			class = "heli",
			price = 24000,
			level = 15,
			garageTier = 0,
			air = true,
			hp = 1400,
			armor = 0.1,
			maxSpeed = 95,
			reverse = 40,
			accel = 30,
			turn = 1.8,
			climb = 28,
			tilt = 14,
			ceiling = 420,
			spool = 5,
			fuel = 120,
			burn = 0.7,
			crush = 0,
			-- E15b pilot weapon (fictional numbers): fixed forward gun, aimed with the camera inside a cone
			pilotGun = { damage = 22, rpm = 600, spread = 1.2, range = 450, cone = 40, mag = 100, reload = 4 },
			size = { 6, 6, 18 },
			color = "Olive",
			ride = 0,
			seats = {
				{ role = "Driver", offset = { -1, 2.2, -4 } },
				{ role = "Passenger", offset = { 1, 2.2, -4 } },
			},
			components = {
				engine = { weight = 3, hp = 500 },
				tailRotor = { weight = 2, hp = 300 },
				fuelTank = { weight = 1, hp = 300 },
			},
		},
		ALBATROSS = {
			nameKey = "veh.ALBATROSS",
			class = "heli",
			price = 38000,
			level = 18,
			garageTier = 1,
			air = true,
			hp = 2600,
			armor = 0.2,
			maxSpeed = 78,
			reverse = 30,
			accel = 22,
			turn = 1.3,
			climb = 22,
			tilt = 11,
			ceiling = 400,
			spool = 7,
			fuel = 200,
			burn = 1,
			crush = 0,
			size = { 9, 8, 26 },
			color = "DarkOlive",
			ride = 0,
			winch = { range = 14, depth = 70, seconds = 6 },
			openSeats = { 2 }, -- E47: riders in these seats are seen, the others are inside
			seats = {
				{ role = "Driver", offset = { -1.4, 3, -9 } },
				{ role = "Winch", offset = { 3, 3, -1 } },
				{ role = "Passenger", offset = { -2.6, 3, 0 } },
				{ role = "Passenger", offset = { -2.6, 3, 3 } },
				{ role = "Passenger", offset = { 2.6, 3, 3 } },
				{ role = "Passenger", offset = { -2.6, 3, 6 } },
				{ role = "Passenger", offset = { 2.6, 3, 6 } },
				{ role = "Passenger", offset = { 1.4, 3, -9 } },
			},
			components = {
				engine = { weight = 3, hp = 800 },
				tailRotor = { weight = 2, hp = 450 },
				fuelTank = { weight = 1, hp = 450 },
			},
		},
		HORNET_H = {
			nameKey = "veh.HORNET_H",
			class = "heli",
			price = 46000,
			level = 20,
			garageTier = 2,
			air = true,
			hp = 2200,
			armor = 0.25,
			maxSpeed = 85,
			reverse = 35,
			accel = 26,
			turn = 1.5,
			climb = 25,
			tilt = 13,
			ceiling = 400,
			spool = 6,
			fuel = 160,
			burn = 0.9,
			crush = 0,
			-- E15b pilot weapons: nose gun (left click) and rocket pods (right click); the door gun stays with the Gunner
			pilotGun = { damage = 30, rpm = 520, spread = 1, range = 500, cone = 35, mag = 120, reload = 5 },
			rockets = { damage = 300, radius = 12, rpm = 180, range = 600, cone = 25, mag = 8, reload = 10 },
			size = { 7, 7, 22 },
			color = "DarkOlive",
			ride = 0,
			seats = {
				{ role = "Driver", offset = { -1.2, 2.6, -6 } },
				{ role = "Gunner", offset = { 3.4, 2.6, 0 } },
				{ role = "Passenger", offset = { -2.4, 2.6, 1 } },
				{ role = "Passenger", offset = { -2.4, 2.6, 4 } },
			},
			-- door gun: right-side arc only, small magazine, overheat pause between belts (air support never replaces infantry)
			turret = {
				kind = "mg",
				damage = 30,
				rpm = 480,
				spread = 1.6,
				range = 380,
				yawSpeed = 3,
				yawMin = -170,
				yawMax = -10,
				pitchMin = -70,
				pitchMax = 15,
				mag = 60,
				ammo = "heavy",
				reload = 7,
				height = 3,
				side = 3.6,
			},
			components = {
				engine = { weight = 3, hp = 700 },
				tailRotor = { weight = 2, hp = 400 },
				turretRing = { weight = 1, hp = 300 },
				fuelTank = { weight = 1, hp = 400 },
			},
		},
		GUARDIAN = {
			nameKey = "veh.GUARDIAN",
			class = "heli",
			price = 72000,
			level = 26,
			garageTier = 3,
			air = true,
			hp = 4200,
			armor = 0.3,
			maxSpeed = 62,
			reverse = 25,
			accel = 16,
			turn = 0.9,
			climb = 18,
			tilt = 9,
			ceiling = 380,
			spool = 9,
			fuel = 260,
			burn = 1.4,
			crush = 0,
			size = { 11, 9, 32 },
			color = "Khaki",
			ride = 0,
			sling = { range = 24, length = 22 },
			seats = {
				{ role = "Driver", offset = { -1.6, 3.4, -12 } },
				{ role = "Passenger", offset = { 1.6, 3.4, -12 } },
				{ role = "Passenger", offset = { -3, 3.4, 0 } },
				{ role = "Passenger", offset = { 3, 3.4, 0 } },
			},
			components = {
				engine = { weight = 3, hp = 1200 },
				tailRotor = { weight = 2, hp = 700 },
				fuelTank = { weight = 1, hp = 700 },
			},
		},
		-- fixed-wing (class "plane"): flies by airspeed. stall = minimum airspeed for lift, rotate = takeoff speed, thrust =
		-- studs/s^2 at full throttle, drag = speed lost per second per unit speed, pitchRate/rollRate/yawRate in rad/s at full
		-- control authority, throttleRate = throttle change per second, gear = landing gear. Planes spawn on the Raven runway.
		-- Weapons are PLACEHOLDER-free on purpose: neither airframe carries a gun yet (see docs/KNOWN_ISSUES.md).
		ATLAS = {
			nameKey = "veh.ATLAS",
			class = "plane",
			price = 64000,
			level = 24,
			garageTier = 3,
			air = true,
			hp = 5200,
			armor = 0.3,
			maxSpeed = 170,
			reverse = 0,
			accel = 14,
			turn = 0.9,
			climb = 14,
			tilt = 0,
			ceiling = 900,
			spool = 6,
			fuel = 420,
			burn = 1.6,
			crush = 0,
			size = { 10, 9, 40 },
			color = "Khaki",
			ride = 0,
			stall = 62,
			rotate = 78,
			thrust = 30,
			drag = 0.07,
			pitchRate = 0.5,
			rollRate = 0.8,
			yawRate = 0.22,
			throttleRate = 0.35,
			gear = true,
			seats = {
				{ role = "Driver", offset = { -1.4, 3.6, -15 } },
				{ role = "Passenger", offset = { 1.4, 3.6, -15 } },
				{ role = "Passenger", offset = { -2.6, 1.8, -6 } },
				{ role = "Passenger", offset = { 2.6, 1.8, -6 } },
				{ role = "Passenger", offset = { -2.6, 1.8, -1 } },
				{ role = "Passenger", offset = { 2.6, 1.8, -1 } },
				{ role = "Passenger", offset = { -2.6, 1.8, 4 } },
				{ role = "Passenger", offset = { 2.6, 1.8, 4 } },
			},
			components = { engine = { weight = 4, hp = 1600 }, fuelTank = { weight = 1, hp = 900 } },
		},
		SPARROW = {
			nameKey = "veh.SPARROW",
			class = "plane",
			price = 90000,
			level = 30,
			garageTier = 3,
			air = true,
			hp = 1900,
			armor = 0.25,
			maxSpeed = 280,
			reverse = 0,
			accel = 30,
			turn = 1.6,
			climb = 40,
			tilt = 0,
			ceiling = 1100,
			spool = 3,
			fuel = 260,
			burn = 2.4,
			crush = 0,
			-- E15b pilot weapons: cannon (left click) and rockets (right click), both forward-firing
			pilotGun = { damage = 40, rpm = 700, spread = 0.8, range = 700, cone = 20, mag = 150, reload = 6 },
			rockets = { damage = 380, radius = 14, rpm = 120, range = 800, cone = 15, mag = 6, reload = 12 },
			size = { 6, 4, 22 },
			color = "DarkOlive",
			ride = 0,
			stall = 54,
			rotate = 68,
			thrust = 52,
			drag = 0.06,
			pitchRate = 1.3,
			rollRate = 2.4,
			yawRate = 0.5,
			throttleRate = 0.7,
			gear = true,
			seats = { { role = "Driver", offset = { 0, 1.8, -4.5 } } },
			components = { engine = { weight = 4, hp = 900 }, fuelTank = { weight = 1, hp = 420 } },
		},
	},
	-- Old Margaret restoration: parts are world pickups (Story collectibles of kind "part"), then scrap + tokens at the Garage.
	restore = {
		MARGARET = { parts = 3, scrap = 400, tokens = 4, partIds = { "mpart_1", "mpart_2", "mpart_3" } },
	},
	-- component failure effects
	effects = {
		mobilityBroken = 0.35,
		engineBroken = 0.25,
		turretBroken = 0.3,
		fuelLeakPerSecond = 0.6,
		engineFireDps = 12,
	},
	crewBonus = { commanderReload = 0.85, loaderReload = 0.7, spotRadius = 90, spotInterval = 1 },
	repair = { kitFraction = 0.35, garageCostPerHp = 0.4, range = 14 },
	-- Phase E22: vehicle guns hit what the crosshair is on and their ammunition is finite. aimCone: how far (degrees)
	-- the shot may leave the barrel line to reach the crosshair point; hitPad: extra hit radius (studs) on infected.
	-- Reserves are counted in magazines; empty guns are rearmed for credits at the Garage, a bay, a pad or an outpost
	-- (price per round by ammo type), or from the player's own ammo with "resupply".
	gunnery = {
		-- E48 (owner: "make the ammo infinite in everything I can drive"): the reserve never runs down; magazines still
		-- reload
		endless = true,
		aimCone = 10,
		hitPad = { mg = 0.9, cannon = 1.6 },
		-- E31 (owner: "tanks and helis are OP, make them need ammo and buy fuel when it runs out"): smaller reserves,
		-- fuel bought per unit at the same service points (or poured from your own fuel canisters, R away from them)
		turretReserveMags = 3,
		pilotReserveMags = 2,
		pilotAmmo = { gun = "heavy", rocket = "rocket" },
		rearmPrice = { heavy = 1, shell = 12, rocket = 60 },
		fuelPrice = 1,
		rearmRange = 60,
		emptyNoticeSeconds = 3,
	},
	-- Phase E5. Paint jobs: bought once per vehicle type at the Garage, applied to the body panels (solid colours only,
	-- no decals/asset ids). price 0 = factory colour from the vehicle entry.
	paints = {
		{ id = "factory", nameKey = "paint.factory", price = 0, currency = "credits" },
		{ id = "olive", nameKey = "paint.olive", color = { 75, 83, 32 }, price = 300, currency = "credits" },
		{
			id = "desert",
			nameKey = "paint.desert",
			color = { 176, 150, 102 },
			price = 300,
			currency = "credits",
		},
		{
			id = "arctic",
			nameKey = "paint.arctic",
			color = { 222, 226, 228 },
			price = 400,
			currency = "credits",
		},
		{ id = "urban", nameKey = "paint.urban", color = { 92, 96, 100 }, price = 400, currency = "credits" },
		{ id = "night", nameKey = "paint.night", color = { 24, 26, 30 }, price = 600, currency = "credits" },
		{ id = "rust", nameKey = "paint.rust", color = { 132, 58, 36 }, price = 500, currency = "credits" },
		{ id = "sky", nameKey = "paint.sky", color = { 70, 120, 170 }, price = 500, currency = "credits" },
		{ id = "hazard", nameKey = "paint.hazard", color = { 226, 170, 30 }, price = 1, currency = "tokens" },
	},
	-- trunk: slots come from each vehicle's `trunk`; per-item cap = item stack x stackMult; open within range studs
	-- of your own vehicle while it is (nearly) stopped
	trunk = { stackMult = 2, range = 12, maxSpeed = 3 },
	-- road parking lots (Config.Roads): call a `parking` vehicle to a free bay within range of a lot terminal;
	-- vehicles left on a parking bay are never recycled as abandoned
	parking = { range = 30, bayRadius = 6 },
	-- lights: brake lights when the driver brakes while moving forward faster than this (studs/s)
	brakeMinSpeed = 4,
	-- TEST FLEET (playtesting aid): free test drives of one vehicle per class from the Garage "Test drive" tab or the
	-- admin command `testdrive <id>`. Ownership, level, garage tier and air licence are skipped and you are seated as
	-- driver. studioOnly = true keeps it out of live servers (set false only for a private test server).
	testFleet = {
		enabled = true,
		-- E34 production: the free test fleet works in Studio only; set false to give it to everyone on live servers
		studioOnly = true,
		vehicles = { "SEDAN", "COBRA", "KESTREL", "SPARROW" },
		distance = 18,
	},
	-- Phase E14: VEHICLE TESTING YARD at Fort Sentinel (zone A, west side next to the Armory). Free for every player
	-- on purpose (owner request): one free car and one free tank on marked pads, a return pad, live servers included.
	-- Separate from testFleet (the Studio/admin aid). Positions are relative to zone A's centre; vehicles face +X.
	testYard = {
		enabled = true,
		-- E38 production: free yard vehicles in Studio only (they gave every live player a free tank and jet);
		-- set false to open the yard to everyone again
		studioOnly = true,
		locKey = "poi.testYard",
		pos = { -148, -60 },
		size = { 50, 44 },
		yaw = -90, -- degrees: noses point +X, toward the middle of the fort
		pads = {
			{ vehicle = "SEDAN", offset = { 0, -11 } },
			{ vehicle = "COBRA", offset = { 0, 10 } },
			-- E14b (owner request): free aircraft. A kiosk post in the yard; the aircraft spawns where it can fly
			-- from (the Fort helipad, or the runway threshold at Raven Airfield) and the player is seated in it.
			{ vehicle = "KESTREL", offset = { -22, -3 }, spawnAt = "helipad" },
			{ vehicle = "SPARROW", offset = { -22, 4 }, spawnAt = "runway" },
		},
		returnOffset = { 20, 0 },
		returnRadius = 40, -- your yard vehicle must be this close to the yard centre to be handed back
		-- (aircraft can also be handed back wherever they are parked: stopped, on the ground, engine idle)
		airReturnSpeed = 4,
		cooldown = 15, -- seconds between free spawns per player
	},
	-- E47 ground handling (Logic/DriveHold) and the server's parking brake: an empty vehicle on the ground slower than
	-- parkSpeed for parkAfter seconds is locked in place until someone takes the driver's seat
	drive = {
		inputDead = 0.12,
		driveGain = 2.2,
		grip = 6,
		holdGain = 9,
		coastGain = 0.9,
		holdSpeed = 7,
		maxHold = 0.5,
		climb = 0.9, -- E52: share of a slope's pull the engine makes up for (the hills of E50 stopped cars)
		handbrakeGrip = 0.35,
		parkSpeed = 2,
		parkAfter = 0.5,
		parkBrake = 0.75, -- share of its speed an empty rolling vehicle keeps per server step (0.2 s)
		steerMax = 0.55, -- E47: most the front wheels visibly turn (radians)
		steerFrom = 2, -- ... only while rolling faster than this (studs/s)
	},
	-- E52 (Logic/Handling): how vehicles answer the driver
	handling = {
		steer = { wheeled = { 4, 7 }, bike = { 5, 8 }, tracked = { 3, 5 } }, -- eased in / out per second
		throttle = { 5, 9 },
		pull = { 1.35, 0.55 }, -- engine at standstill and at top speed (x accel)
		brake = 2.2,
		brakeFrom = 3,
		rollFrom = 9, -- wheels steer fully from this speed
		sideGrip = { wheeled = 84, bike = 105, tracked = 62 }, -- strongest sideways pull in a bend (studs/s2)
		handbrakeTurn = 1.45,
		lean = { wheeled = 0.28, bike = 0, tracked = 0.16 }, -- studs a corner dips at leanAt studs/s2
		leanAt = 60,
		bike = { max = 28, pull = 105, balance = 9 }, -- leans up to max degrees into a bend; balance = how firmly it stands
		longFrom = 15, -- vehicles longer than this have wheels in the middle too, so crests do not scrape the belly
		settle = 5, -- how fast rocking dies out
		airLevel = 1.6, -- how strongly a jumping vehicle comes back level
		landShake = 0.02, -- camera shake per stud/s of a hard landing
		-- helicopters
		stick = { 2.6, 3.6 },
		bank = 0.5, -- roll into a turn, per rad/s
		touchdown = 3,
		flare = 0.9,
		sway = 0.012,
	},
	crushCooldown = 0.8,
	speedTolerance = 1.3, -- server allows this × maxSpeed before reclaiming ownership
	abandonSeconds = 600,
	air = {
		crashSpeedDrop = 35,
		spawnGrace = 3, -- seconds: settling on the skids after a spawn is not a crash
		stallSink = 38,
		bellySlideDrag = 1.6,
		gearHeight = 2.2,
		groundGap = 1.2, -- a helicopter this close to the ground (studs under the hull) counts as landed
		crashDamagePerStud = 25,
		fastRopeMaxHeight = 50,
		fastRopeMaxSpeed = 12,
		fastRopeSeconds = 1.6,
		tailSpin = 2.2,
		autorotation = 0.55,
		verticalTolerance = 120,
	},
}
-- E64 (owner: "add more German tanks"): eight more, historic shapes, fictional numbers. All share the crew places and
-- the endless shells of the tanks above; what differs is written down here. yaw = how far the gun of a tank without a
-- turret swings to each side (degrees): the hull does the rest.
local GERMAN: { [string]: any } = {
	PANZER3 = {
		price = 22000,
		level = 14,
		hp = 3200,
		armor = 0.46,
		maxSpeed = 58,
		accel = 20,
		turn = 1.12,
		crush = 230,
		size = { 11, 6.5, 18 },
		power = 0.7,
		reload = 2.4,
		range = 620,
		yawSpeed = 1.5,
	},
	STUG3 = {
		price = 29000,
		level = 15,
		hp = 3900,
		armor = 0.58,
		maxSpeed = 50,
		accel = 17,
		turn = 1.05,
		crush = 270,
		size = { 12, 6, 18 },
		power = 1,
		reload = 2.8,
		range = 720,
		yawSpeed = 0.9,
		yaw = 14,
	},
	PANZER4 = {
		price = 32000,
		level = 16,
		hp = 4200,
		armor = 0.55,
		maxSpeed = 52,
		accel = 17,
		turn = 1,
		crush = 290,
		size = { 12, 7, 19 },
		power = 0.95,
		reload = 3,
		range = 720,
		yawSpeed = 1.3,
	},
	LEOPARD1 = {
		price = 52000,
		level = 21,
		hp = 4300,
		armor = 0.5,
		maxSpeed = 68,
		accel = 23,
		turn = 1.15,
		crush = 320,
		size = { 12.5, 6.5, 21 },
		power = 1.05,
		reload = 2.7,
		range = 820,
		yawSpeed = 1.7,
	},
	-- twin automatic cannons that reach straight up: the answer to anything that flies
	GEPARD = {
		price = 56000,
		level = 22,
		hp = 3800,
		armor = 0.48,
		maxSpeed = 64,
		accel = 21,
		turn = 1.1,
		crush = 300,
		size = { 12.5, 7, 20 },
		yawSpeed = 3,
		mg = { damage = 64, rpm = 550, spread = 0.9, range = 800, mag = 240, reload = 4 },
	},
	JAGDPANTHER = {
		price = 60000,
		level = 22,
		hp = 5400,
		armor = 0.7,
		maxSpeed = 50,
		accel = 15,
		turn = 0.95,
		crush = 350,
		size = { 13, 7, 20 },
		power = 1.45,
		reload = 3.9,
		range = 900,
		yawSpeed = 0.8,
		yaw = 12,
	},
	JAGDTIGER = {
		price = 92000,
		level = 28,
		hp = 8200,
		armor = 0.8,
		maxSpeed = 32,
		accel = 9,
		turn = 0.65,
		crush = 460,
		size = { 14, 8, 19 },
		power = 1.85,
		reload = 5.2,
		range = 920,
		yawSpeed = 0.7,
		yaw = 10,
	},
	MAUS = {
		price = 140000,
		level = 32,
		hp = 11000,
		armor = 0.84,
		maxSpeed = 24,
		accel = 7,
		turn = 0.5,
		crush = 600,
		size = { 15, 8.5, 21 },
		power = 1.7,
		reload = 5,
		range = 900,
		yawSpeed = 0.7,
	},
}
for id, g in GERMAN do
	local h = g.size[2]
	local turret: any = {
		kind = "cannon",
		power = g.power,
		rpm = 120,
		range = g.range,
		yawSpeed = g.yawSpeed,
		pitchMin = -6,
		pitchMax = 22,
		mag = 1,
		ammo = "shell",
		reload = g.reload,
		height = h + 1.6,
		shells = { "Standard", "HeavyImpact", "Smoke" },
	}
	if g.yaw then
		turret.yawMin, turret.yawMax = -g.yaw, g.yaw
	end
	if g.mg then
		turret = table.clone(g.mg)
		turret.kind, turret.ammo, turret.yawSpeed, turret.height = "mg", "heavy", g.yawSpeed, h + 1.6
		turret.pitchMin, turret.pitchMax = -6, 80
	end
	local seats = {
		{ role = "Driver", offset = { -2.6, 4, -8 } },
		{ role = "Gunner", offset = { -1.4, h + 1.4, 0 } },
		{ role = "Commander", offset = { 1.6, h + 1.6, 0.5 } },
	}
	if not g.mg then
		table.insert(seats, { role = "Loader", offset = { 1.4, h - 0.5, 2 } })
	end
	local part = g.hp * 0.26
	data.vehicles[id] = {
		nameKey = "veh." .. id,
		origin = "german",
		class = "tracked",
		price = g.price,
		level = g.level,
		garageTier = 3,
		hp = g.hp,
		armor = g.armor,
		maxSpeed = g.maxSpeed,
		reverse = 12,
		accel = g.accel,
		turn = g.turn,
		fuel = 220,
		burn = 1,
		crush = g.crush,
		size = g.size,
		color = "DarkOlive",
		ride = 1.6,
		seats = seats,
		hullGun = if g.mg
			then nil
			else { damage = 26, rpm = 500, spread = 1.5, range = 300, cone = 80, mag = 200, reload = 6 },
		turret = turret,
		components = {
			tracks = { weight = 3, hp = part },
			engine = { weight = 2, hp = part },
			turretRing = { weight = 1, hp = part * 0.7 },
			ammoRack = { weight = 1, hp = part * 0.6 },
			fuelTank = { weight = 1, hp = part * 0.6 },
		},
	}
end
return {
	schema = {
		chaseCam = "table",
		shells = "table",
		vehicles = "table",
		restore = "table",
		effects = "table",
		crewBonus = "table",
		repair = "table",
		crushCooldown = "number",
		drive = "table",
		handling = "table",
		speedTolerance = "number",
		abandonSeconds = "number",
		air = "table",
		paints = "table",
		trunk = "table",
		parking = "table",
		brakeMinSpeed = "number",
		testFleet = "table",
		testYard = "table",
	},
	data = data,
	validate = function(d: any): { string }
		local errs = {}
		for id, v in d.vehicles do
			local roles = {}
			for _, s in v.seats do
				roles[s.role] = (roles[s.role] or 0) + 1
			end
			if roles.Driver ~= 1 then
				table.insert(errs, id .. ": needs exactly one Driver seat")
			end
			if
				v.class == "plane"
				and not (v.stall and v.rotate and v.rotate > v.stall and v.thrust and v.drag)
			then
				table.insert(errs, id .. ": plane needs stall < rotate plus thrust and drag")
			end
			if v.winch and not roles.Winch then
				table.insert(errs, id .. ": winch without Winch seat")
			end
			for _, w in { v.pilotGun, v.rockets, v.hullGun } do
				if not (w.damage and w.rpm and w.range and w.cone and w.mag and w.reload) then
					table.insert(errs, id .. ": pilot weapon needs damage, rpm, range, cone, mag, reload")
				end
			end
			if v.turret and not roles.Gunner then
				table.insert(errs, id .. ": turret without Gunner seat")
			end
			if v.trunk and (v.trunk < 1 or v.trunk ~= math.floor(v.trunk)) then
				table.insert(errs, id .. ": trunk must be a positive whole number of slots")
			end
			if v.parking and (v.air or v.class == "tracked") then
				table.insert(errs, id .. ": only light ground vehicles can use parking lots")
			end
			for _, sh in (v.turret and v.turret.shells) or {} do
				if not d.shells[sh] then
					table.insert(errs, id .. ": unknown shell " .. sh)
				end
			end
		end
		local seen = {}
		for i, p in d.paints do
			if seen[p.id] then
				table.insert(errs, "duplicate paint " .. p.id)
			end
			seen[p.id] = true
			if i > 1 and not p.color then
				table.insert(errs, "paint " .. p.id .. " needs a color")
			end
			if p.currency ~= "credits" and p.currency ~= "tokens" then
				table.insert(errs, "paint " .. p.id .. ": unknown currency")
			end
		end
		for _, id in d.testFleet.vehicles do
			if not d.vehicles[id] then
				table.insert(errs, "testFleet: unknown vehicle " .. id)
			end
		end
		if d.paints[1].id ~= "factory" or d.paints[1].price ~= 0 then
			table.insert(errs, "first paint must be the free factory colour")
		end
		return errs
	end,
}
