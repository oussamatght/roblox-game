--!strict
-- Raven Airfield blockout: runway + markings, taxiway, three hangars, control tower, barracks, helipads (air spawn
-- bays), fuel farm, wrecked aircraft, perimeter fence, spawn/loot markers, interactables for Chapter 3.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Buildings = require(MF.Buildings)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneE = {}

local function wreckPlane(parent: Instance, cf: CFrame)
	local C, M = Palette.Color, Palette.Mat
	local m = B.model(parent, "PlaneWreck", "PROP_PLANEWRECK")
	local body = B.cylinder(
		m,
		3,
		34,
		cf * CFrame.new(0, 2.6, 0) * CFrame.Angles(math.rad(90), 0, 0),
		{ color = C.Steel, mat = M.Metal }
	)
	B.part(
		m,
		Vector3.new(30, 0.6, 6),
		cf * CFrame.new(-2, 2.2, -2) * CFrame.Angles(0, 0, math.rad(6)),
		{ color = C.Steel, mat = M.Metal }
	)
	B.part(m, Vector3.new(12, 0.6, 4), cf * CFrame.new(0, 3, 14), { color = C.Steel, mat = M.Metal })
	B.part(m, Vector3.new(0.6, 6, 4), cf * CFrame.new(0, 5.6, 15), { color = C.Red, mat = M.Metal })
	B.part(
		m,
		Vector3.new(6, 1.4, 8),
		cf * CFrame.new(10, 1, -4) * CFrame.Angles(0, 0.4, 0.3),
		{ color = C.Black, mat = M.Metal, name = "BurntEngine" }
	)
	return B.finish(m, body, { "Prop" })
end

function ZoneE.build(parent: Instance, origin: Vector3)
	local cfg = Config.get("Airfield")
	local zcfg = Config.get("Zones").E
	local C, M = Palette.Color, Palette.Mat
	local zone = Instance.new("Folder")
	zone.Name = "ZoneE"
	zone.Parent = parent
	local o = CFrame.new(origin)
	local rng = Random.new(31)
	local sx, sz = zcfg.size[1], zcfg.size[2]
	B.part(
		zone,
		Vector3.new(sx, 1, sz),
		o * CFrame.new(0, -0.45, 0),
		{ name = "AirfieldGround", color = C.Dirt, mat = M.Grass }
	)
	-- runway with centre-line dashes and threshold bars
	local r = cfg.runway
	B.part(
		zone,
		Vector3.new(r.length, 0.3, r.width),
		o * CFrame.new(0, 0.15, r.z),
		{ name = "Runway", color = C.Asphalt, mat = M.Asphalt, tag = "Runway" }
	)
	for x = -r.length / 2 + 20, r.length / 2 - 20, 26 do
		B.part(
			zone,
			Vector3.new(12, 0.05, 1),
			o * CFrame.new(x, 0.33, r.z),
			{ color = C.White, mat = M.Plastic, canCollide = false }
		)
	end
	for _, side in { -1, 1 } do
		for k = -3, 3 do
			B.part(
				zone,
				Vector3.new(10, 0.05, 2),
				o * CFrame.new(side * (r.length / 2 - 10), 0.33, r.z + k * 4),
				{ color = C.White, mat = M.Plastic, canCollide = false }
			)
		end
	end
	B.part(
		zone,
		Vector3.new(r.length * 0.8, 0.3, 16),
		o * CFrame.new(-20, 0.15, -40),
		{ name = "Taxiway", color = C.Asphalt, mat = M.Asphalt }
	)
	-- buildings
	for _, b in cfg.buildings do
		local cf = o * CFrame.new(b.pos[1], 0, b.pos[2])
		local door, interior = Layout.fittings("E", b.name) -- Phase E7: doors + furniture
		local bld = Buildings.build(zone, cf, {
			name = b.name,
			w = b.w,
			d = b.d,
			floors = b.floors,
			color = C[b.color],
			loot = b.loot,
			zombies = b.zombies,
			zone = "E",
			locKey = b.locKey,
			door = door,
			interior = interior,
		})
		bld:SetAttribute("Poi", b.name)
		if b.interact then
			local p = B.part(zone, Vector3.new(3, 3, 3), cf * CFrame.new(0, 2.6, b.d / 2 + 5), {
				name = "Interact_" .. b.interact,
				canCollide = false,
				transparency = 1,
				tag = "Interactable",
			})
			p:SetAttribute("InteractId", b.interact)
			p:SetAttribute("LocKey", b.locKey)
			local pp = Instance.new("ProximityPrompt")
			pp.ObjectText, pp.ActionText, pp.MaxActivationDistance, pp.RequiresLineOfSight, pp.HoldDuration =
				"", "", 10, false, 1
			pp.Parent = p
		end
	end
	Kits.radioTower(zone, o * CFrame.new(170, 0, -40), 46)
	-- helipads double as air spawn bays
	for i, pad in cfg.pads do
		local h = Kits.helipad(zone, o * CFrame.new(pad[1], 0, pad[2]))
		h:SetAttribute("AirBay", i)
	end
	for _, f in cfg.fuel do
		local tank = B.cylinder(
			zone,
			6,
			10,
			o * CFrame.new(f[1], 6, f[2]) * CFrame.Angles(0, 0, math.rad(90)),
			{ color = C.White, mat = M.Metal, name = "FuelTank" }
		)
		tank:SetAttribute("Explosive", true)
	end
	for _, w in cfg.wrecks do
		wreckPlane(zone, o * CFrame.new(w[1], 0, w[2]) * CFrame.Angles(0, math.rad(w[3]), 0))
	end
	-- perimeter fence with a gate on the west side
	for _, side in { -1, 1 } do
		Kits.fence(zone, o * CFrame.new(0, 0, side * (sz / 2 - 4)), sx - 10)
		Kits.fence(
			zone,
			o * CFrame.new(side * (sx / 2 - 4), 0, side == 1 and 0 or 60) * CFrame.Angles(0, math.rad(90), 0),
			side == 1 and sz - 10 or sz - 140
		)
	end
	-- scattered cover, crates, floodlights and open-ground spawn/loot markers
	for _ = 1, 18 do
		local cf = o
			* CFrame.new(
				rng:NextNumber(-sx / 2 + 30, sx / 2 - 30),
				0,
				rng:NextNumber(-sz / 2 + 30, sz / 2 - 30)
			)
		local pick = rng:NextInteger(1, 4)
		if pick == 1 then
			Kits.container(zone, cf * CFrame.Angles(0, rng:NextNumber(0, 3.14), 0))
		elseif pick == 2 then
			Kits.sandbags(zone, cf, 10)
		elseif pick == 3 then
			Kits.barrel(zone, cf, rng:NextNumber() < 0.3)
		else
			Kits.vehicleWreck(zone, cf * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), C.Khaki)
		end
	end
	for k = 1, 6 do
		Kits.floodlightPost(
			zone,
			o * CFrame.new(-r.length / 2 + k * (r.length / 7), 0, r.z - r.width / 2 - 6)
		)
	end
	for _ = 1, 10 do
		local zm = B.part(
			zone,
			Vector3.new(1, 1, 1),
			o
				* CFrame.new(
					rng:NextNumber(-sx / 2 + 20, sx / 2 - 20),
					2,
					rng:NextNumber(-sz / 2 + 20, sz / 2 - 20)
				),
			{ name = "ZombieSpawn", canCollide = false, transparency = 1, tag = "ZombieSpawn" }
		)
		zm:SetAttribute("Zone", "E")
	end
	for _ = 1, 6 do
		local lm = B.part(
			zone,
			Vector3.new(1, 1, 1),
			o
				* CFrame.new(
					rng:NextNumber(-sx / 2 + 30, sx / 2 - 30),
					1,
					rng:NextNumber(-sz / 2 + 30, sz / 2 - 30)
				),
			{ name = "LootSpawn", canCollide = false, transparency = 1, tag = "LootSpawn" }
		)
		lm:SetAttribute("Zone", "E")
	end
	Kits.sign(zone, o * CFrame.new(-sx / 2 + 12, 0, 30), "zone.E")
	return zone
end

return ZoneE
