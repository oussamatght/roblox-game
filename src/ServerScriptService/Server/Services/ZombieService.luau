--!strict
-- Owns zombie lifecycle: spawn (pooled models), damage/armor/plates, stun, death, cleanup. AI lives in ZombieAIService.
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local PartyLogic = require(Shared.Logic.Party)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local Factory = require(ServerStorage.ModelFactory.Zombies)
local Ecosystem = require(Shared.Logic.Ecosystem)
local ZoneLogic = require(Shared.Logic.Zones)
local Frontiers = require(Shared.Logic.Frontiers)
local Wounds = require(Shared.Logic.Wounds)
local Pose = require(Shared.Logic.CreaturePose)
local Net = require(Shared.Net.Server)

local log = Logger.new("Zombies")
local Zs = {}
Zs.Deps = { "CombatService", "WorldService" }
Zs.Spawned = Signal.new() -- (z)
Zs.Died = Signal.new() -- (z, info)
-- Phase E20: hits pass through the ecosystem rules first (weakness, shields, adaptation); set by ZombieAIService
Zs.DamageFilter = nil :: ((z: any, amount: number, info: any) -> number)?
Zs.WeakFilter = nil :: ((z: any, amount: number, info: any) -> number)? -- E25 boss weak points (BossService)

export type Zombie = {
	id: number,
	type: string,
	cfg: any,
	model: Model,
	hum: Humanoid,
	root: BasePart,
	hp: number,
	maxHp: number,
	state: string,
	stateT: number,
	stateT0: number, -- spawn time
	home: Vector3,
	target: Player?,
	targetPos: Vector3?,
	lastSeenT: number,
	noisePos: Vector3?,
	noiseT: number,
	stunnedUntil: number,
	attackReadyT: number,
	plates: number,
	plateHp: number,
	waypoints: { Vector3 }?,
	nextTick: number,
	lastTick: number,
	asleep: boolean,
	buffUntil: number,
	entity: any,
	fleeing: boolean,
	busyUntil: number,
	lastPos: Vector3,
	lastPosT: number,
	stuck: number,
	nextPath: number,
	idleSince: number,
	extra: { [string]: any },
	arrived: boolean,
}

local combat: any
local folder: Folder
local zombies: { [number]: Zombie } = {}
local pools: { [string]: { Model } } = {}
local nextId = 0
local rng = Random.new()

function Zs:Init(all)
	combat = all.CombatService
	pcall(function()
		PhysicsService:RegisterCollisionGroup("Zombie")
	end)
	PhysicsService:CollisionGroupSetCollidable("Zombie", "Zombie", false)
	folder = Instance.new("Folder")
	folder.Name = "Zombies"
	folder.Parent = Workspace
end

function Zs.all(): { [number]: Zombie }
	return zombies
end

function Zs.count(): number
	local n = 0
	for _ in zombies do
		n += 1
	end
	return n
end

function Zs.activeCount(): number
	local n = 0
	for _, z in zombies do
		if z.state ~= "Dead" and not z.asleep then
			n += 1
		end
	end
	return n
end

local function setCollision(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = "Zombie"
		end
	end
end

local function obtain(typeId: string, cfg: any): Model
	local pool = pools[typeId]
	-- E39 fix (found by the mission test bot): a pooled body can lose its root (it fell out of the world and the
	-- engine destroyed the part), which crashed Zs.spawn on "root.Anchored". Only reuse intact bodies.
	while pool and #pool > 0 do
		local m = table.remove(pool) :: Model
		if m.PrimaryPart and m.PrimaryPart.Parent == m and m:FindFirstChildOfClass("Humanoid") then
			return m
		end
		m:Destroy()
	end
	local m = Factory.build(typeId, cfg, nil, rng)
	setCollision(m)
	return m
end

function Zs.setState(z: Zombie, state: string)
	if z.state ~= state then
		z.state = state
		z.stateT = os.clock()
		z.model:SetAttribute("State", state)
	end
end

-- E59: hands the body of a dead infected back at once, so that the next spawn of its kind is this very body
function Zs.recycle(z: Zombie): boolean
	if z.state ~= "Dead" or z.extra.recycled or z.model:GetAttribute("NoPool") or not z.model.Parent then
		return false
	end
	z.extra.recycled = true
	z.model.Parent = nil
	pools[z.type] = pools[z.type] or {}
	table.insert(pools[z.type], z.model)
	return true
end

local function kill(z: Zombie, info: any)
	if z.state == "Dead" then
		return
	end
	z.model:SetAttribute("Playing", nil) -- E58: a pretender that was shot is a corpse like any other
	Zs.setState(z, "Dead")
	z.hum.WalkSpeed = 0
	z.root.Anchored = false
	z.root.CanCollide = false
	combat.unregister(z.entity)
	z.model:SetAttribute("Health", 0)
	Zs.Died:Fire(z, info)
	-- E16: bodies stay a little longer (Config.Mayhem.corpse)
	task.delay(Config.get("Mayhem").corpse.seconds, function()
		zombies[z.id] = nil
		if z.extra.recycled then
			return -- E59: this body is up again
		end
		z.model.Parent = nil
		z.model:SetAttribute("EntityId", nil)
		local pool = pools[z.type] or {}
		pools[z.type] = pool
		-- E16: golden / flung bodies (changed colours or physics) are never reused
		if
			#pool < (z.cfg.world and 4 or 12) -- E20: 160 creature types share the memory of the old 14
			and not z.cfg.plates
			and z.cfg.tier ~= "boss"
			and not z.model:GetAttribute("NoPool")
		then
			table.insert(pool, z.model)
		else
			z.model:Destroy()
		end
	end)
end

-- Phase E20: world whose infected belong at a position (nil = none: the Fort, trial arenas, beyond the wall).
-- Open country between the regions belongs to the nearest one.
function Zs.worldAt(pos: Vector3): number?
	local zones, eco = Config.get("Zones"), Config.get("Ecosystems")
	local id = ZoneLogic.zoneAt(zones, pos.X, pos.Z)
		or Frontiers.homeAt(Config.get("Frontiers"), pos.X, pos.Z) -- E67
	if id then
		return Ecosystem.worldOfZone(eco, id)
	end
	local b = Config.get("Outskirts").border
	if pos.X < b.minX or pos.X > b.maxX or pos.Z < b.minZ or pos.Z > b.maxZ then
		return nil
	end
	local best, bestD = nil, math.huge
	for key, zone in zones do
		local dx = math.max(math.abs(pos.X - zone.center[1]) - zone.size[1] / 2, 0)
		local dz = math.max(math.abs(pos.Z - zone.center[2]) - zone.size[2] / 2, 0)
		local d = dx * dx + dz * dz
		local w = Ecosystem.worldOfZone(eco, key)
		if w and d < bestD then
			best, bestD = w, d
		end
	end
	return best
end

-- E33: team size around a position: players within the boss range, or the biggest party among them
function Zs.teamNear(pos: Vector3): number
	local r = Config.get("Party").bossRange
	local near, biggest = 0, 1
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude <= r then
			near += 1
			biggest = math.max(biggest, (p:GetAttribute("PartySize") :: number?) or 1)
		end
	end
	return math.max(1, near, biggest)
end

-- E58: a shot in the leg makes it limp, more of them bring it down (it crawls on); a shot arm hangs
local tips: { [Player]: { n: number, at: number } } = {}
local function tip(p: Player?, key: string)
	if not p then
		return
	end
	local t = Config.get("Wounds").tip
	local seen = tips[p] or { n = 0, at = -math.huge }
	tips[p] = seen
	if seen.n < t.times and os.clock() - seen.at > t.gap then
		seen.n += 1
		seen.at = os.clock()
		Net.fire(p, "Notify", key)
	end
end

local function weaken(z: Zombie)
	z.extra.woundSpeed, z.extra.woundDamage, z.extra.woundCd =
		Wounds.effect(Config.get("Wounds"), z.extra.wounds)
end

function Zs.wound(z: Zombie, zone: string, share: number, player: Player?): string?
	local cfg = Config.get("Wounds")
	local gait = Pose.gait(z.cfg, z.type)
	if z.state == "Dead" or not Wounds.canFall(cfg, z.cfg.tier, z.cfg.kin or z.type, gait, z.plates) then
		return nil
	end
	if zone == "legs" and z.extra.braced then
		return nil -- E59
	end
	local w = z.extra.wounds or Wounds.new()
	z.extra.wounds = w
	local broke = Wounds.hurt(cfg, w, zone :: any, share)
	if not broke then
		return nil
	end
	weaken(z)
	if broke == "crawl" then
		z.model:SetAttribute("Wound", "crawl")
		z.entity.lying = true
		z.busyUntil = os.clock() + 0.6 -- it goes down first
		z.hum:MoveTo(z.root.Position)
		tip(player, "wound.crawl")
	elseif broke == "limp" then
		z.model:SetAttribute("Wound", "limp")
	else
		z.model:SetAttribute(if broke == "armR" then "ArmR" else "ArmL", true)
		tip(player, "wound.arm")
	end
	return broke
end

-- opts: exact = spawn this very type (otherwise a base archetype becomes the local creature of the same kind),
-- world = use this world's creatures, trial = owner of a trial spawn, speedMult, hpMult, sizeMult, rewardMult
function Zs.spawn(typeId: string, position: Vector3, opts: { [string]: any }?): Zombie?
	if not (opts and opts.exact) then
		local world = opts and opts.world or Zs.worldAt(position)
		if world then
			local eco, roll = Config.get("Ecosystems"), rng:NextNumber()
			typeId = Ecosystem.localType(eco, Config.get("Zombies"), typeId, world, roll) or typeId
		end
	end
	local cfg = Config.get("Zombies")[typeId]
	if not cfg then
		return nil
	end
	local balance = Config.get("Balance")
	if Zs.count() >= balance.maxActiveZombies * 2 + 10 then
		return nil
	end
	local model = obtain(typeId, cfg)
	nextId += 1
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model.PrimaryPart :: BasePart
	local size: number = opts and opts.sizeMult or 1
	local hpMult: number = opts and opts.hpMult or 1
	-- E33: tougher infected for a bigger team nearby (bosses scale in BossService instead)
	if cfg.tier ~= "boss" then
		hpMult *= PartyLogic.scale(Config.get("Party").scaling, Zs.teamNear(position)).zombieHp
	end
	hpMult *= balance.ease.health[cfg.tier] or 1 -- E66
	local pay: number = opts and opts.rewardMult or 1
	local red = Workspace:GetAttribute("BloodMoon") == true -- E59
	if red then
		pay *= Config.get("BloodMoon").pay
	end
	local s: number = cfg.scale * size
	if size ~= 1 then
		model:ScaleTo(size)
		model:SetAttribute("Scale", s)
		model:SetAttribute("NoPool", true)
	end
	local z: Zombie = {
		id = nextId,
		type = typeId,
		cfg = cfg,
		model = model,
		hum = hum,
		root = root,
		hp = cfg.hp * hpMult,
		maxHp = cfg.hp * hpMult,
		state = "Idle",
		stateT = os.clock(),
		stateT0 = os.clock(),
		home = position,
		target = nil,
		targetPos = nil,
		lastSeenT = 0,
		noisePos = nil,
		noiseT = 0,
		stunnedUntil = 0,
		attackReadyT = 0,
		plates = cfg.plates or 0,
		plateHp = cfg.plateHp or 0,
		waypoints = nil,
		nextTick = os.clock() + rng:NextNumber(0, 0.3),
		lastTick = os.clock(),
		asleep = false,
		buffUntil = 0,
		entity = nil,
		fleeing = false,
		busyUntil = 0,
		lastPos = position,
		lastPosT = os.clock(),
		stuck = 0,
		nextPath = 0,
		idleSince = os.clock(),
		extra = {
			trial = opts and opts.trial,
			speedMult = if red then Config.get("BloodMoon").speed else nil,
		},
		arrived = false,
	}
	model:SetAttribute("State", "Idle")
	model:SetAttribute("Health", 1)
	model:SetAttribute("Plates", z.plates)
	model:SetAttribute("Revealed", typeId ~= "Mimic")
	model:SetAttribute("ZombieType", typeId)
	model:SetAttribute("Kin", cfg.kin or typeId)
	for _, name in
		{
			"Telegraph",
			"Burrowed",
			"Enraged",
			"Morph",
			"Adapted",
			"Exposed",
			"Airborne",
			"Cocoon",
			"Asleep",
			"Wound",
			"ArmR",
			"ArmL",
			"Playing",
			"Nemesis",
			"NemesisRank",
			"NemesisTrait",
			"NemesisOwner",
		}
	do
		model:SetAttribute(name, nil) -- pooled bodies start clean
	end
	hum.WalkSpeed = cfg.speed * (opts and opts.speedMult or 1)
	hum.Health, hum.MaxHealth = 100, 100
	root.Anchored = false
	root.CanCollide = true
	local chest = model:FindFirstChild("Torso")
	if chest and chest:IsA("BasePart") then
		chest.CanCollide = true -- a pooled body may have been lying (E58)
	end
	model.Parent = folder
	model:PivotTo(CFrame.new(position + Vector3.new(0, 3 * s, 0)))
	root:SetNetworkOwner(nil)
	z.entity = combat.register({
		model = model,
		root = root,
		kind = "zombie",
		radius = 1.2 * s,
		height = 6 * s,
		headY = 2.3 * s,
		arms = Wounds.canFall(
			Config.get("Wounds"),
			cfg.tier,
			cfg.kin or typeId,
			Pose.gait(cfg, typeId),
			cfg.plates or 0
		),
		armor = cfg.armor,
		rewards = { xp = math.ceil(cfg.xp * pay), credits = math.ceil(cfg.credits * pay) },
		alive = function()
			return z.state ~= "Dead"
		end,
		takeDamage = function(amount: number, info: any)
			if Zs.DamageFilter then
				amount = Zs.DamageFilter(z, amount, info)
			end
			if Zs.WeakFilter then
				amount = Zs.WeakFilter(z, amount, info)
			end
			local zone: string? = nil
			if info and info.ray and not info.headshot then
				zone = Wounds.zone(
					Config.get("Wounds"),
					info.ray.origin,
					info.ray.dir,
					root.CFrame,
					z.entity.height / 6
				)
				info.zone = zone
			end
			if z.extra.resist then
				amount = z.extra.resist(amount, info) -- E59: an enemy that learned how you fight
			end
			-- E49: armoured giants (Config/Siege): only shells and rockets get through
			if Zs.ArmorFilter then
				amount = Zs.ArmorFilter(z, amount, info)
			end
			local dmg = amount * ((cfg.weakTo and info and info.weapon and cfg.weakTo[info.weapon]) or 1)
			if z.plates > 0 then
				-- plates soak damage in sequence; real HP only takes a trickle until the last plate breaks
				-- Heavy Impact shells / plate-breaker rounds strip plates faster
				z.plateHp -= amount * ((info and info.plateBreaker) and 2.5 or 1)
				dmg = amount * 0.1
				if z.plateHp <= 0 then
					local plate = model:FindFirstChild("Plate" .. z.plates)
					if plate then
						plate:Destroy()
					end
					z.plates -= 1
					z.plateHp = cfg.plateHp or 0
					model:SetAttribute("Plates", z.plates)
					z.entity.armor = z.plates > 0 and cfg.armor or 0.1
				end
			end
			z.hp -= dmg
			model:SetAttribute("Health", math.max(z.hp, 0) / z.maxHp)
			if info and info.player and not z.target then
				z.target = info.player
				z.lastSeenT = os.clock()
				z.noisePos = info.pos
			end
			if z.hp <= 0 then
				kill(z, info)
				return true
			end
			if zone then
				Zs.wound(z, zone, dmg / z.maxHp, info.player)
			elseif info and info.blast and dmg >= z.maxHp * Config.get("Wounds").blast then
				Zs.wound(z, "legs", 1, info.player)
			end
			return false
		end,
		stun = function(seconds: number)
			z.stunnedUntil = os.clock() + seconds
		end,
	})
	zombies[z.id] = z
	Zs.Spawned:Fire(z)
	return z
end

function Zs.despawn(z: Zombie)
	if z.state ~= "Dead" then
		combat.unregister(z.entity)
		z.state = "Dead"
		zombies[z.id] = nil
		z.model:Destroy()
	end
end

function Zs.stun(z: Zombie, seconds: number)
	z.stunnedUntil = os.clock() + seconds
end

function Zs:Start()
	Players.PlayerRemoving:Connect(function(p)
		tips[p] = nil
	end)
	log:info("zombie service ready")
end

return Zs
