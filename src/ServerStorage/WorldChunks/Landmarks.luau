--!strict
-- Phase E6b: missing design POIs (Config.Landmarks) for Greywood, Ironworks and Blackpine. One builder per kind; each
-- adds its own loot/zombie markers (LootService / SpawnDirector pick them up) and interactables (LandmarkService).
-- Procedural parts only, no asset ids. Built by WorldService after the zones.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Buildings = require(MF.Buildings)
local Npc = require(MF.Npc)
local Config = require(ReplicatedStorage.Shared.Config)
local ShelterLogic = require(ReplicatedStorage.Shared.Logic.Shelter)
local LayoutBuilder = require(script.Parent.LayoutBuilder)

local L = {}
local C, M = Palette.Color, Palette.Mat

local function V(x: number, y: number, z: number)
	return Vector3.new(x, y, z)
end

local function marker(parent: Instance, cf: CFrame, tag: string, l: any, rich: boolean?)
	local p = B.part(
		parent,
		V(1, 1, 1),
		cf,
		{ name = tag, canCollide = false, canQuery = false, transparency = 1, tag = tag }
	)
	p:SetAttribute("Zone", l.zone)
	if rich then
		p:SetAttribute("Rich", true)
	end
	if l.lootTable then
		p:SetAttribute("LootTable", l.lootTable)
	end
	return p
end

-- spread `n` markers over a list of local {x, z} spots (cycled), y above the local floor
local function markers(
	parent: Instance,
	cf: CFrame,
	l: any,
	spots: { { number } },
	lootY: number?,
	rich: boolean?
)
	for i = 1, l.loot or 0 do
		local s = spots[(i - 1) % #spots + 1]
		marker(parent, cf * CFrame.new(s[1], (lootY or 0) + 1, s[2]), "LootSpawn", l, rich)
	end
	for i = 1, l.zombies or 0 do
		local s = spots[(i * 3 - 1) % #spots + 1]
		marker(parent, cf * CFrame.new(s[1] + 2, 3, s[2] - 2), "ZombieSpawn", l)
	end
end

-- grid floodlight: dark until the Ironworks substation is restored (LandmarkService)
local function gridLight(parent: Instance, cf: CFrame, height: number)
	B.part(
		parent,
		V(0.6, height, 0.6),
		cf * CFrame.new(0, height / 2, 0),
		{ name = "GridPole", color = C.DarkSteel, mat = M.Metal }
	)
	local head = B.part(
		parent,
		V(2.4, 0.8, 1.2),
		cf * CFrame.new(0, height + 0.4, 0),
		{ name = "GridLamp", color = C.DarkSteel, mat = M.Plastic, canCollide = false, tag = "GridLight" }
	)
	local light = Instance.new("SpotLight")
	light.Range, light.Angle, light.Brightness, light.Face, light.Enabled =
		70, 80, 2.2, Enum.NormalId.Bottom, false
	light.Color = Color3.fromRGB(255, 220, 170)
	light.Parent = head
	return head
end

local function boxContainer(parent: Instance, cf: CFrame, color: Color3)
	local m = B.model(parent, "Container", "PROP_CONTAINER_LITE")
	local body = B.part(m, V(8, 8.5, 14), cf * CFrame.new(0, 4.25, 0), { color = color, mat = M.Metal })
	B.part(
		m,
		V(8.2, 8.7, 0.3),
		cf * CFrame.new(0, 4.25, 7),
		{ name = "Doors", color = C.DarkSteel, mat = M.Metal }
	)
	B.part(
		m,
		V(8.3, 0.4, 14.2),
		cf * CFrame.new(0, 8.4, 0),
		{ name = "Roof", color = C.DarkSteel, mat = M.Metal }
	)
	return B.finish(m, body, { "Prop" })
end

local function water(parent: Instance, size: Vector3, cf: CFrame)
	local w = B.part(
		parent,
		size,
		cf,
		{ name = "Water", color = Color3.fromRGB(34, 54, 64), mat = Enum.Material.Glass, canCollide = false }
	)
	w.Transparency = 0.2
	return w
end

local function interact(
	parent: Instance,
	cf: CFrame,
	id: string,
	locKey: string,
	hold: number,
	action: string?
)
	local p = LayoutBuilder.interact(parent, cf, id, locKey, hold)
	if action then
		p:SetAttribute("ActionKey", action)
	end
	return p
end

-- builders --------------------------------------------------------------------------------------------------------

local builders: { [string]: (Folder, CFrame, any) -> () } = {}

-- Greywood metro: a long concrete cut-and-cover tunnel along Z with track, a dead platform and a derailed car.
builders.metroTunnel = function(f, cf, l)
	local w, d = l.size[1], l.size[2]
	local h = 11
	B.part(
		f,
		V(w, 0.6, d),
		cf * CFrame.new(0, 0.3, 0),
		{ name = "TunnelFloor", color = C.Asphalt, mat = M.Concrete }
	)
	for _, sx in { -1, 1 } do
		B.part(
			f,
			V(1.5, h, d),
			cf * CFrame.new(sx * (w / 2 - 0.75), h / 2, 0),
			{ name = "TunnelWall", color = C.Concrete, mat = M.Concrete }
		)
	end
	B.part(
		f,
		V(w, 1.5, d),
		cf * CFrame.new(0, h + 0.75, 0),
		{ name = "TunnelRoof", color = C.Concrete, mat = M.Concrete }
	)
	for _, sz in { -1, 1 } do
		-- portal frame with a painted "METRO" board (loc key) over each end
		B.part(
			f,
			V(w + 2, 2.5, 2),
			cf * CFrame.new(0, h + 1.2, sz * d / 2),
			{ name = "Portal", color = C.DarkSteel, mat = M.Concrete }
		)
		local board = B.part(
			f,
			V(12, 2, 0.3),
			cf * CFrame.new(0, h + 3.4, sz * (d / 2 + 0.6)) * CFrame.Angles(0, sz > 0 and math.pi or 0, 0),
			{ name = "MetroBoard", color = C.Black, mat = M.Metal, canCollide = false }
		)
		board:SetAttribute("LocKey", l.locKey)
		board:SetAttribute("Surface", true)
		CollectionService:AddTag(board, "ZoneLabel")
	end
	-- track + platform
	for _, x in { -3.5, 0.5 } do
		B.part(
			f,
			V(0.4, 0.4, d - 2),
			cf * CFrame.new(x - 1.5, 0.8, 0),
			{ name = "Rail", color = C.Steel, mat = M.Metal }
		)
	end
	B.part(
		f,
		V(8, 3, d - 10),
		cf * CFrame.new(w / 2 - 5.5, 1.5, 0),
		{ name = "Platform", color = C.Khaki, mat = M.Concrete }
	)
	B.part(
		f,
		V(0.6, 0.05, d - 10),
		cf * CFrame.new(w / 2 - 9.3, 3.03, 0),
		{ name = "PlatformEdge", color = C.Amber, mat = M.Plastic, canCollide = false }
	)
	-- derailed car: tilted body across the track, one bogie torn off
	local car = cf * CFrame.new(-3, 4.6, 14) * CFrame.Angles(0, math.rad(9), math.rad(-11))
	B.part(f, V(9, 8, 30), car, { name = "MetroCar", color = C.Steel, mat = M.Metal })
	B.part(
		f,
		V(9.1, 1.8, 26),
		car * CFrame.new(0, 1.4, 0),
		{ name = "MetroWindows", color = C.Black, mat = Enum.Material.Glass, canCollide = false }
	)
	B.part(
		f,
		V(9.1, 0.8, 30.1),
		car * CFrame.new(0, -2.4, 0),
		{ name = "MetroStripe", color = C.Red, mat = M.Plastic, canCollide = false }
	)
	B.part(
		f,
		V(5, 2, 6),
		cf * CFrame.new(-1, 1.6, -18) * CFrame.Angles(0, 0.6, 0.2),
		{ name = "Bogie", color = C.DarkSteel, mat = M.Metal }
	)
	for i = 1, 4 do
		local z = -d / 2 + i * d / 5
		local lamp = B.part(
			f,
			V(3, 0.3, 1),
			cf * CFrame.new(0, h - 0.2, z),
			{ name = "TunnelLight", color = C.White, mat = M.Neon, canCollide = false }
		)
		local pl = Instance.new("PointLight")
		pl.Range, pl.Brightness, pl.Color = 14, 0.5, Color3.fromRGB(200, 230, 255)
		pl.Parent = lamp
		if i % 2 == 0 then
			CollectionService:AddTag(lamp, "FlickerLight")
		else
			lamp.Material, pl.Enabled = M.Plastic, false -- dead light
		end
	end
	markers(f, cf, l, { { 6, -40 }, { -6, -25 }, { 8, 5 }, { -6, 35 }, { 6, 45 }, { -7, -45 } })
end

-- Greywood school yard: barricaded survivor camp with tents, campfire, supplies and two survivors to talk to.
builders.survivorCamp = function(f, cf, l)
	local w = l.size[1]
	for _, sx in { -1, 1 } do
		Kits.barrier(f, cf * CFrame.new(sx * (w / 2 - 4), 0, 0) * CFrame.Angles(0, math.pi / 2, 0))
		Kits.sandbags(f, cf * CFrame.new(sx * (w / 2 - 14), 0, 9), 10)
	end
	for i, x in { -38, -22, 24, 40 } do
		Kits.tent(f, cf * CFrame.new(x, 0, -2) * CFrame.Angles(0, i % 2 == 0 and math.pi or 0, 0))
	end
	-- campfire (off the door lane at x 0)
	local fire = cf * CFrame.new(14, 0, 2)
	for k = 0, 3 do
		B.part(
			f,
			V(0.6, 0.6, 3),
			fire * CFrame.Angles(0, k * math.pi / 4, 0) * CFrame.new(0, 0.3, 0),
			{ name = "Log", color = C.Wood, mat = M.Wood }
		)
	end
	local flame = B.part(
		f,
		V(1.4, 1.6, 1.4),
		fire * CFrame.new(0, 1.1, 0),
		{ name = "Campfire", color = C.Amber, mat = M.Neon, canCollide = false }
	)
	local pl = Instance.new("PointLight")
	pl.Range, pl.Brightness, pl.Color = 22, 1.6, Color3.fromRGB(255, 170, 80)
	pl.Parent = flame
	CollectionService:AddTag(flame, "FlickerLight")
	Kits.crate(f, cf * CFrame.new(-12, 0, 6))
	Kits.crate(f, cf * CFrame.new(-15, 0, 6), 2)
	Kits.barrel(f, cf * CFrame.new(-30, 0, 8))
	Kits.barrel(f, cf * CFrame.new(-32, 0, 7))
	for i, p in { { 10, -4, 2.4 }, { 20, 6, -2.2 } } do
		local npc = Npc.build(
			f,
			cf * CFrame.new(p[1], 0, p[2]) * CFrame.Angles(0, p[3], 0),
			"Survivor" .. i,
			i == 1 and C.Khaki or C.Rust
		)
		local talk = interact(
			npc,
			(npc.PrimaryPart :: BasePart).CFrame,
			"CampSurvivor",
			"npc.survivor",
			0,
			"camp.talk"
		)
		talk.Size = V(3, 5, 3)
	end
	markers(f, cf, l, { { -12, 8 }, { 30, 8 } })
end

-- Greywood harbor: river water west of the city, a concrete quay, three piers, moored boats, a crane and containers.
builders.harbor = function(f, cf, l)
	local w, d = l.size[1], l.size[2]
	local quayW = 14
	water(f, V(w - quayW, 0.4, d), cf * CFrame.new(-quayW / 2, 0.05, 0))
	B.part(
		f,
		V(quayW, 1.2, d),
		cf * CFrame.new(w / 2 - quayW / 2, 0.6, 0),
		{ name = "Quay", color = C.Concrete, mat = M.Concrete }
	)
	B.part(
		f,
		V(0.4, 0.3, d),
		cf * CFrame.new(w / 2 - quayW + 0.4, 1.35, 0),
		{ name = "QuayEdge", color = C.Amber, mat = M.Plastic }
	)
	for i, z in { -95, 0, 95 } do
		local pier = cf * CFrame.new(w / 2 - quayW - 22, 0, z)
		B.part(
			f,
			V(44, 0.8, 8),
			pier * CFrame.new(0, 1.4, 0),
			{ name = "Pier", color = C.Wood, mat = M.Wood }
		)
		for _, px in { -18, -6, 6, 18 } do
			B.part(
				f,
				V(1, 4, 1),
				pier * CFrame.new(px, -0.2, 4.4),
				{ name = "Pile", color = C.DarkSteel, mat = M.Wood }
			)
		end
		if i ~= 2 then
			-- moored boat beside the pier
			local boat = pier * CFrame.new(-4, 0, i == 1 and 10 or -10)
			B.part(
				f,
				V(26, 3, 8),
				boat * CFrame.new(0, 1, 0),
				{ name = "Hull", color = i == 1 and C.Red or C.DarkOlive, mat = M.Metal }
			)
			B.wedge(
				f,
				V(8, 3, 6),
				boat * CFrame.new(-16, 1, 0) * CFrame.Angles(0, -math.pi / 2, 0),
				{ name = "Bow", color = i == 1 and C.Red or C.DarkOlive, mat = M.Metal }
			)
			B.part(
				f,
				V(8, 5, 6),
				boat * CFrame.new(6, 5, 0),
				{ name = "Wheelhouse", color = C.White, mat = M.Metal }
			)
			B.part(
				f,
				V(8.1, 1.4, 6.1),
				boat * CFrame.new(6, 6, 0),
				{ name = "WheelhouseGlass", color = C.Black, mat = Enum.Material.Glass, canCollide = false }
			)
		end
	end
	-- dock crane on the quay
	local crane = cf * CFrame.new(w / 2 - quayW / 2, 1.2, -40)
	for _, s in { { -4, -4 }, { 4, -4 }, { -4, 4 }, { 4, 4 } } do
		B.part(
			f,
			V(1, 26, 1),
			crane * CFrame.new(s[1], 13, s[2]),
			{ name = "CraneLeg", color = C.Amber, mat = M.Metal }
		)
	end
	B.part(
		f,
		V(10, 2, 10),
		crane * CFrame.new(0, 27, 0),
		{ name = "CraneDeck", color = C.Amber, mat = M.Metal }
	)
	B.part(
		f,
		V(44, 1.6, 2),
		crane * CFrame.new(-16, 29, 0),
		{ name = "CraneBoom", color = C.Amber, mat = M.Metal }
	)
	B.part(
		f,
		V(0.3, 14, 0.3),
		crane * CFrame.new(-34, 21, 0),
		{ name = "CraneCable", color = C.Black, mat = M.Metal, canCollide = false }
	)
	for _, z in { 30, 46, 120 } do
		boxContainer(f, cf * CFrame.new(w / 2 - quayW / 2, 1.2, z), z == 46 and C.Rust or C.CivBlue)
	end
	for z = -140, 140, 35 do
		B.cylinder(
			f,
			0.6,
			1.4,
			cf * CFrame.new(w / 2 - quayW + 1.4, 1.9, z),
			{ name = "Bollard", color = C.DarkSteel, mat = M.Metal }
		)
	end
	Kits.lamp(f, cf * CFrame.new(w / 2 - 2, 1.2, -110))
	Kits.lamp(f, cf * CFrame.new(w / 2 - 2, 1.2, 75))
	local q = w / 2 - quayW / 2
	markers(
		f,
		cf,
		l,
		{ { q, -120 }, { q - 2, -60 }, { q, 10 }, { q + 2, 70 }, { q, 135 }, { q - 3, 95 } },
		1.2
	)
end

-- Ironworks container port: a seeded maze of 1-2 high container stacks, a gantry crane and floodlights.
builders.containerPort = function(f, cf, l)
	local cfg = Config.get("Landmarks").port
	local rng = Random.new(cfg.seed)
	local w, d = cfg.cols * cfg.cellW, cfg.rows * cfg.cellD
	B.part(
		f,
		V(w + 10, 0.3, d + 10),
		cf * CFrame.new(0, 0.15, 0),
		{ name = "PortSlab", color = C.Asphalt, mat = M.Concrete }
	)
	local colors = { C.Rust, C.CivBlue, C.DarkOlive, C.Red, C.Steel }
	local open = {}
	for c = 1, cfg.cols do
		for r = 1, cfg.rows do
			-- a guaranteed main lane through the middle row and column so the maze always has a way through
			local lane = c == math.ceil(cfg.cols / 2)
				or r == math.ceil(cfg.rows / 2)
				or rng:NextNumber() < cfg.open
			local x = -w / 2 + (c - 0.5) * cfg.cellW
			local z = -d / 2 + (r - 0.5) * cfg.cellD
			if lane then
				table.insert(open, { x, z })
			else
				local col = colors[rng:NextInteger(1, #colors)]
				local yaw = rng:NextNumber() < 0.5 and 0 or math.pi / 2
				boxContainer(f, cf * CFrame.new(x, 0.3, z) * CFrame.Angles(0, yaw, 0), col)
				if rng:NextNumber() < 0.45 then
					boxContainer(
						f,
						cf * CFrame.new(x, 9, z) * CFrame.Angles(0, yaw, 0),
						colors[rng:NextInteger(1, #colors)]
					)
				end
			end
		end
	end
	-- gantry crane straddling the east edge
	local g = cf * CFrame.new(w / 2 + 2, 0, 0)
	for _, s in { { -6, -30 }, { 6, -30 }, { -6, 30 }, { 6, 30 } } do
		B.part(
			f,
			V(1.2, 30, 1.2),
			g * CFrame.new(s[1], 15, s[2]),
			{ name = "GantryLeg", color = C.Amber, mat = M.Metal }
		)
	end
	for _, sz in { -30, 30 } do
		B.part(
			f,
			V(14, 2, 2),
			g * CFrame.new(0, 30, sz),
			{ name = "GantryBeam", color = C.Amber, mat = M.Metal }
		)
	end
	B.part(
		f,
		V(3, 2, 62),
		g * CFrame.new(0, 31.5, 0),
		{ name = "GantryRail", color = C.Amber, mat = M.Metal }
	)
	B.part(f, V(5, 3, 5), g * CFrame.new(0, 29, 8), { name = "Spreader", color = C.DarkSteel, mat = M.Metal })
	for _, s in { { -w / 2 - 3, -d / 2 - 3 }, { -w / 2 - 3, d / 2 + 3 }, { w / 2 + 10, d / 2 + 3 } } do
		gridLight(f, cf * CFrame.new(s[1], 0, s[2]), 16)
	end
	-- loot in open cells (elite: `Rich`), zombies roam the lanes
	local spots = {}
	for i = 1, #open, math.max(1, math.floor(#open / 8)) do
		table.insert(spots, open[i])
	end
	markers(f, cf, l, spots, 0.3, true)
end

-- Ironworks power substation: fenced yard, transformers, pylons, control hut with the breaker panel (LandmarkService).
builders.substation = function(f, cf, l)
	local w, d = l.size[1], l.size[2]
	B.part(f, V(w, 0.3, d), cf * CFrame.new(0, 0.15, 0), { name = "Gravel", color = C.Steel, mat = M.Slate })
	for _, side in { { 0, d / 2, w, 0 }, { 0, -d / 2, w, 0 }, { -w / 2, 0, d, 90 } } do
		Kits.fence(f, cf * CFrame.new(side[1], 0, side[2]) * CFrame.Angles(0, math.rad(side[4]), 0), side[3])
	end
	-- east fence leaves a 10-stud gate
	Kits.fence(f, cf * CFrame.new(w / 2, 0, -d / 4 - 2.5) * CFrame.Angles(0, math.rad(90), 0), d / 2 - 5)
	Kits.fence(f, cf * CFrame.new(w / 2, 0, d / 4 + 2.5) * CFrame.Angles(0, math.rad(90), 0), d / 2 - 5)
	for i, x in { -20, -8, 4 } do
		local t = cf * CFrame.new(x, 0, -8)
		B.part(
			f,
			V(6, 7, 5),
			t * CFrame.new(0, 3.8, 0),
			{ name = "Transformer", color = C.DarkOlive, mat = M.Metal }
		)
		for k = -2, 2 do
			B.part(
				f,
				V(0.2, 5, 6),
				t * CFrame.new(k, 3.8, 0),
				{ name = "Fin", color = C.DarkSteel, mat = M.Metal, canCollide = false }
			)
		end
		for _, ix in { -1.5, 0, 1.5 } do
			B.cylinder(
				f,
				0.35,
				2.4,
				t * CFrame.new(ix, 8.5, 0),
				{ name = "Insulator", color = C.White, mat = M.Plastic }
			)
		end
		if i == 2 then
			B.part(
				f,
				V(1.2, 1.2, 0.1),
				t * CFrame.new(0, 4, 2.55),
				{ name = "HazardPlate", color = C.Amber, mat = M.Plastic, canCollide = false }
			)
		end
	end
	for _, x in { -24, 10 } do
		local p = cf * CFrame.new(x, 0, 10)
		B.part(f, V(1, 22, 1), p * CFrame.new(-3, 11, 0), { name = "Pylon", color = C.Steel, mat = M.Metal })
		B.part(f, V(1, 22, 1), p * CFrame.new(3, 11, 0), { name = "Pylon", color = C.Steel, mat = M.Metal })
		B.part(
			f,
			V(10, 0.8, 0.8),
			p * CFrame.new(0, 21, 0),
			{ name = "PylonArm", color = C.Steel, mat = M.Metal }
		)
	end
	local door, interior = LayoutBuilder.fittings(l.zone, "Substation")
	local hut = Buildings.build(f, cf * CFrame.new(18, 0.3, 8), {
		name = "SubstationHut",
		w = 18,
		d = 14,
		floors = 1,
		color = C.Concrete,
		loot = 0,
		zombies = 0,
		zone = l.zone,
		door = door,
		interior = interior,
	})
	hut:SetAttribute("Poi", l.id)
	-- breaker panel beside the hut door: restores power to the district
	local panelCf = cf * CFrame.new(24, 0.3, 15.6)
	B.part(
		f,
		V(3, 5, 0.8),
		panelCf * CFrame.new(0, 3, 0),
		{ name = "BreakerPanel", color = C.DarkSteel, mat = M.Metal }
	)
	local lamp = B.part(
		f,
		V(0.6, 0.6, 0.2),
		panelCf * CFrame.new(0, 5, 0.45),
		{ name = "PowerLamp", color = C.Red, mat = M.Neon, canCollide = false }
	)
	lamp:SetAttribute("PowerLamp", true)
	interact(
		f,
		panelCf * CFrame.new(0, 2.6, 2),
		"SubstationPower",
		"poi.substation",
		Config.get("Landmarks").power.hold,
		"power.restore"
	)
	gridLight(f, cf * CFrame.new(-w / 2 + 3, 0, d / 2 - 3), 14)
	gridLight(f, cf * CFrame.new(w / 2 - 3, 0, -d / 2 + 3), 14)
	markers(f, cf, l, { { -14, 4 }, { 0, 14 }, { -26, -16 }, { 20, -14 } }, 0.3)
end

-- Ironworks scrapyard: fenced lot of stacked wrecks, scrap heaps, a crusher and a magnet crane.
builders.scrapyard = function(f, cf, l)
	local w, d = l.size[1], l.size[2]
	B.part(f, V(w, 0.3, d), cf * CFrame.new(0, 0.15, 0), { name = "Dirt", color = C.Dirt, mat = M.Slate })
	for _, side in { { 0, -d / 2, w, 0 }, { -w / 2, 0, d, 90 }, { w / 2, 0, d, 90 } } do
		Kits.fence(f, cf * CFrame.new(side[1], 0, side[2]) * CFrame.Angles(0, math.rad(side[4]), 0), side[3])
	end
	local rng = Random.new(77)
	local colors = { C.Rust, C.Steel, C.DarkOlive, C.Khaki, C.CivBlue }
	for i = 1, 9 do
		local x, z = -w / 2 + 10 + ((i - 1) % 3) * 16, -d / 2 + 12 + math.floor((i - 1) / 3) * 18
		local base = cf * CFrame.new(x, 0.3, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		Kits.vehicleWreck(f, base, colors[rng:NextInteger(1, #colors)])
		if i % 2 == 1 then
			Kits.vehicleWreck(
				f,
				base * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, 0.4, 0.15),
				colors[rng:NextInteger(1, #colors)]
			)
		end
	end
	for _, h in { { 18, -18, 9 }, { 30, 10, 7 }, { 8, 22, 6 } } do
		B.wedge(
			f,
			V(h[3] * 2, h[3], h[3] * 1.6),
			cf * CFrame.new(h[1], h[3] / 2, h[2]),
			{ name = "ScrapHeap", color = C.Rust, mat = M.Metal }
		)
		B.wedge(
			f,
			V(h[3] * 2, h[3], h[3] * 1.6),
			cf * CFrame.new(h[1], h[3] / 2, h[2] - h[3] * 1.6) * CFrame.Angles(0, math.pi, 0),
			{ name = "ScrapHeap", color = C.Rust, mat = M.Metal }
		)
	end
	-- crusher
	local cr = cf * CFrame.new(w / 2 - 12, 0.3, -d / 2 + 10)
	B.part(f, V(10, 6, 7), cr * CFrame.new(0, 3, 0), { name = "Crusher", color = C.Amber, mat = M.Metal })
	B.part(
		f,
		V(9, 2, 6),
		cr * CFrame.new(0, 7.5, 0),
		{ name = "CrusherPress", color = C.DarkSteel, mat = M.Metal }
	)
	B.part(
		f,
		V(5, 2.6, 5),
		cr * CFrame.new(-8, 1.3, 0) * CFrame.Angles(0, 0.3, 0),
		{ name = "CrushedCar", color = C.Rust, mat = M.Metal }
	)
	-- magnet crane
	local mc = cf * CFrame.new(-4, 0.3, 6)
	B.part(f, V(6, 3, 8), mc * CFrame.new(0, 1.5, 0), { name = "CraneCab", color = C.Amber, mat = M.Metal })
	B.part(
		f,
		V(1.4, 1.4, 26),
		mc * CFrame.new(0, 10, -10) * CFrame.Angles(math.rad(-25), 0, 0),
		{ name = "CraneArm", color = C.Amber, mat = M.Metal }
	)
	B.cylinder(
		f,
		2.4,
		0.8,
		mc * CFrame.new(0, 9.5, -22),
		{ name = "Magnet", color = C.DarkSteel, mat = M.Metal }
	)
	local door, interior = LayoutBuilder.fittings(l.zone, "Scrapyard")
	local office = Buildings.build(f, cf * CFrame.new(w / 2 - 12, 0.3, d / 2 - 10), {
		name = "ScrapyardOffice",
		w = 16,
		d = 14,
		floors = 1,
		color = C.Khaki,
		loot = 1,
		zombies = 0,
		zone = l.zone,
		door = door,
		interior = interior,
	})
	office:SetAttribute("Poi", l.id)
	gridLight(f, cf * CFrame.new(0, 0.3, -d / 2 + 3), 14)
	markers(f, cf, l, { { -30, -8 }, { -14, 10 }, { 4, -24 }, { 24, -6 }, { -28, 24 } }, 0.3)
end

-- Blackpine lookout tower: tall watchtower, rich loot up top (sniper nest), a few infected around the base.
builders.lookout = function(f, cf, l)
	local h = 26
	Kits.tower(f, cf, h)
	for i = 1, l.loot or 0 do
		marker(f, cf * CFrame.new(-2 + i, h + 1.3, -2), "LootSpawn", l, true)
	end
	for i = 1, l.zombies or 0 do
		marker(f, cf * CFrame.new(i * 5 - 8, 3, 9), "ZombieSpawn", l)
	end
end

-- Blackpine plane wreck: broken fuselage, torn wing, tail fin, engines, scorched ground and a debris trail.
builders.planeWreck = function(f, cf, l)
	local w, d = l.size[1], l.size[2]
	-- scorched ground: overlapping rotated patches instead of one hard rectangle
	for k, p in
		{
			{ 0, 0, w * 0.75, d * 0.6, 0.3 },
			{ -14, 4, w * 0.45, d * 0.5, -0.5 },
			{ 16, -6, w * 0.4, d * 0.45, 0.9 },
		}
	do
		local patch = B.part(
			f,
			V(p[3], 0.1, p[4]),
			cf * CFrame.new(p[1], 0.05 + k * 0.01, p[2]) * CFrame.Angles(0, p[5], 0),
			{ name = "Scorch", color = C.Black, mat = M.Slate, canCollide = false }
		)
		patch.Transparency = 0.1 + k * 0.12
	end
	local fwd = cf * CFrame.new(-12, 3.6, 2) * CFrame.Angles(0, math.rad(12), math.rad(8))
	B.cylinder(
		f,
		4,
		24,
		fwd * CFrame.Angles(0, 0, math.rad(90)),
		{ name = "FuselageFront", color = C.White, mat = M.Metal }
	)
	B.ball(f, V(8, 8, 8), fwd * CFrame.new(-12, 0, 0), { name = "Nose", color = C.White, mat = M.Metal })
	B.part(
		f,
		V(18, 1, 8.2),
		fwd * CFrame.new(0, 1.6, 0),
		{ name = "WindowBand", color = C.DarkSteel, mat = Enum.Material.Glass, canCollide = false }
	)
	local aft = cf * CFrame.new(16, 3.2, -6) * CFrame.Angles(0, math.rad(-20), math.rad(-5))
	B.cylinder(
		f,
		3.6,
		18,
		aft * CFrame.Angles(0, 0, math.rad(90)),
		{ name = "FuselageAft", color = C.White, mat = M.Metal }
	)
	B.wedge(
		f,
		V(1, 9, 8),
		aft * CFrame.new(9, 7, 0) * CFrame.Angles(0, math.pi / 2, 0),
		{ name = "TailFin", color = C.Red, mat = M.Metal }
	)
	B.part(
		f,
		V(1, 0.6, 12),
		aft * CFrame.new(8, 3.4, 0),
		{ name = "Stabilizer", color = C.White, mat = M.Metal }
	)
	-- wings: one attached (cracked), one torn off and lying in the trees
	B.part(
		f,
		V(8, 0.8, 26),
		fwd * CFrame.new(2, -2.2, -14) * CFrame.Angles(math.rad(-6), 0, 0),
		{ name = "Wing", color = C.White, mat = M.Metal }
	)
	B.part(
		f,
		V(7, 0.8, 22),
		cf * CFrame.new(-4, 1, 18) * CFrame.Angles(math.rad(14), math.rad(40), 0),
		{ name = "WingTorn", color = C.White, mat = M.Metal }
	)
	for i, p in { { 0, -2.6, -10 }, { -8, 1.8, 15 } } do
		B.cylinder(
			f,
			1.6,
			5,
			(i == 1 and fwd or cf) * CFrame.new(p[1], p[2], p[3]) * CFrame.Angles(0, 0, math.rad(90)),
			{ name = "Engine", color = C.DarkSteel, mat = M.Metal }
		)
	end
	local rng = Random.new(99)
	for i = 1, 10 do
		local x, z = rng:NextNumber(-w / 2 + 4, w / 2 - 4), rng:NextNumber(-d / 2 + 3, d / 2 - 3)
		B.part(
			f,
			V(rng:NextNumber(1, 3.5), rng:NextNumber(0.2, 1), rng:NextNumber(1, 3)),
			cf * CFrame.new(x, 0.4, z) * CFrame.Angles(rng:NextNumber(0, 0.6), rng:NextNumber(0, 3), 0),
			{
				name = "Debris",
				color = i % 3 == 0 and C.Black or C.White,
				mat = M.Metal,
				canCollide = false,
			}
		)
	end
	local fire = B.part(
		f,
		V(2, 1.4, 2),
		cf * CFrame.new(20, 0.8, -12),
		{ name = "WreckFire", color = C.Amber, mat = M.Neon, canCollide = false }
	)
	local pl = Instance.new("PointLight")
	pl.Range, pl.Brightness, pl.Color = 20, 1.4, Color3.fromRGB(255, 150, 70)
	pl.Parent = fire
	CollectionService:AddTag(fire, "FlickerLight")
	Kits.militaryCrate(f, cf * CFrame.new(-2, 0, -12) * CFrame.Angles(0, 0.7, 0.1))
	markers(f, cf, l, { { -6, -14 }, { 6, 10 }, { -20, 8 }, { 24, -2 } }, 0, true)
end

-- Phase E7 ---------------------------------------------------------------------------------------------------------

-- toxic water volume (EnvironmentService slows + burns anyone wading in it)
local function hazardWater(parent: Instance, size: Vector3, cf: CFrame)
	local w = B.part(parent, size, cf, {
		name = "ToxicWater",
		color = Color3.fromRGB(58, 74, 40),
		mat = Enum.Material.Glass,
		canCollide = false,
		tag = "HazardWater",
	})
	w.Transparency = 0.25
	return w
end

-- Raven radar station: fenced pad, radar dome, a spinning dish (client-side spin, tag "Spin"), operator hut + console.
builders.radarStation = function(f, cf, l)
	local w, d = l.size[1], l.size[2]
	B.part(
		f,
		V(w, 0.3, d),
		cf * CFrame.new(0, 0.15, 0),
		{ name = "RadarPad", color = C.Concrete, mat = M.Concrete }
	)
	for _, side in { { 0, d / 2, w, 0 }, { 0, -d / 2, w, 0 }, { -w / 2, 0, d, 90 } } do
		Kits.fence(f, cf * CFrame.new(side[1], 0, side[2]) * CFrame.Angles(0, math.rad(side[4]), 0), side[3])
	end
	-- lattice tower + dish
	local t = cf * CFrame.new(-6, 0, -6)
	for _, s in { { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } } do
		B.part(
			f,
			V(0.8, 18, 0.8),
			t * CFrame.new(s[1], 9, s[2]),
			{ name = "RadarLeg", color = C.Steel, mat = M.Metal }
		)
	end
	B.part(
		f,
		V(8, 1, 8),
		t * CFrame.new(0, 18.5, 0),
		{ name = "RadarDeck", color = C.DarkSteel, mat = M.Metal }
	)
	local hub = B.part(
		f,
		V(1.6, 2, 1.6),
		t * CFrame.new(0, 20, 0),
		{ name = "DishHub", color = C.DarkSteel, mat = M.Metal }
	)
	local dish = B.part(
		f,
		V(14, 5, 1),
		t * CFrame.new(0, 22.5, 0.8) * CFrame.Angles(math.rad(-15), 0, 0),
		{ name = "RadarDish", color = C.White, mat = M.Metal, canCollide = false }
	)
	dish:SetAttribute("SpinPivot", hub.CFrame)
	dish:SetAttribute("SpinRPM", 10)
	CollectionService:AddTag(dish, "Spin")
	B.ball(
		f,
		V(12, 12, 12),
		cf * CFrame.new(12, 6, 8),
		{ name = "RadarDome", color = C.White, mat = M.Plastic }
	)
	B.cylinder(
		f,
		6.2,
		5,
		cf * CFrame.new(12, 2.5, 8),
		{ name = "DomeBase", color = C.Concrete, mat = M.Concrete }
	)
	local door, interior = LayoutBuilder.fittings(l.zone, "RadarHut")
	local hut = Buildings.build(f, cf * CFrame.new(8, 0.3, -10), {
		name = "RadarHut",
		w = 16,
		d = 12,
		floors = 1,
		color = C.Khaki,
		loot = 0,
		zombies = 0,
		zone = l.zone,
		door = door,
		interior = interior,
	})
	hut:SetAttribute("Poi", l.id)
	local console = cf * CFrame.new(1, 0.3, 0)
	B.part(
		f,
		V(4, 3.4, 2),
		console * CFrame.new(0, 1.7, 0),
		{ name = "RadarConsole", color = C.DarkSteel, mat = M.Metal }
	)
	B.part(
		f,
		V(3, 1.6, 0.2),
		console * CFrame.new(0, 3, 1.05) * CFrame.Angles(math.rad(-20), 0, 0),
		{ name = "RadarScreen", color = Color3.fromRGB(70, 200, 110), mat = M.Neon, canCollide = false }
	)
	interact(
		f,
		console * CFrame.new(0, 2.6, 2.6),
		"RadarScan",
		l.locKey,
		Config.get("Landmarks").radar.hold,
		"radar.scan"
	)
	markers(f, cf, l, { { -12, 10 }, { 10, 14 }, { -14, -12 }, { 14, -2 } }, 0.3)
end

-- Raven cargo depot: open-sided freight shed, pallets, cargo containers, a forklift and an air-cargo crate pile.
builders.cargoDepot = function(f, cf, l)
	local w, d = l.size[1], l.size[2]
	B.part(
		f,
		V(w, 0.3, d),
		cf * CFrame.new(0, 0.15, 0),
		{ name = "DepotSlab", color = C.Concrete, mat = M.Concrete }
	)
	local shed = cf * CFrame.new(-6, 0, 0)
	for x = -18, 18, 12 do
		for _, z in { -12, 12 } do
			B.part(
				f,
				V(1, 14, 1),
				shed * CFrame.new(x, 7, z),
				{ name = "ShedPost", color = C.DarkSteel, mat = M.Metal }
			)
		end
	end
	B.part(
		f,
		V(40, 1, 28),
		shed * CFrame.new(0, 14.5, 0),
		{ name = "ShedRoof", color = C.Steel, mat = M.Metal }
	)
	B.part(
		f,
		V(40, 14, 1),
		shed * CFrame.new(0, 7, -14),
		{ name = "ShedBack", color = C.Steel, mat = M.Metal }
	)
	for i, x in { -14, -6, 2, 10 } do
		local pallet = shed * CFrame.new(x, 0.3, (i % 2 == 0) and -6 or 4)
		B.part(
			f,
			V(5, 0.6, 5),
			pallet * CFrame.new(0, 0.3, 0),
			{ name = "Pallet", color = C.Wood, mat = M.Wood }
		)
		B.part(
			f,
			V(4.4, 3 + i % 3, 4.4),
			pallet * CFrame.new(0, 2.1 + (i % 3) / 2, 0),
			{ name = "Cargo", color = i % 2 == 0 and C.Olive or C.Khaki, mat = M.Fabric }
		)
	end
	boxContainer(f, cf * CFrame.new(w / 2 - 6, 0.3, -12), C.DarkOlive)
	boxContainer(f, cf * CFrame.new(w / 2 - 6, 0.3, 8), C.Rust)
	-- forklift
	local fk = cf * CFrame.new(12, 0.3, 14) * CFrame.Angles(0, 0.5, 0)
	B.part(f, V(3.6, 3, 5), fk * CFrame.new(0, 2, 0), { name = "Forklift", color = C.Amber, mat = M.Metal })
	B.part(
		f,
		V(3.6, 0.3, 3),
		fk * CFrame.new(0, 5.2, 0.6),
		{ name = "ForkliftRoof", color = C.Black, mat = M.Metal }
	)
	B.part(
		f,
		V(0.4, 7, 0.4),
		fk * CFrame.new(-1.4, 3.8, -2.7),
		{ name = "Mast", color = C.DarkSteel, mat = M.Metal }
	)
	B.part(
		f,
		V(0.4, 7, 0.4),
		fk * CFrame.new(1.4, 3.8, -2.7),
		{ name = "Mast", color = C.DarkSteel, mat = M.Metal }
	)
	B.part(
		f,
		V(3, 0.3, 3),
		fk * CFrame.new(0, 1, -4.4),
		{ name = "Forks", color = C.DarkSteel, mat = M.Metal }
	)
	Kits.militaryCrate(f, cf * CFrame.new(-20, 0.3, 16))
	Kits.militaryCrate(f, cf * CFrame.new(-20, 2.3, 16) * CFrame.Angles(0, 0.3, 0))
	Kits.lamp(f, cf * CFrame.new(-w / 2 + 2, 0.3, d / 2 - 2))
	markers(f, cf, l, { { -14, -2 }, { 0, 8 }, { 14, -4 }, { -2, -8 }, { 18, 18 } }, 0.3, true)
end

-- Deadwater spillway tunnel: concrete culvert running toward the dam, flooded with toxic water except a dry ledge.
builders.floodedTunnel = function(f, cf, l)
	local w, d = l.size[1], l.size[2]
	local h = 12
	B.part(
		f,
		V(w, 0.6, d),
		cf * CFrame.new(0, -0.3, 0),
		{ name = "CulvertBed", color = C.DarkSteel, mat = M.Concrete }
	)
	for _, sx in { -1, 1 } do
		B.part(
			f,
			V(1.5, h, d),
			cf * CFrame.new(sx * (w / 2 - 0.75), h / 2, 0),
			{ name = "CulvertWall", color = C.Concrete, mat = M.Concrete }
		)
	end
	B.part(
		f,
		V(w, 1.5, d - 12),
		cf * CFrame.new(0, h + 0.75, -6),
		{ name = "CulvertRoof", color = C.Concrete, mat = M.Concrete }
	)
	-- dry ledge along the east wall
	B.part(
		f,
		V(5, 2.4, d),
		cf * CFrame.new(w / 2 - 4, 1.2, 0),
		{ name = "Ledge", color = C.Concrete, mat = M.Concrete }
	)
	B.part(
		f,
		V(0.3, 0.05, d),
		cf * CFrame.new(w / 2 - 6.4, 2.42, 0),
		{ name = "LedgeEdge", color = C.Amber, mat = M.Plastic, canCollide = false }
	)
	hazardWater(f, V(w - 8, 2, d), cf * CFrame.new(-2.5, 0.9, 0))
	-- grate at the dam end, rusted pipes, a stuck maintenance cart
	B.part(
		f,
		V(w - 3, h, 0.6),
		cf * CFrame.new(0, h / 2, -d / 2 + 0.3),
		{ name = "Grate", color = C.Rust, mat = Enum.Material.DiamondPlate }
	)
	for _, y in { 4, 8 } do
		B.cylinder(
			f,
			0.8,
			d - 4,
			cf * CFrame.new(-w / 2 + 2, y, 0) * CFrame.Angles(math.rad(90), 0, 0),
			{ name = "Pipe", color = C.Rust, mat = M.Metal }
		)
	end
	B.part(
		f,
		V(4, 3, 6),
		cf * CFrame.new(-4, 1.2, 14) * CFrame.Angles(0, 0.2, 0.25),
		{ name = "SunkCart", color = C.Amber, mat = M.Metal }
	)
	for i = 1, 3 do
		local lamp = B.part(
			f,
			V(2, 0.3, 1),
			cf * CFrame.new(0, h - 0.4, -d / 2 + i * d / 4),
			{ name = "CulvertLight", color = C.White, mat = M.Neon, canCollide = false }
		)
		local pl = Instance.new("PointLight")
		pl.Range, pl.Brightness, pl.Color = 16, 0.5, Color3.fromRGB(180, 230, 160)
		pl.Parent = lamp
		CollectionService:AddTag(lamp, "FlickerLight")
	end
	-- loot sits on the dry ledge; infected wade in the water
	local spots = {}
	for z = -d / 2 + 10, d / 2 - 10, 16 do
		table.insert(spots, { w / 2 - 4, z })
	end
	for i = 1, l.loot or 0 do
		local s = spots[(i - 1) % #spots + 1]
		marker(f, cf * CFrame.new(s[1], 3.4, s[2]), "LootSpawn", l)
	end
	for i = 1, l.zombies or 0 do
		marker(f, cf * CFrame.new(-4, 3, -d / 2 + i * d / ((l.zombies or 1) + 1)), "ZombieSpawn", l)
	end
end

-- Deadwater marsh: toxic pools joined by boardwalks, dead trees, a half-sunk boat and reeds.
builders.marsh = function(f, cf, l)
	local w, d = l.size[1], l.size[2]
	local rng = Random.new(512)
	B.part(
		f,
		V(w, 0.2, d),
		cf * CFrame.new(0, 0.1, 0),
		{ name = "Mud", color = Color3.fromRGB(70, 62, 44), mat = M.Slate }
	)
	local pools = { { -48, -14, 50, 34 }, { 10, 16, 56, 30 }, { 54, -18, 40, 28 } }
	for _, p in pools do
		hazardWater(f, V(p[3], 1.2, p[4]), cf * CFrame.new(p[1], 0.5, p[2]))
	end
	-- boardwalk zig-zag across the pools (raised above the water, so walking it is safe)
	local walk = { { -w / 2 + 4, 0 }, { -30, 0 }, { -30, 22 }, { 30, 22 }, { 30, -2 }, { w / 2 - 4, -2 } }
	for i = 1, #walk - 1 do
		local a, b = walk[i], walk[i + 1]
		local mid = Vector3.new((a[1] + b[1]) / 2, 0, (a[2] + b[2]) / 2)
		local len = math.max(math.abs(a[1] - b[1]), math.abs(a[2] - b[2])) + 4
		local alongX = math.abs(a[1] - b[1]) > math.abs(a[2] - b[2])
		B.part(
			f,
			if alongX then V(len, 0.6, 4) else V(4, 0.6, len),
			cf * CFrame.new(mid.X, 2.2, mid.Z),
			{ name = "Boardwalk", color = C.Wood, mat = M.Wood }
		)
		for k = 0, 1 do
			local t = (k + 0.5) / 2
			local px, pz = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
			B.part(
				f,
				V(0.8, 2.4, 0.8),
				cf * CFrame.new(px, 0.9, pz),
				{ name = "Post", color = C.DarkSteel, mat = M.Wood }
			)
		end
	end
	-- dead trees and reeds
	for i = 1, 8 do
		local x, z = rng:NextNumber(-w / 2 + 6, w / 2 - 6), rng:NextNumber(-d / 2 + 6, d / 2 - 6)
		local hgt = rng:NextNumber(10, 18)
		B.part(
			f,
			V(1, hgt, 1),
			cf
				* CFrame.new(x, hgt / 2, z)
				* CFrame.Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.15, 0.15)),
			{ name = "DeadTree", color = C.DarkSteel, mat = M.Wood }
		)
		B.part(
			f,
			V(0.5, 0.5, 6),
			cf * CFrame.new(x, hgt * 0.7, z + 2) * CFrame.Angles(0.6, i, 0),
			{ name = "DeadBranch", color = C.DarkSteel, mat = M.Wood, canCollide = false }
		)
	end
	for i = 1, 14 do
		local x, z = rng:NextNumber(-w / 2 + 3, w / 2 - 3), rng:NextNumber(-d / 2 + 3, d / 2 - 3)
		B.part(
			f,
			V(0.3, 3, 0.3),
			cf * CFrame.new(x, 1.5, z) * CFrame.Angles(0, 0, rng:NextNumber(-0.3, 0.3)),
			{ name = "Reed", color = C.Khaki, mat = M.Grass, canCollide = false }
		)
		if i % 2 == 0 then
			B.part(
				f,
				V(0.3, 2.4, 0.3),
				cf * CFrame.new(x + 0.6, 1.2, z + 0.3),
				{ name = "Reed", color = C.Olive, mat = M.Grass, canCollide = false }
			)
		end
	end
	-- half-sunk boat in the middle pool
	local boat = cf * CFrame.new(14, 0.4, 14) * CFrame.Angles(math.rad(14), 0.8, math.rad(-9))
	B.part(f, V(14, 2.6, 5), boat, { name = "SunkBoat", color = C.CivBlue, mat = M.Wood })
	B.part(f, V(4, 2, 3), boat * CFrame.new(2, 2, 0), { name = "SunkCabin", color = C.White, mat = M.Wood })
	markers(f, cf, l, { { -30, 8 }, { -8, 22 }, { 12, 22 }, { 30, 10 }, { -52, 0 } }, 2.5) -- on the boardwalk
end

-- build -------------------------------------------------------------------------------------------------------------

function L.build(root: Instance): Folder
	local zones = Config.get("Zones")
	local groundY = Config.get("Shelter").groundY
	local folder = Instance.new("Folder")
	folder.Name = "Landmarks"
	folder.Parent = root
	for _, l in Config.get("Landmarks").landmarks do
		local f = Instance.new("Folder")
		f.Name = l.id
		f.Parent = folder
		local x, z = ShelterLogic.world(zones, l.zone, l.pos)
		local y = l.ground or groundY[l.zone] or 0
		local cf = CFrame.new(x, y, z)
		builders[l.kind](f, cf, l)
		-- the POI's floating name label + map POI attribute on an anchor
		local anchor = B.part(
			f,
			V(1, 1, 1),
			cf * CFrame.new(0, 2, 0),
			{ name = "PoiAnchor", canCollide = false, canQuery = false, transparency = 1, tag = "ZoneLabel" }
		)
		anchor:SetAttribute("LocKey", l.locKey)
		f:SetAttribute("Poi", l.id)
	end
	return folder
end

return L
