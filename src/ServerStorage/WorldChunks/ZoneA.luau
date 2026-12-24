--!strict
-- Fort Sentinel: perimeter walls, towers, facilities, firing range, helipad, motor pool, props, spawns, interact markers.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Buildings = require(MF.Buildings)
local Market = require(MF.Market)
local Npc = require(MF.Npc)
local FortKit = require(MF.Fort)
local Config = require(ReplicatedStorage.Shared.Config)

local ZoneA = {}

local function interactMarker(parent: Instance, id: string, cf: CFrame, locKey: string)
	local p = B.part(
		parent,
		Vector3.new(3, 3, 3),
		cf,
		{ name = "Interact_" .. id, canCollide = false, transparency = 1, tag = "Interactable" }
	)
	p:SetAttribute("InteractId", id)
	p:SetAttribute("LocKey", locKey)
	local pp = Instance.new("ProximityPrompt")
	pp.ObjectText, pp.ActionText = "", ""
	pp.MaxActivationDistance, pp.HoldDuration, pp.RequiresLineOfSight = 10, 0, false
	pp.Parent = p
	return p
end

function ZoneA.build(parent: Instance, origin: Vector3)
	local fort = Config.get("Fort")
	local zone = Instance.new("Folder")
	zone.Name = "ZoneA"
	zone.Parent = parent
	local C = Palette.Color
	local o = CFrame.new(origin)
	local half, wallH = fort.size / 2, fort.wallHeight

	-- ground pad
	B.part(
		zone,
		Vector3.new(fort.size + 20, 1, fort.size + 20),
		o * CFrame.new(0, -0.5, 0),
		{ name = "Pad", color = C.Grass, mat = Palette.Mat.Grass } -- E15b: green, as requested
	)
	-- E61: worn streets from the gate to every door
	local streets = Instance.new("Folder")
	streets.Name = "Streets"
	streets.Parent = zone
	for i, s in fort.streets do
		local a, b = Vector3.new(s[1], 0, s[2]), Vector3.new(s[3], 0, s[4])
		local cf = CFrame.lookAt((a + b) / 2, b) + Vector3.new(0, 0.06 + i * 0.006, 0)
		local long = (b - a).Magnitude
		B.part(streets, Vector3.new(s[5], 0.12, long + s[5] * 0.7), o * cf, {
			name = "Street",
			color = C.Dirt:Lerp(C.Gravel, 0.55),
			mat = Palette.Mat.Quarry,
			canCollide = false,
		})
		-- a softer, narrower crown and two ruts break the flat colour
		B.part(streets, Vector3.new(s[5] * 0.62, 0.12, long), o * (cf + Vector3.new(0, 0.05, 0)), {
			name = "Street",
			color = C.Gravel,
			mat = Palette.Mat.Gravel,
			canCollide = false,
		})
		if s[5] >= fort.streetRuts then
			for _, x in { -2.6, 2.6 } do
				B.part(streets, Vector3.new(1.1, 0.12, long * 0.94), o * cf * CFrame.new(x, 0.1, 0), {
					name = "Street",
					color = C.Dirt:Lerp(C.Black, 0.25),
					mat = Palette.Mat.Quarry,
					canCollide = false,
				})
			end
		end
	end
	-- perimeter walls (gate on +Z)
	local walls = Instance.new("Folder")
	walls.Name = "Perimeter"
	walls.Parent = zone
	Kits.wall(
		walls,
		o * CFrame.new(0, 0, half),
		fort.size,
		wallH,
		3,
		{ { x = 0, w = fort.gateWidth, y0 = 0, y1 = wallH } },
		C.Concrete
	)
	Kits.wall(
		walls,
		o * CFrame.new(0, 0, -half) * CFrame.Angles(0, math.rad(180), 0),
		fort.size,
		wallH,
		3,
		nil,
		C.Concrete
	)
	Kits.wall(
		walls,
		o * CFrame.new(-half, 0, 0) * CFrame.Angles(0, math.rad(-90), 0),
		fort.size,
		wallH,
		3,
		nil,
		C.Concrete
	)
	Kits.wall(
		walls,
		o * CFrame.new(half, 0, 0) * CFrame.Angles(0, math.rad(90), 0),
		fort.size,
		wallH,
		3,
		nil,
		C.Concrete
	)
	for _, c in { { -half, -half }, { half, -half }, { -half, half }, { half, half } } do
		Kits.tower(zone, o * CFrame.new(c[1], 0, c[2]), 22)
	end
	for x = -140, 140, 70 do
		Kits.floodlightPost(zone, o * CFrame.new(x, 0, half - 10))
		Kits.floodlightPost(zone, o * CFrame.new(x, 0, -half + 10))
	end
	-- upgradable defense slots (turrets/mines come with base upgrades)
	for i, x in { -60, 60 } do
		local slot = B.part(
			zone,
			Vector3.new(6, 0.4, 6),
			o * CFrame.new(x, 0.2, half - 14),
			{ name = "DefenseSlot" .. i, color = C.Amber, canCollide = false, tag = "DefenseSlot" }
		)
		slot:SetAttribute("SlotId", "gate" .. i)
	end

	-- facilities
	local facFolder = Instance.new("Folder")
	facFolder.Name = "Facilities"
	facFolder.Parent = zone
	for _, f in fort.facilities do
		local cf = o * CFrame.new(f.pos[1], 0, f.pos[2])
		local b = Buildings.build(facFolder, cf, {
			name = f.id,
			w = f.w,
			d = f.d,
			floors = f.floors,
			color = C[f.color],
			loot = 0,
			zombies = 0,
			zone = "A",
			locKey = f.locKey,
			safe = true,
		})
		interactMarker(zone, f.interact, cf * CFrame.new(0, 2, f.d / 2 + 4), f.locKey)
		b:SetAttribute("Facility", f.id)
	end

	-- traders (Phase E3): a uniformed NPC beside every shop entrance, facing out (+Z); shop screens show them as a
	-- portrait. Named Npc_Trader_<shopId> so the client can find them.
	local market = Config.get("Market")
	local traders = Instance.new("Folder")
	traders.Name = "Traders"
	traders.Parent = zone
	local SHOP_OF = {
		armory = "Armory",
		medical = "Medical",
		garage = "Garage",
		workshop = "Workshop",
		mess = "MessHall",
	}
	for _, f in fort.facilities do
		local shopId = SHOP_OF[f.id]
		if shopId then
			local t = market.traders[shopId]
			local cf = o
				* CFrame.new(f.pos[1] + f.w / 2 - 5, 0, f.pos[2] + f.d / 2 + 2.5)
				* CFrame.Angles(0, math.pi, 0)
			Npc.build(traders, cf, "Trader_" .. shopId, C[t.uniform] or C.Olive)
		end
	end
	-- Market Row: general trader, outfitter, warehouse; stalls face +Z toward the mess hall
	local row = Instance.new("Folder")
	row.Name = "MarketRow"
	row.Parent = zone
	for _, s in market.stalls do
		local cf = o * CFrame.new(s.x, 0, s.z) * CFrame.Angles(0, math.pi, 0)
		Market.stall(row, cf, s.id, C[s.color] or C.Olive, s.signKey)
		Npc.build(
			traders,
			cf * CFrame.new(0, 0.4, 0.5),
			"Trader_" .. s.id,
			C[market.traders[s.id].uniform] or C.Olive
		)
		interactMarker(zone, s.id, cf * CFrame.new(0, 2, -5.5), s.signKey)
	end
	Kits.lamp(row, o * CFrame.new(-19, 0, -58))
	Kits.lamp(row, o * CFrame.new(19, 0, -58))

	-- firing range (west-south): lanes + target markers (targets built in Phase 3 by RangeService)
	local range = Instance.new("Folder")
	range.Name = "FiringRange"
	range.Parent = zone
	local rc = o * CFrame.new(-120, 0, 110)
	B.part(
		range,
		Vector3.new(60, 0.4, 100),
		rc * CFrame.new(0, 0.2, 0),
		{ name = "RangeFloor", color = C.DarkSteel }
	)
	for i = -2, 2 do
		B.part(
			range,
			Vector3.new(0.6, 5, 100),
			rc * CFrame.new(i * 12 + 6, 2.5, 0),
			{ name = "LaneDivider", color = C.Olive }
		)
		local m = B.part(
			range,
			Vector3.new(1, 1, 1),
			rc * CFrame.new(i * 12, 3, -40),
			{ name = "TargetMarker", canCollide = false, transparency = 1, tag = "RangeTarget" }
		)
		m:SetAttribute("Lane", i + 3)
	end
	interactMarker(zone, "FiringRange", rc * CFrame.new(0, 2, 46), "fort.range")
	B.part(
		range,
		Vector3.new(60, 6, 1),
		rc * CFrame.new(0, 3, -52),
		{ name = "Backstop", color = C.Concrete }
	)

	-- obstacle course (Phase E4 training area): start arch, obstacles between checkpoints, crouch lasers
	local fd = Config.get("FortDefense")
	local course = Instance.new("Folder")
	course.Name = "ObstacleCourse"
	course.Parent = zone
	local function at(p: { x: number, z: number }): CFrame
		return o * CFrame.new(p.x, 0, p.z)
	end
	local cps = fd.course.checkpoints
	FortKit.arch(course, at(fd.course.start) * CFrame.Angles(0, math.rad(90), 0), "course.title")
	interactMarker(zone, "ObstacleCourse", at(fd.course.start) * CFrame.new(3, 2, 0), "course.title")
	for i, cp in cps do
		FortKit.checkpoint(course, at(cp), i == #cps and 7 or i, fd.course.radius)
	end
	-- obstacles placed midway between consecutive points, facing along the segment
	local route = { fd.course.start }
	for _, cp in cps do
		table.insert(route, cp)
	end
	local kinds = { FortKit.vaultWall, FortKit.steps, nil, FortKit.tires, FortKit.climbWall, nil }
	for i = 1, #route - 1 do
		local a, b = route[i], route[i + 1]
		local mid = Vector3.new((a.x + b.x) / 2, 0, (a.z + b.z) / 2)
		local face = CFrame.lookAt(mid, mid + Vector3.new(b.x - a.x, 0, b.z - a.z))
		local build = kinds[i]
		if build then
			build(course, o * face)
		end
	end
	for _, l in fd.course.lasers do
		local a, b = route[l.seg], route[l.seg + 1]
		local p = Vector3.new(l.x, 0, l.z)
		FortKit.laser(course, o * CFrame.lookAt(p, p + Vector3.new(b.x - a.x, 0, b.z - a.z)))
	end
	-- searchlight masts on the gate wall (lit by FortDefenseService at defenses tier 3, at night)
	for _, x in { -44, 44 } do
		FortKit.searchlight(zone, o * CFrame.new(x, wallH, half))
	end

	-- Phase E14: VEHICLE TESTING YARD (Config.Vehicles.testYard): marked asphalt lot, entrance arch with sign, a pad
	-- per free vehicle (prompt + floating name) and a return pad. VehicleService spawns onto the pads.
	local yardCfg = Config.get("Vehicles").testYard
	if require(ReplicatedStorage.Shared.Logic.TestYard).open(yardCfg) then -- E38: Studio-only for release
		local yard = Instance.new("Folder")
		yard.Name = "TestYard"
		yard.Parent = zone
		local yw, yd = yardCfg.size[1], yardCfg.size[2]
		local yo = o * CFrame.new(yardCfg.pos[1], 0, yardCfg.pos[2])
		B.part(yard, Vector3.new(yw, 0.4, yd), yo * CFrame.new(0, 0.2, 0), {
			name = "YardFloor",
			color = C.Asphalt,
			mat = Palette.Mat.Concrete,
		})
		-- painted yellow border
		for _, e in
			{
				{ 0, -yd / 2, yw, 0.6 },
				{ 0, yd / 2, yw, 0.6 },
				{ -yw / 2, 0, 0.6, yd },
				{ yw / 2, 0, 0.6, yd },
			}
		do
			B.part(yard, Vector3.new(e[3], 0.05, e[4]), yo * CFrame.new(e[1], 0.42, e[2]), {
				name = "YardLine",
				color = C.Amber,
				canCollide = false,
			})
		end
		local face = CFrame.Angles(0, math.rad(yardCfg.yaw), 0)
		for i, pad in yardCfg.pads do
			local vc = Config.get("Vehicles").vehicles[pad.vehicle]
			local pcf = yo * CFrame.new(pad.offset[1], 0, pad.offset[2]) * face
			if pad.spawnAt then
				-- aircraft kiosk: a post and a prompt only (the aircraft spawns on the helipad / runway)
				local kiosk = interactMarker(
					yard,
					"TestYard_" .. pad.vehicle,
					pcf * CFrame.new(0, 2, 0),
					"yard.pad." .. pad.vehicle
				)
				kiosk:SetAttribute("ActionKey", "yard.drive")
				CollectionService:AddTag(kiosk, "ZoneLabel")
				B.part(yard, Vector3.new(2.4, 0.3, 2.4), pcf * CFrame.new(0, 0.55, 0), {
					name = "KioskBase",
					color = C.Amber,
					mat = Palette.Mat.Metal,
				})
				B.part(yard, Vector3.new(0.5, 4, 0.5), pcf * CFrame.new(0, 2, 0), {
					name = "PadPost",
					color = C.Amber,
					mat = Palette.Mat.Metal,
				})
				continue
			end
			local mark = B.part(
				yard,
				Vector3.new(vc.size[1] + 3, 0.06, vc.size[3] + 3),
				pcf * CFrame.new(0, 0.43, 0),
				{
					name = "YardPad" .. i,
					color = C.White,
					canCollide = false,
					transparency = 0.55,
					tag = "TestYardPad",
				}
			)
			mark:SetAttribute("Vehicle", pad.vehicle)
			-- prompt post beside the pad (driver side), with the vehicle's name floating above it
			local post = interactMarker(
				yard,
				"TestYard_" .. pad.vehicle,
				pcf * CFrame.new(-(vc.size[1] / 2 + 3), 2, 0),
				"yard.pad." .. pad.vehicle
			)
			post:SetAttribute("ActionKey", "yard.drive")
			CollectionService:AddTag(post, "ZoneLabel")
			B.part(yard, Vector3.new(0.5, 4, 0.5), pcf * CFrame.new(-(vc.size[1] / 2 + 3), 2, 0), {
				name = "PadPost",
				color = C.Amber,
				mat = Palette.Mat.Metal,
			})
		end
		local rcf = yo * CFrame.new(yardCfg.returnOffset[1], 0, yardCfg.returnOffset[2])
		B.part(yard, Vector3.new(8, 0.06, 8), rcf * CFrame.new(0, 0.43, 0), {
			name = "ReturnPad",
			color = C.Olive,
			canCollide = false,
			transparency = 0.4,
		})
		local ret = interactMarker(yard, "TestYard_Return", rcf * CFrame.new(0, 2, 0), "yard.return")
		ret:SetAttribute("ActionKey", "yard.returnAction")
		CollectionService:AddTag(ret, "ZoneLabel")
		ret:FindFirstChildOfClass("ProximityPrompt").MaxActivationDistance = 16
		-- sign arch on the north edge (clear of the pad lanes, which exit east toward the fort centre)
		FortKit.arch(yard, yo * CFrame.new(0, 0, -yd / 2 - 1), "poi.testYard")
	end

	-- helipad, motor pool, training course, memorial, radio tower
	Kits.helipad(zone, o * CFrame.new(115, 0, 120))
	local pool = Instance.new("Folder")
	pool.Name = "MotorPool"
	pool.Parent = zone
	B.part(
		pool,
		Vector3.new(70, 0.4, 40),
		o * CFrame.new(40, 0.2, 125),
		{ name = "PoolFloor", color = C.DarkSteel }
	)
	for i = 0, 2 do
		local s = B.part(pool, Vector3.new(14, 0.3, 24), o * CFrame.new(18 + i * 20, 0.5, 125), {
			name = "VehicleBay" .. (i + 1),
			color = C.Amber,
			canCollide = false,
			transparency = 0.6,
			tag = "VehicleBay",
		})
		s:SetAttribute("Bay", i + 1)
	end
	local tc = o * CFrame.new(-10, 0, 135)
	Kits.barrier(zone, tc * CFrame.new(-12, 0, 0))
	Kits.sandbags(zone, tc * CFrame.new(0, 0, 6))
	Kits.barrier(zone, tc * CFrame.new(12, 0, 0) * CFrame.Angles(0, math.rad(90), 0))
	if Config.get("Balance").tutorialEnabled then
		interactMarker(zone, "TrainingCourse", tc * CFrame.new(0, 2, -8), "fort.training")
	end
	Kits.memorialWall(zone, o * CFrame.new(0, 0, -168))
	Kits.radioTower(zone, o * CFrame.new(150, 0, -160), 60)

	-- ambience props
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = zone
	local rng = Random.new(7)
	for i = 1, 14 do
		Kits.crate(
			props,
			o
				* CFrame.new(rng:NextNumber(-150, 150), 0, rng:NextNumber(-20, 100))
				* CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
			rng:NextNumber(2.5, 4)
		)
	end
	for i = 1, 6 do
		Kits.militaryCrate(
			props,
			o
				* CFrame.new(rng:NextNumber(-60, 60), 0, rng:NextNumber(60, 100))
				* CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		)
	end
	-- E61: the building plots stay clear
	for _, m in props:GetChildren() do
		local at = o:PointToObjectSpace((m :: Model):GetPivot().Position)
		for _, plot in Config.get("FortBuild").plots do
			if math.max(math.abs(at.X - plot.x), math.abs(at.Z - plot.z)) < 12 then
				m:Destroy()
				break
			end
		end
	end
	Kits.tent(props, o * CFrame.new(-150, 0, -10))
	Kits.tent(props, o * CFrame.new(-150, 0, 10))
	Kits.bench(props, o * CFrame.new(0, 0, 35))
	Kits.barrel(props, o * CFrame.new(60, 0, 5))
	Kits.generator(props, o * CFrame.new(60, 0, -20))
	Kits.sign(props, o * CFrame.new(0, 0, half - 5), "zone.A")
	for x = -100, 100, 50 do
		Kits.lamp(props, o * CFrame.new(x, 0, 80))
	end

	-- spawn points just inside the gate
	for i = -2, 2 do
		local s = Instance.new("SpawnLocation")
		s.Name = "FortSpawn"
		s.Size = Vector3.new(6, 1, 6)
		s.CFrame = o * CFrame.new(i * 8, 0.5, half - 30)
		s.Anchored, s.Neutral, s.Duration, s.CanCollide = true, true, 0, false
		s.Transparency = 1
		s.Parent = zone
	end
	-- safe zone volume (server checks via Zones math; the part is for debugging / visualisation)
	local vol = B.part(
		zone,
		Vector3.new(fort.size + 20, 80, fort.size + 20),
		o * CFrame.new(0, 40, 0),
		{ name = "SafeZoneVolume", canCollide = false, canQuery = false, transparency = 1, tag = "SafeZone" }
	)
	vol.Massless = true
	return zone
end

return ZoneA
