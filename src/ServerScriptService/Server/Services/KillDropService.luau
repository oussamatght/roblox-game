--!strict
-- Phase E27: kill drops (Config/KillDrops, rules in Logic/KillDrops). When a player kills an infected it may leave a
-- small pickup on the ground: an ammo box, cash, scrap or a supply. Any player who walks over it takes it (checked
-- on the server). Ammo is given for the gun the picker holds (else another carried gun); a pickup that would be
-- wasted (ammo full, item stack full) stays on the ground for someone else. Clients only spin the pickups and show
-- the "Pickup" feed (PickupController).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Perks = require(Shared.Logic.Perks)
local Drops = require(Shared.Logic.KillDrops)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("KillDrop")
local KD = {}
KD.Deps = { "ZombieService", "AmmoService", "InventoryService", "EconomyService" }

local zs, ammo, inv, econ: any
local rng = Random.new()
local folder: Folder
type Drop = { model: Model, kind: string, pos: Vector3, expires: number, world: number }
local active: { Drop } = {}
local lastFull: { [Player]: number } = {}

function KD:Init(all)
	zs, ammo, inv, econ = all.ZombieService, all.AmmoService, all.InventoryService, all.EconomyService
end

local function cfg(): any
	return Config.get("KillDrops")
end

local function groundAt(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { folder }
	local zf = Workspace:FindFirstChild("Zombies")
	if zf then
		table.insert(ignore, zf)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), params)
	return hit and hit.Position or (pos - Vector3.new(0, 2.5, 0))
end

---------------------------------------------------------------------------------------------------- looks
local function part(
	m: Model,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.CastShadow = false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = m
	return p
end

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- Each pickup: a glowing ring on the ground + 2-3 small parts (perf: <= 4 parts each, maxActive in config).
local function build(kind: string, at: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "Drop_" .. kind
	local glow = rgb(cfg().look[kind] or { 255, 255, 255 })
	local ring = part(
		m,
		"Ring",
		Vector3.new(0.1, 2.4, 2.4),
		at * CFrame.new(0, -0.85, 0) * CFrame.Angles(0, 0, math.rad(90)),
		glow,
		Enum.Material.Neon
	)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.45
	local body: BasePart
	if kind == "ammo" then
		-- olive metal ammo can with a lid and a yellow stencil band
		body =
			part(m, "Body", Vector3.new(1.3, 0.8, 0.65), at, Color3.fromRGB(78, 86, 58), Enum.Material.Metal)
		part(
			m,
			"Lid",
			Vector3.new(1.34, 0.12, 0.69),
			at * CFrame.new(0, 0.42, 0),
			Color3.fromRGB(62, 68, 46),
			Enum.Material.Metal
		)
		part(
			m,
			"Band",
			Vector3.new(0.5, 0.18, 0.7),
			at * CFrame.new(0.25, 0.05, 0),
			Color3.fromRGB(210, 170, 50),
			Enum.Material.SmoothPlastic
		)
	elseif kind == "cash" then
		-- two bundles of notes with paper bands
		body = part(
			m,
			"Body",
			Vector3.new(1.1, 0.3, 0.55),
			at,
			Color3.fromRGB(96, 140, 86),
			Enum.Material.Fabric
		)
		part(
			m,
			"Top",
			Vector3.new(1.1, 0.3, 0.55),
			at * CFrame.new(0.1, 0.3, 0.05) * CFrame.Angles(0, math.rad(25), 0),
			Color3.fromRGB(108, 152, 96),
			Enum.Material.Fabric
		)
		part(
			m,
			"Band",
			Vector3.new(0.22, 0.62, 0.58),
			at * CFrame.new(0, 0.15, 0),
			Color3.fromRGB(225, 214, 180),
			Enum.Material.SmoothPlastic
		)
	elseif kind == "scrap" then
		-- a gear and two bent plates
		body = part(
			m,
			"Body",
			Vector3.new(0.3, 1, 1),
			at * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(120, 116, 110),
			Enum.Material.DiamondPlate
		)
		body.Shape = Enum.PartType.Cylinder
		part(
			m,
			"Plate",
			Vector3.new(0.9, 0.12, 0.5),
			at * CFrame.new(0.2, 0.25, 0.2) * CFrame.Angles(0.3, 0.6, 0.2),
			Color3.fromRGB(140, 90, 60),
			Enum.Material.CorrodedMetal
		)
		part(
			m,
			"Bolt",
			Vector3.new(0.25, 0.6, 0.25),
			at * CFrame.new(-0.3, 0.2, -0.2) * CFrame.Angles(0, 0, 0.5),
			Color3.fromRGB(90, 92, 96),
			Enum.Material.Metal
		)
	else
		-- white supply box with a red cross
		body = part(
			m,
			"Body",
			Vector3.new(0.9, 0.7, 0.7),
			at,
			Color3.fromRGB(232, 232, 226),
			Enum.Material.SmoothPlastic
		)
		part(
			m,
			"CrossA",
			Vector3.new(0.5, 0.14, 0.72),
			at * CFrame.new(0, 0.05, 0),
			Color3.fromRGB(200, 40, 40),
			Enum.Material.SmoothPlastic
		)
		part(
			m,
			"CrossB",
			Vector3.new(0.16, 0.48, 0.72),
			at * CFrame.new(0, 0.05, 0),
			Color3.fromRGB(200, 40, 40),
			Enum.Material.SmoothPlastic
		)
	end
	m.PrimaryPart = body
	return m
end

---------------------------------------------------------------------------------------------------- spawning
function KD.drop(kind: string?, at: Vector3, world: number?): Model?
	local c = cfg()
	if #active >= c.maxActive then
		-- the oldest pickup makes room
		local old = table.remove(active, 1)
		if old then
			old.model:Destroy()
		end
	end
	local k = kind or Drops.pickKind(c.kinds, rng:NextNumber())
	local a = rng:NextNumber(0, math.pi * 2)
	local d = rng:NextNumber(0, c.scatter)
	local g = groundAt(at + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d))
	local base = CFrame.new(g + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local m = build(k, base)
	local expires = Workspace:GetServerTimeNow() + c.lifetime
	m:SetAttribute("Drop", k)
	m:SetAttribute("Base", base)
	m:SetAttribute("Expires", expires)
	m.Parent = folder
	CollectionService:AddTag(m, "KillDrop")
	table.insert(active, { model = m, kind = k, pos = base.Position, expires = expires, world = world or 1 })
	return m
end

---------------------------------------------------------------------------------------------------- taking
local function tellFull(p: Player)
	local now = os.clock()
	if (lastFull[p] or 0) + cfg().fullNotice <= now then
		lastFull[p] = now
		Net.fire(p, "Notify", "drop.full")
	end
end

-- true = taken (the pickup goes away)
local function take(p: Player, d: Drop): boolean
	local c = cfg()
	if d.kind == "ammo" then
		local s = inv.get(p)
		if not s then
			return false
		end
		local weapons = Config.get("Weapons")
		local held = inv.equippedId(p)
		for _, pair in Drops.ammoTypes(held, s.slots, weapons) do
			local n = Drops.ammoAmount(c, weapons[pair[2]], rng:NextNumber())
			local added = ammo.add(p, pair[1], n)
			if added > 0 then
				if held and weapons[held] and weapons[held].kind ~= "melee" then
					ammo.push(p, held)
				end
				Net.fire(p, "Pickup", "ammo", pair[1], added)
				return true
			end
		end
		tellFull(p)
		return false
	elseif d.kind == "cash" then
		econ.add(p, "credits", Drops.cash(c, d.world, rng:NextNumber()), "pickup")
		return true
	elseif d.kind == "scrap" then
		local n = math.floor(Drops.scrap(c, rng:NextNumber()) * Perks.mult(p, "ScrapMult") + 0.5)
		econ.add(p, "scrap", math.max(1, n), "pickup")
		return true
	else
		local id = Drops.pickItem(c.items, rng:NextNumber())
		if inv.addItem(p, id, 1) then
			Net.fire(p, "Pickup", "item", id, 1)
			return true
		end
		tellFull(p)
		return false
	end
end

local function tick()
	local c = cfg()
	local now = Workspace:GetServerTimeNow()
	local r2 = c.pickupRadius * c.pickupRadius
	for i = #active, 1, -1 do
		local d = active[i]
		local gone = not d.model.Parent or now >= d.expires
		if not gone then
			for _, p in Players:GetPlayers() do
				local ch = p.Character
				local root = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = ch and ch:FindFirstChildOfClass("Humanoid")
				if root and hum and hum.Health > 0 and not p:GetAttribute("Downed") then
					local off = root.Position - d.pos
					-- flat distance, and roughly the same height (not from a roof above)
					if off.X * off.X + off.Z * off.Z <= r2 and math.abs(off.Y) < 6 and take(p, d) then
						gone = true
						break
					end
				end
			end
		end
		if gone then
			d.model:Destroy()
			table.remove(active, i)
		end
	end
end

function KD.count(): number
	return #active
end

function KD:Start()
	folder = Instance.new("Folder")
	folder.Name = "KillDrops"
	folder.Parent = Workspace
	zs.Died:Connect(function(z: any, info: any)
		if not (info and info.player) or not z.root then
			return -- only kills by a player leave pickups
		end
		local n = Drops.count(cfg(), z.cfg.tier or "normal", rng:NextNumber())
		if n <= 0 then
			return
		end
		local at = z.root.Position
		local world = zs.worldAt and zs.worldAt(at) or 1
		for _ = 1, n do
			KD.drop(nil, at, world)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastFull[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			tick()
		end
	end)
	log:info("kill drops ready")
end

return KD
