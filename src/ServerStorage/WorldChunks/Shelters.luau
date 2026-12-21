--!strict
-- Phase E6a: safe houses and supply-cache markers in Greywood / Ironworks / Blackpine (Config.Shelter). Built by
-- WorldService after the zones. Gameplay lives in ShelterService (securing, rest, stash) and LootService (caches).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Buildings = require(MF.Buildings)
local Interiors = require(MF.Interiors)
local Config = require(ReplicatedStorage.Shared.Config)
local ShelterLogic = require(ReplicatedStorage.Shared.Logic.Shelter)
local LayoutBuilder = require(script.Parent.LayoutBuilder)

local S = {}
local C, M = Palette.Color, Palette.Mat

local function cacheMarker(parent: Instance, cf: CFrame, tier: string, zone: string, safehouse: string?)
	local p = B.part(
		parent,
		Vector3.new(1, 1, 1),
		cf * CFrame.new(0, 0.5, 0),
		{ name = "SupplyCache", canCollide = false, canQuery = false, transparency = 1, tag = "SupplyCache" }
	)
	p:SetAttribute("CacheTier", tier)
	p:SetAttribute("Zone", zone)
	if safehouse then
		p:SetAttribute("Safehouse", safehouse)
	end
	return p
end

local function safehouse(parent: Instance, sh: any, cfg: any)
	local zones = Config.get("Zones")
	local x, z = ShelterLogic.world(zones, sh.zone, sh.pos)
	local y = cfg.groundY[sh.zone] or 0
	local cf = CFrame.new(x, y, z)
	local w, d = sh.w, sh.d
	local m = Buildings.build(parent, cf, {
		name = sh.id,
		w = w,
		d = d,
		floors = 1,
		color = C[sh.color],
		loot = 0,
		zombies = 0,
		zone = sh.zone,
		locKey = sh.locKey,
		safe = true,
		door = cfg.door,
	})
	m:SetAttribute("Safehouse", sh.id)
	m:SetAttribute("Secured", false)
	CollectionService:AddTag(m, "Safehouse")
	-- outside: sandbags either side of the door, status lamp, painted name board, secure prompt
	for _, sx in { -1, 1 } do
		Kits.sandbags(m, cf * CFrame.new(sx * (w / 4 + 2), 0, d / 2 + 3), 6)
	end
	local lamp = B.part(
		m,
		Vector3.new(2, 0.6, 0.4),
		cf * CFrame.new(0, 9.6, d / 2 + 0.7),
		{ name = "StatusLamp", color = C.Red, mat = M.Neon, canCollide = false }
	)
	local glow = Instance.new("PointLight")
	glow.Name, glow.Range, glow.Brightness, glow.Color = "Glow", 10, 1.2, C.Red
	glow.Parent = lamp
	local board = B.part(
		m,
		Vector3.new(10, 1.6, 0.2),
		cf * CFrame.new(0, 11.2, d / 2 + 0.65) * CFrame.Angles(0, math.pi, 0),
		{ name = "NameBoard", color = C.DarkOlive, mat = M.Metal, canCollide = false }
	)
	board:SetAttribute("LocKey", sh.locKey)
	board:SetAttribute("Surface", true)
	CollectionService:AddTag(board, "ZoneLabel")
	local secure = LayoutBuilder.interact(
		m,
		cf * CFrame.new(w / 4 + 1, 2.6, d / 2 + 4),
		"SafehouseSecure",
		"shelter.secure",
		cfg.secure.hold
	)
	secure:SetAttribute("Safehouse", sh.id)
	-- inside: bed (rest), stash crate, stove, table, the house's own supply cache
	local bed =
		Interiors.build(m, "bed", cf * CFrame.new(-w / 2 + 3.5, 0.8, -d / 2 + 5) * CFrame.Angles(0, 0, 0))
	local rest = LayoutBuilder.interact(
		m,
		cf * CFrame.new(-w / 2 + 3.5, 3, -d / 2 + 9),
		"SafehouseRest",
		"shelter.rest",
		1
	)
	rest:SetAttribute("Safehouse", sh.id)
	local stash = Kits.militaryCrate(m, cf * CFrame.new(0, 0.8, -d / 2 + 2.5))
	stash.Name = "Stash"
	local stashI =
		LayoutBuilder.interact(m, cf * CFrame.new(0, 2.6, -d / 2 + 5), "SafehouseStash", "shelter.stash", 0.4)
	stashI:SetAttribute("Safehouse", sh.id)
	Interiors.build(
		m,
		"stove",
		cf * CFrame.new(-w / 2 + 4, 0.8, d / 2 - 4) * CFrame.Angles(0, math.pi / 2, 0)
	)
	Interiors.build(m, "table", cf * CFrame.new(w / 2 - 6, 0.8, 2))
	cacheMarker(m, cf * CFrame.new(w / 2 - 4, 0.8, -d / 2 + 3), "civil", sh.zone, sh.id)
	return m, bed
end

function S.build(root: Instance)
	local cfg = Config.get("Shelter")
	local zones = Config.get("Zones")
	local folder = Instance.new("Folder")
	folder.Name = "Shelters"
	folder.Parent = root
	for _, sh in cfg.safehouses do
		safehouse(folder, sh, cfg)
	end
	for i, c in cfg.caches do
		local x, z = ShelterLogic.world(zones, c.zone, c.pos)
		local tier = cfg.cacheTiers[c.tier]
		local cf = CFrame.new(x, cfg.groundY[c.zone] or 0, z) * CFrame.Angles(0, (i * 1.3) % (math.pi * 2), 0)
		local mk = cacheMarker(folder, cf, c.tier, c.zone, nil)
		mk:SetAttribute("Rich", tier.rich)
	end
	return folder
end

return S
