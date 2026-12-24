--!strict
-- AEGIS Facility: surface campus (Config.ZoneLayouts.F) behind a perimeter fence, plus five enclosed sublevel halls
-- (Config.Facility) stacked below it: Cryo Storage, Containment Cells, Data Core, Fabrication Hall, Choir Chamber.
-- Each hall: shell, themed props, ceiling lights, an elevator up to the surface and one down to the next level,
-- puzzle props (lockers + card reader, breakers + clue panel, hack terminal) and zombie/loot markers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneF = {}
local WALL = 2

local function marker(parent: Instance, cf: CFrame, tag: string)
	local m = B.part(
		parent,
		Vector3.new(1, 1, 1),
		cf,
		{ name = tag, canCollide = false, transparency = 1, tag = tag }
	)
	m:SetAttribute("Zone", "F")
end

local function hall(
	parent: Instance,
	floorCF: CFrame,
	size: { number },
	color: Color3,
	light: Color3,
	id: string
): Folder
	local C, M = Palette.Color, Palette.Mat
	local f = Instance.new("Folder")
	f.Name = id
	f.Parent = parent
	local w, h, d = size[1], size[2], size[3]
	B.part(
		f,
		Vector3.new(w, WALL, d),
		floorCF * CFrame.new(0, -WALL / 2, 0),
		{ name = "Floor", color = C.Concrete, mat = M.Concrete }
	)
	B.part(
		f,
		Vector3.new(w, WALL, d),
		floorCF * CFrame.new(0, h + WALL / 2, 0),
		{ name = "Ceiling", color = C.DarkSteel, mat = M.Metal }
	)
	for _, side in
		{ { 0, d / 2, w, WALL }, { 0, -d / 2, w, WALL }, { w / 2, 0, WALL, d }, { -w / 2, 0, WALL, d } }
	do
		B.part(
			f,
			Vector3.new(side[3], h, side[4]),
			floorCF * CFrame.new(side[1], h / 2, side[2]),
			{ name = "Wall", color = color, mat = M.Concrete }
		)
	end
	-- ceiling lamps (lights are the only illumination underground)
	for x = -1, 1 do
		for z = -1, 1 do
			local lamp = B.part(
				f,
				Vector3.new(6, 0.4, 2),
				floorCF * CFrame.new(x * w / 3, h - 0.3, z * d / 3),
				{ name = "Lamp", color = light, mat = M.Neon, canCollide = false }
			)
			local pl = Instance.new("PointLight")
			pl.Color, pl.Range, pl.Brightness = light, 32, 1.2
			pl.Parent = lamp
		end
	end
	-- pillars for cover
	for _, p in { { -25, -25 }, { 25, -25 }, { -25, 25 }, { 25, 25 } } do
		B.part(
			f,
			Vector3.new(4, h, 4),
			floorCF * CFrame.new(p[1], h / 2, p[2]),
			{ name = "Pillar", color = C.Steel, mat = M.Concrete }
		)
	end
	return f
end

local function themeProps(f: Folder, cf: CFrame, theme: string, fac: any)
	local C, M = Palette.Color, Palette.Mat
	if theme == "cryo" then
		for i = 1, 8 do
			local x = (i - 4.5) * 11
			B.cylinder(
				f,
				2.2,
				8,
				cf * CFrame.new(x, 4, 46),
				{ name = "CryoPod", color = Color3.fromRGB(170, 210, 230), mat = Enum.Material.Glass }
			)
		end
		for i = 1, fac.lockers do
			local p = Layout.interact(
				f,
				cf * CFrame.new(-50 + (i - 1) * 8, 2.5, -50),
				"CryoLocker",
				"puzzle.locker",
				1.2
			)
			p:SetAttribute("Index", i)
			B.part(
				f,
				Vector3.new(4, 7, 2),
				cf * CFrame.new(-50 + (i - 1) * 8, 3.5, -54),
				{ name = "Locker", color = C.Steel, mat = M.Metal }
			)
		end
		B.part(
			f,
			Vector3.new(2, 3, 0.5),
			cf * CFrame.new(50, 4, -58),
			{ name = "CardReader", color = C.Black, mat = M.Metal }
		)
		Layout.interact(f, cf * CFrame.new(50, 3, -55), "CryoReader", "puzzle.reader", 1)
	elseif theme == "containment" then
		for i = 1, 6 do
			B.part(f, Vector3.new(14, 12, 0.4), cf * CFrame.new(-45 + (i - 1) * 18, 6, 40), {
				name = "CellGlass",
				color = Color3.fromRGB(150, 190, 200),
				mat = Enum.Material.Glass,
				transparency = 0.6,
			})
		end
		for i = 1, fac.breakers do
			local p = Layout.interact(
				f,
				cf * CFrame.new(-18 + (i - 1) * 12, 3, -56),
				"Breaker",
				"puzzle.breaker",
				0.4
			)
			p:SetAttribute("Index", i)
			local box = B.part(
				f,
				Vector3.new(3, 4, 1),
				cf * CFrame.new(-18 + (i - 1) * 12, 4, -58.5),
				{ name = "BreakerBox" .. i, color = C.Red, mat = M.Metal }
			)
			box:SetAttribute("Breaker", i)
		end
		B.part(
			f,
			Vector3.new(8, 5, 0.4),
			cf * CFrame.new(40, 6, -58.6),
			{ name = "CluePanel", color = C.Black, mat = M.Neon }
		)
		Layout.interact(f, cf * CFrame.new(40, 3, -55), "PowerClue", "puzzle.clue", 0.3)
	elseif theme == "datacore" then
		for x = -2, 2 do
			for z = -1, 1 do
				B.part(
					f,
					Vector3.new(4, 12, 8),
					cf * CFrame.new(x * 18, 6, z * 30 + 10),
					{ name = "ServerRack", color = C.Black, mat = M.Metal }
				)
			end
		end
		B.part(
			f,
			Vector3.new(4, 4, 2),
			cf * CFrame.new(0, 2, -50),
			{ name = "Terminal", color = C.DarkSteel, mat = M.Metal }
		)
		Layout.interact(f, cf * CFrame.new(0, 3, -47), "HackTerminal", "puzzle.hack", 0.8)
	elseif theme == "fabrication" then
		for i = 1, 4 do
			B.part(
				f,
				Vector3.new(16, 6, 6),
				cf * CFrame.new(-40 + (i - 1) * 26, 3, 30),
				{ name = "Assembler", color = C.Rust, mat = M.Metal }
			)
			B.part(
				f,
				Vector3.new(2, 14, 2),
				cf * CFrame.new(-40 + (i - 1) * 26, 13, 30),
				{ name = "Crane", color = C.Amber, mat = M.Metal }
			)
		end
	elseif theme == "choir" then
		-- the Chamber: a ring of fused bodies around a glowing column
		B.cylinder(f, 6, 18, cf * CFrame.new(0, 9, 0), { name = "ChoirColumn", color = C.Glow, mat = M.Neon })
		for k = 0, 11 do
			local a = k / 12 * math.pi * 2
			B.part(
				f,
				Vector3.new(3, 5, 3),
				cf * CFrame.new(math.cos(a) * 30, 2.5, math.sin(a) * 30),
				{ name = "Husk", color = C.Skin, mat = M.Rock }
			)
		end
		Layout.interact(f, cf * CFrame.new(0, 3, -40), "ChoirChamber", "puzzle.chamber", 1.5)
	end
end

function ZoneF.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "F")
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local fac = Config.get("Facility")
	-- perimeter fence; the south side has a 40-stud opening at the Security Gate
	local half = Config.get("ZoneLayouts").F.extras.fence
	local seg = (2 * half - 40) / 2
	for _, side in
		{
			{ 0, half, 2 * half, 0.4 },
			{ -half + seg / 2, -half, seg, 0.4 },
			{ half - seg / 2, -half, seg, 0.4 },
			{ half, 0, 0.4, 2 * half },
			{ -half, 0, 0.4, 2 * half },
		}
	do
		local fence = B.part(
			zone,
			Vector3.new(side[3], 10, side[4]),
			o * CFrame.new(side[1], 5, side[2]),
			{ name = "Fence", color = C.Steel, mat = Enum.Material.DiamondPlate, transparency = 0.3 }
		)
		game:GetService("CollectionService"):AddTag(fence, "Wire") -- bullets pass (E58)
	end
	Kits.sign(zone, o * CFrame.new(0, 0, -half - 6), "zone.F")
	local under = Instance.new("Folder")
	under.Name = "Sublevels"
	under.Parent = zone
	for i, sl in fac.sublevels do
		local floorCF = o * CFrame.new(sl.offset[1], -fac.depth * i, sl.offset[2])
		local light = Color3.fromRGB(sl.light[1], sl.light[2], sl.light[3])
		local f = hall(under, floorCF, fac.hall, C.Concrete, light, sl.id)
		themeProps(f, floorCF, sl.theme, fac)
		Layout.interact(f, floorCF * CFrame.new(-52, 3, 52), "ElevatorUp", "puzzle.elevatorUp", 0.8)
			:SetAttribute("Level", i)
		B.part(
			f,
			Vector3.new(10, 12, 1),
			floorCF * CFrame.new(-52, 6, 59),
			{ name = "ElevatorDoor", color = C.DarkSteel, mat = M.Metal }
		)
		if i < #fac.sublevels then
			Layout.interact(f, floorCF * CFrame.new(52, 3, 52), "Elevator" .. i, "puzzle.elevatorDown", 1.2)
				:SetAttribute("Level", i)
			B.part(
				f,
				Vector3.new(10, 12, 1),
				floorCF * CFrame.new(52, 6, 59),
				{ name = "ElevatorDoor", color = Color3.fromRGB(150, 120, 40), mat = M.Metal }
			)
		end
		local rng = Random.new(100 + i)
		for _ = 1, 6 do
			marker(
				f,
				floorCF * CFrame.new(rng:NextNumber(-45, 45), 2, rng:NextNumber(-45, 45)),
				"ZombieSpawn"
			)
		end
		for _ = 1, 3 do
			marker(f, floorCF * CFrame.new(rng:NextNumber(-45, 45), 1, rng:NextNumber(-45, 45)), "LootSpawn")
		end
	end
	return zone
end

return ZoneF
