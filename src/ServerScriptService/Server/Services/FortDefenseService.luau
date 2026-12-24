--!strict
-- Fort Sentinel defenses (Phase E4). The fort is shared, so it uses the BEST Defenses / Radio upgrade tier among the
-- players on the server (Logic.Fort.sharedTier).
--  * Gate turrets on Config.FortDefense slots (count/damage/range by tier), shooting infected with line of sight.
--  * Searchlights sweep the approach at night from Defenses tier 3.
--  * Gate Assault: at night (cooldown), waves of infected march on an emergency barricade at the gate. Warning time
--    grows with the Radio tier. Clear every wave -> credits + XP for everyone inside; barricade destroyed -> breached.
-- Clients read Workspace attributes: SiegeState ("" | warn | wave | breached), SiegeWave, SiegeWaves, SiegeNextAt
-- (server time), GateHealth (0-1).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local FortLogic = require(Shared.Logic.Fort)
local Logger = require(Shared.Util.Logger)
local Signal = require(Shared.Util.Signal)
local FortKit = require(ServerStorage.ModelFactory.Fort)

local log = Logger.new("FortDefense")
local Defense = {}
Defense.Deps = {
	"ZombieService",
	"CombatService",
	"ZoneService",
	"DayNightService",
	"EconomyService",
	"ProgressionService",
	"WorldService",
}

local zs, combat, zones, daynight, econ, prog: any
local folder: Folder
local origin = Vector3.zero
local half = 180
local defTier, radioTier = 0, 0
local turrets: { [string]: { model: Model, head: Model, flash: BasePart, nextShot: number, base: CFrame } } =
	{}
local siege: any = nil -- running assault state
local lastSiegeEnd = 0
Defense.Wave = Signal.new() -- E61 (zombies): a wave stands in the field; FortBuildService sends some at the structures
local bootT = os.clock()

function Defense:Init(all)
	zs, combat, zones, daynight = all.ZombieService, all.CombatService, all.ZoneService, all.DayNightService
	econ, prog = all.EconomyService, all.ProgressionService
end

local function cfg(): any
	return Config.get("FortDefense")
end

local function world(x: number, z: number, y: number?): Vector3
	return origin + Vector3.new(x, y or 0, z)
end

local function playersInFort(): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and zones.zoneAt(root.Position) == "A" then
			table.insert(out, p)
		end
	end
	return out
end

local function sharedTier(upgrade: string): number
	local list = {}
	for _, p in Players:GetPlayers() do
		table.insert(list, p:GetAttribute("Base_" .. upgrade) or 0)
	end
	return FortLogic.sharedTier(list)
end

------------------------------------------------------------------ turrets

local function rebuildTurrets()
	local tier = FortLogic.defenseTier(cfg(), defTier)
	local want = {}
	for _, id in tier.slots do
		want[id] = true
	end
	for id, t in turrets do
		if not want[id] then
			t.model:Destroy()
			turrets[id] = nil
		end
	end
	for id in want do
		if not turrets[id] then
			local s = cfg().slots[id]
			-- face outward (+Z, away from the fort): turret front is local -Z
			local cf = CFrame.new(world(s.x, s.z, s.y)) * CFrame.Angles(0, math.pi, 0)
			local m = FortKit.turret(folder, cf, "Turret_" .. id)
			local head = m:FindFirstChild("HeadRig") :: Model
			turrets[id] = {
				model = m,
				head = head,
				flash = head:FindFirstChild("Flash") :: BasePart,
				nextShot = 0,
				base = head:GetPivot(),
			}
		end
	end
end

local function fireTurret(t: any, tier: any, now: number, params: RaycastParams)
	local muzzle = t.base.Position
	local best, bd = nil, tier.range
	for _, e in combat.nearby(muzzle, tier.range) do
		if e.kind == "zombie" and e.alive() then
			local d = (e.root.Position - muzzle).Magnitude
			if d < bd then
				local hit = Workspace:Raycast(muzzle, e.root.Position - muzzle, params)
				if not hit or hit.Instance:IsDescendantOf(e.model) then
					best, bd = e, d
				end
			end
		end
	end
	if not best then
		return
	end
	t.nextShot = now + 60 / tier.rpm
	local flat = Vector3.new(best.root.Position.X, muzzle.Y, best.root.Position.Z)
	t.head:PivotTo(CFrame.lookAt(muzzle, flat))
	combat.damage(best, tier.damage, { weapon = "FORT_TURRET", pos = muzzle })
	t.flash.Transparency = 0.1
	local light = t.flash:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = true
	end
	task.delay(0.06, function()
		t.flash.Transparency = 1
		if light then
			light.Enabled = false
		end
	end)
end

------------------------------------------------------------------ Gate Assault

local function setState(state: string)
	Workspace:SetAttribute("SiegeState", state)
end

local function announce(key: string, args: any?)
	for _, p in Players:GetPlayers() do
		Net.fire(p, "Notify", key, args)
	end
end

local function endSiege(won: boolean)
	if not siege then
		return
	end
	local s = siege
	siege = nil
	lastSiegeEnd = os.clock()
	for _, z in s.zombies do
		if z.state ~= "Dead" then
			z.extra.siegeGoal = nil -- survivors go back to normal behaviour
		end
	end
	task.delay(won and 2 or 8, function()
		if s.barricade.Parent then
			s.barricade:Destroy()
		end
		if not siege then
			setState("")
			Workspace:SetAttribute("GateHealth", nil)
		end
	end)
	setState(won and "" or "breached")
	announce(won and "siege.cleared" or "siege.breached")
	log:info("gate assault %s after wave %d", won and "held" or "breached", s.wave)
end

local function spawnWave(s: any)
	local sc = cfg().siege
	local wave = sc.waves[s.wave]
	local rng = Random.new()
	-- E61: a strong base in front of the gate draws more of them
	local more = 1 + (Workspace:GetAttribute("FortStrength") or 0)
	s.more = more
	for id, count in wave do
		local n = math.min(math.floor(count * more + 0.5), sc.maxPerType)
		for _ = 1, n do
			local pos = world(
				rng:NextNumber(-sc.spawnSpread, sc.spawnSpread),
				half + rng:NextNumber(sc.spawnMin, sc.spawnMax),
				2
			)
			local z = zs.spawn(id, pos)
			if z then
				z.extra.siegeGoal = s.goal
				z.extra.siegeRadius = sc.attackRadius
				z.extra.siegeHit = function(dmg: number)
					s.hp -= dmg
					Workspace:SetAttribute("GateHealth", math.max(0, s.hp) / s.maxHp)
					if s.hp <= 0 and siege == s then
						endSiege(false)
					end
				end
				table.insert(s.zombies, z)
			end
		end
	end
	s.spawned = #s.zombies
	Workspace:SetAttribute("SiegeWave", s.wave)
	setState("wave")
	Defense.Wave:Fire(s.zombies)
	announce("siege.wave", { n = s.wave, total = #sc.waves })
end

function Defense.startSiege(force: boolean?): boolean
	if siege then
		return false
	end
	local inside = playersInFort()
	if
		not force
		and not FortLogic.canSiege(cfg(), os.clock(), lastSiegeEnd, bootT, daynight.isNight(), #inside)
	then
		return false
	end
	local sc = cfg().siege
	local hp = FortLogic.gateHp(cfg(), defTier)
	local gateCf = CFrame.new(world(0, half + 2.5)) * CFrame.Angles(0, math.pi, 0)
	local barricade = FortKit.gateBarricade(folder, gateCf, Config.get("Fort").gateWidth)
	-- E61: guard dogs smell them earlier
	local warn = FortLogic.warnSeconds(cfg(), radioTier) + (Workspace:GetAttribute("FortWarnBonus") or 0)
	siege = {
		wave = 0,
		hp = hp,
		maxHp = hp,
		barricade = barricade,
		goal = world(0, half + 6, 2), -- just outside the barricade
		zombies = {},
		nextAt = os.clock() + warn,
	}
	Workspace:SetAttribute("GateHealth", 1)
	Workspace:SetAttribute("SiegeWaves", #sc.waves)
	Workspace:SetAttribute("SiegeWave", 0)
	Workspace:SetAttribute("SiegeNextAt", Workspace:GetServerTimeNow() + warn)
	setState("warn")
	announce("siege.warn", { s = math.floor(warn) })
	log:info("gate assault incoming in %ds (defenses %d, radio %d)", warn, defTier, radioTier)
	return true
end

-- warn -> wave 1 -> (all dead) pay + short break -> wave 2 ... -> held. The barricade can fall at any time.
local function stepSiege(now: number)
	local s = siege
	if not s then
		return
	end
	local sc = cfg().siege
	if s.wave == 0 then
		if now >= s.nextAt then
			s.wave = 1
			spawnWave(s)
		end
		return
	end
	for _, z in s.zombies do
		if z.state ~= "Dead" then
			return -- wave still fighting
		end
	end
	if not s.paid then
		s.paid = true
		-- a wave that could not spawn (zombie cap reached) pays nothing
		-- E61: a hall of trophies raises morale (and the pay); bigger waves pay more
		local pay = math.floor(
			sc.rewardCredits
				* (1 + (Workspace:GetAttribute("FortMorale") or 0))
				* (1 + ((s.more or 1) - 1) * Config.get("FortBuild").siege.payShare)
		)
		for _, p in (s.spawned or 0) > 0 and playersInFort() or {} do
			econ.add(p, "credits", pay, "siege:wave" .. s.wave)
			prog.addXp(p, sc.rewardXp, "siege")
		end
		if s.wave >= #sc.waves then
			endSiege(true)
			return
		end
		s.nextAt = now + sc.waveGap
		Workspace:SetAttribute("SiegeNextAt", Workspace:GetServerTimeNow() + sc.waveGap)
		setState("warn")
		announce("siege.waveCleared", { n = s.wave, credits = pay })
	elseif now >= s.nextAt then
		s.wave += 1
		s.paid = false
		table.clear(s.zombies)
		spawnWave(s)
	end
end

------------------------------------------------------------------ searchlights

local function stepSearchlights(on: boolean, now: number)
	for _, lamp in game:GetService("CollectionService"):GetTagged("Searchlight") do
		if lamp:IsA("BasePart") and lamp:IsDescendantOf(Workspace) then
			local light = lamp:FindFirstChildOfClass("SpotLight")
			if light then
				light.Enabled = on
			end
			local lens = lamp.Parent and lamp.Parent:FindFirstChild("Lens") :: BasePart?
			if on then
				local base = lamp:GetAttribute("BasePos") or lamp.Position
				lamp:SetAttribute("BasePos", base)
				local yaw = math.pi + math.sin(now * 0.35 + base.X) * 0.9
				lamp.CFrame = CFrame.new(base) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-12), 0, 0)
				if lens then
					lens.CFrame = lamp.CFrame * CFrame.new(0, 0, -0.75)
				end
			end
		end
	end
end

function Defense:Start()
	folder = Instance.new("Folder")
	folder.Name = "FortDefenses"
	folder.Parent = Workspace
	local center = Config.get("Zones").A.center
	origin = Vector3.new(center[1], 0, center[2])
	half = Config.get("Fort").size / 2
	setState("")

	local acc, slow = 0, 0
	RunService.Heartbeat:Connect(Profile.wrap("S/FortDefense", function(dt)
		acc += dt
		slow += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local now = os.clock()
		if slow >= 2 then
			slow = 0
			local d, r = sharedTier("defenses"), sharedTier("radio")
			if d ~= defTier then
				defTier = d
				rebuildTurrets()
			end
			radioTier = r
			Workspace:SetAttribute("FortDefenseTier", defTier)
			if not siege then
				Defense.startSiege(false)
			end
		end
		local tier = FortLogic.defenseTier(cfg(), defTier)
		if next(turrets) then
			local params = combat.rayParams({ folder })
			for _, t in turrets do
				if now >= t.nextShot then
					t.nextShot = now + 0.25 -- re-scan cadence when idle
					fireTurret(t, tier, now, params)
				end
			end
		end
		stepSearchlights(tier.searchlights and daynight.isNight(), now)
		stepSiege(now)
	end))
	Players.PlayerRemoving:Connect(function()
		if siege and #Players:GetPlayers() <= 1 then
			endSiege(false)
		end
	end)
end

return Defense
