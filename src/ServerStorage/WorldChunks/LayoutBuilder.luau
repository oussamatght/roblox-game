--!strict
-- Shared builder for data-driven zones (Config.ZoneLayouts): ground pad, POI buildings + interactables, a forward
-- outpost camp, deterministic prop scatter that avoids buildings, and zombie/loot markers. Not a zone itself
-- (WorldService only builds modules named Zone<Letter>).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Buildings = require(MF.Buildings)
local Config = require(ReplicatedStorage.Shared.Config)

local L = {}

-- Phase E6a: door + furniture settings for a building in a Shelter zone (nil, nil elsewhere).
function L.fittings(zoneId: string, name: string): (any?, any?)
	local cfg = Config.get("Shelter")
	if not table.find(cfg.zones, zoneId) then
		return nil, nil
	end
	local kind = cfg.byBuilding[name]
	local interior = kind and { pieces = cfg.interiors[kind], opts = cfg.furnish } or nil
	return cfg.door, interior
end

-- Phase E6a: footprints of safe houses and caches in a zone (zone-relative), so scatter keeps them clear.
function L.shelterFootprints(zoneId: string): { { x: number, z: number, r: number } }
	local cfg = Config.get("Shelter")
	local out = {}
	for _, sh in cfg.safehouses do
		if sh.zone == zoneId then
			table.insert(out, { x = sh.pos[1], z = sh.pos[2], r = math.max(sh.w, sh.d) * 0.75 + 8 })
		end
	end
	for _, c in cfg.caches do
		if c.zone == zoneId then
			table.insert(out, { x = c.pos[1], z = c.pos[2], r = 6 })
		end
	end
	-- Phase E6b landmarks
	for _, lm in Config.get("Landmarks").landmarks do
		if lm.zone == zoneId then
			table.insert(
				out,
				{ x = lm.pos[1], z = lm.pos[2], r = math.max(lm.size[1], lm.size[2]) * 0.55 + 6 }
			)
		end
	end
	return out
end

local function interact(parent: Instance, cf: CFrame, id: string, locKey: string, hold: number?)
	local p = B.part(
		parent,
		Vector3.new(3, 3, 3),
		cf,
		{ name = "Interact_" .. id, canCollide = false, transparency = 1, tag = "Interactable" }
	)
	p:SetAttribute("InteractId", id)
	p:SetAttribute("LocKey", locKey)
	local pp = Instance.new("ProximityPrompt")
	pp.ObjectText, pp.ActionText, pp.MaxActivationDistance, pp.RequiresLineOfSight, pp.HoldDuration =
		"", "", 10, false, hold or 0.5
	pp.Parent = p
	return p
end

-- Forward outpost: sandbag ring, tent, supply crate (resupply interact), radio mast, flag (recoloured when unlocked).
local function outpost(parent: Instance, cf: CFrame, o: any)
	local C = Palette.Color
	local f = Instance.new("Folder")
	f.Name = o.id
	f.Parent = parent
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		Kits.sandbags(
			f,
			cf * CFrame.new(math.cos(a) * 16, 0, math.sin(a) * 16) * CFrame.Angles(0, -a + math.pi / 2, 0),
			8
		)
	end
	Kits.tent(f, cf * CFrame.new(-5, 0, 4))
	Kits.militaryCrate(f, cf * CFrame.new(5, 0, -3))
	Kits.radioTower(f, cf * CFrame.new(7, 0, 7), 18)
	local pole = B.part(
		f,
		Vector3.new(0.4, 14, 0.4),
		cf * CFrame.new(0, 7, 0),
		{ name = "FlagPole", color = C.DarkSteel, mat = Palette.Mat.Metal }
	)
	local flag = B.part(
		f,
		Vector3.new(4, 2.4, 0.1),
		pole.CFrame * CFrame.new(2, 5.5, 0),
		{ name = "Flag", color = C.Red, mat = Palette.Mat.Fabric, canCollide = false }
	)
	flag:SetAttribute("OutpostId", o.id)
	game:GetService("CollectionService"):AddTag(flag, "OutpostFlag")
	interact(f, cf * CFrame.new(0, 2, -6), o.id, o.locKey, 1.5)
	interact(f, cf * CFrame.new(5, 2, -6), "OutpostSupply", "outpost.supply", 0.8):SetAttribute(
		"OutpostId",
		o.id
	)
	return f
end

function L.build(parent: Instance, origin: Vector3, zoneId: string): Folder
	local layout = Config.get("ZoneLayouts")[zoneId]
	local zcfg = Config.get("Zones")[zoneId]
	local C, M = Palette.Color, Palette.Mat
	local zone = Instance.new("Folder")
	zone.Name = "Zone" .. zoneId
	zone.Parent = parent
	local o = CFrame.new(origin)
	local sx, sz = zcfg.size[1], zcfg.size[2]
	B.part(
		zone,
		Vector3.new(sx, 1, sz),
		o * CFrame.new(0, -0.45, 0),
		{ name = "ZoneGround", color = C[layout.ground], mat = M[layout.ground] }
	)
	local footprints: { { x: number, z: number, r: number } } = L.shelterFootprints(zoneId)
	for _, b in layout.buildings do
		local cf = o * CFrame.new(b.pos[1], 0, b.pos[2])
		local door, interior = L.fittings(zoneId, b.name)
		local bld = Buildings.build(zone, cf, {
			name = b.name,
			w = b.w,
			d = b.d,
			floors = b.floors,
			color = C[b.color],
			loot = b.loot,
			zombies = b.zombies,
			zone = zoneId,
			locKey = b.locKey,
			door = door,
			interior = interior,
		})
		bld:SetAttribute("Poi", b.name)
		table.insert(footprints, { x = b.pos[1], z = b.pos[2], r = math.max(b.w, b.d) * 0.75 + 8 })
		if b.interact then
			interact(zone, cf * CFrame.new(0, 2.6, b.d / 2 + 5), b.interact, b.locKey, 1)
		end
	end
	local op = layout.outpost
	if op then
		outpost(zone, o * CFrame.new(op.pos[1], 0, op.pos[2]), op)
		table.insert(footprints, { x = op.pos[1], z = op.pos[2], r = 26 })
	end
	for _, c in layout.clear or {} do
		table.insert(footprints, { x = c[1], z = c[2], r = c[3] })
	end
	local function free(x: number, z: number): boolean
		for _, f in footprints do
			if (x - f.x) ^ 2 + (z - f.z) ^ 2 < f.r * f.r then
				return false
			end
		end
		return true
	end
	-- deterministic scatter
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = zone
	for _, s in layout.scatter do
		local rng = Random.new(s.seed)
		local placed, tries = 0, 0
		while placed < s.count and tries < s.count * 8 do
			tries += 1
			local x, z = rng:NextNumber(-sx / 2 + 12, sx / 2 - 12), rng:NextNumber(-sz / 2 + 12, sz / 2 - 12)
			if free(x, z) then
				placed += 1
				local cf = o * CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
				local kit = (Kits :: any)[s.kit]
				if s.kit == "tree" then
					kit(props, cf, rng:NextNumber(0.8, 1.6))
				elseif s.kit == "rock" then
					kit(props, cf, rng:NextNumber(0.6, 2))
				else
					kit(props, cf)
				end
			end
		end
	end
	local rng = Random.new(string.byte(zoneId) * 7)
	for kind, n in layout.markers do
		for _ = 1, n do
			local x, z = rng:NextNumber(-sx / 2 + 20, sx / 2 - 20), rng:NextNumber(-sz / 2 + 20, sz / 2 - 20)
			local tag = kind == "zombies" and "ZombieSpawn" or "LootSpawn"
			local m = B.part(
				zone,
				Vector3.new(1, 1, 1),
				o * CFrame.new(x, kind == "zombies" and 2 or 1, z),
				{ name = tag, canCollide = false, transparency = 1, tag = tag }
			)
			m:SetAttribute("Zone", zoneId)
		end
	end
	Kits.sign(zone, o * CFrame.new(0, 0, -sz / 2 + 10), zcfg.nameKey)
	return zone
end

L.interact = interact

return L
