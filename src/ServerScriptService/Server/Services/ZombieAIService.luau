--!strict
-- Staggered, LOD'd AI: perception (sight cone + LOS, hearing via NoiseService, light at night), state machine,
-- pathfinding with a global budget + blocked-path recovery, horde alerting, sleeping far zombies.
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local AI = require(Shared.Logic.ZombieAI)
local Logger = require(Shared.Util.Logger)
local Threat = require(Shared.Logic.VehicleThreat)
local Specials = require(script.Parent.Parent.Lib.ZombieSpecials)
local Eco = require(script.Parent.Parent.Lib.EcoAbilities)

local log = Logger.new("ZombieAI")
local Service = {}
Service.Deps = {
	"ZombieService",
	"CombatService",
	"NoiseService",
	"VitalsService",
	"ZoneService",
	"DayNightService",
	"VehicleService",
	"AntiExploitService",
}

-- Phase E51 (HumanService): Extras adds armed people to the list of prey (entries with `npc` instead of `player`);
-- StrikeExtra takes the damage of a claw that hit one of them
Service.Extras = nil :: (({ any }) -> ())?
Service.StrikeExtra = nil :: ((entry: any, damage: number, at: Vector3) -> ())?

local zs, combat, noise, vitals, zones, daynight, vehicles, anti: any
local players: { any } = {}
local playersT = 0
local pathQueue: { { any } } = {}
local cursor = 0
local rayT = 0
local rayParams: RaycastParams
-- what they see and strike through: a wire fence stops them (it only lets bullets pass, E58)
local function sightParams(): RaycastParams
	local p = combat.rayParams()
	p.CollisionGroup = "Default"
	return p
end
local MAX_TICKS_PER_FRAME = 14
local MAX_PATHS_PER_FRAME = 3

function Service:Init(all)
	vehicles, anti = all.VehicleService, all.AntiExploitService
	zs, combat, noise, vitals, zones, daynight =
		all.ZombieService,
		all.CombatService,
		all.NoiseService,
		all.VitalsService,
		all.ZoneService,
		all.DayNightService
	Specials.init({ vitals = vitals, noise = noise, combat = combat, zombies = zs })
end

local MOTION = Config.get("Balance").zombieMotion -- E47

local function refreshPlayers(now: number)
	if now - playersT < 0.2 then
		return
	end
	playersT = now
	table.clear(players)
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			-- Phase E20: crew of an enclosed vehicle are hunted through the hull around them
			local v = vehicles.of(p)
			if v and (v.dead or v.cfg.class == "bike") then
				v = nil
			end
			local airborne = false
			if v and v.cfg.air then
				local down = -Config.get("VehicleThreat").airborne - v.cfg.size[2] / 2
				local params = combat.rayParams({ v.model })
				airborne = Workspace:Raycast(v.chassis.Position, Vector3.new(0, down, 0), params) == nil
			end
			table.insert(players, {
				vehicle = v,
				airborne = airborne,
				player = p,
				root = root,
				safe = p:GetAttribute("InSafeZone") == true or p:GetAttribute("InShelter") == true,
				downed = p:GetAttribute("Downed") == true,
				lit = p:GetAttribute("FlashlightOn") == true,
				look = root.CFrame.LookVector,
				crouched = p:GetAttribute("Crouched") == true,
			})
		end
	end
	if Service.Extras then
		Service.Extras(players)
	end
end

-- `vehicle`: the hull around the target does not count as cover
local function losClear(from: Vector3, to: Vector3, vehicle: any?): boolean
	rayParams = rayParams or sightParams()
	local hit = Workspace:Raycast(from, to - from, rayParams)
	return hit == nil or (vehicle ~= nil and hit.Instance:IsDescendantOf(vehicle.model))
end

-- Fliers, throwers, screamers and bosses are the only infected that can do anything about a helicopter in the air
local REACHES_AIR = { fly = true, jam = true, shard = true, acid = true, kite = true, emp = true }
local function reachesAir(cfg: any): boolean
	if cfg.tier == "boss" then
		return true
	end
	for _, id in cfg.abilities or {} do
		if REACHES_AIR[id] then
			return true
		end
	end
	return false
end

local function distanceTo(p: any, pos: Vector3): number
	if p.vehicle and not p.vehicle.dead and p.vehicle.chassis.Parent then
		return Threat.hullDistance(p.vehicle.chassis.CFrame, p.vehicle.cfg.size, pos)
	end
	return (p.root.Position - pos).Magnitude
end

local function nearestPlayer(pos: Vector3, air: boolean): (any?, number)
	local best, bd = nil, math.huge
	for _, p in players do
		if not p.safe and (air or not p.airborne) then
			local d = distanceTo(p, pos)
			if d < bd then
				best, bd = p, d
			end
		end
	end
	return best, bd
end

local function requestPath(z: any, goal: Vector3)
	if os.clock() < z.nextPath then
		return
	end
	z.nextPath = os.clock() + 0.7
	table.insert(pathQueue, { z, goal })
end

local function processPaths()
	for _ = 1, math.min(MAX_PATHS_PER_FRAME, #pathQueue) do
		local req = table.remove(pathQueue, 1) :: any
		local z, goal = req[1], req[2]
		if z.state ~= "Dead" and z.model.Parent then
			task.spawn(function()
				local path = PathfindingService:CreatePath({
					AgentRadius = 1.8 * z.cfg.scale,
					AgentHeight = 5.5 * z.cfg.scale,
					AgentCanJump = true,
					WaypointSpacing = 6,
				})
				local ok = pcall(function()
					path:ComputeAsync(z.root.Position, goal)
				end)
				if ok and path.Status == Enum.PathStatus.Success then
					local pts = {}
					for i, wp in path:GetWaypoints() do
						if i > 1 then
							table.insert(pts, wp.Position)
						end
					end
					z.waypoints = pts
					z.stuck = 0
				else
					z.waypoints = nil
					z.extra.pathFailed = (z.extra.pathFailed or 0) + 1
				end
			end)
		end
	end
end

-- Moves toward `goal`: direct if clear line, else by path waypoints. Handles stuck zombies by jumping then giving up.
local function moveTo(z: any, goal: Vector3, now: number)
	local pos = z.root.Position
	-- E60: the way stays free (or blocked) for a moment; asking again at every thought was half the cost of a crowd
	local way = z.extra.way
	if not way or now >= way.till or (way.goal - goal).Magnitude > MOTION.wayGoal then
		way = {
			till = now + MOTION.wayHold,
			goal = goal,
			direct = losClear(pos + Vector3.new(0, 2, 0), goal + Vector3.new(0, 2, 0)),
		}
		z.extra.way = way
	end
	local direct = way.direct
	if direct or (z.extra.pathFailed or 0) >= 3 then
		z.waypoints = nil
		z.hum:MoveTo(goal)
	else
		if not z.waypoints or #z.waypoints == 0 then
			requestPath(z, goal)
			z.hum:MoveTo(goal) -- keep moving while the path computes
		else
			local wp = z.waypoints[1]
			if (Vector3.new(wp.X, pos.Y, wp.Z) - pos).Magnitude < 3.5 then
				table.remove(z.waypoints, 1)
				wp = z.waypoints[1]
			end
			if wp then
				z.hum:MoveTo(wp)
				if wp.Y - pos.Y > 2.5 and not z.entity.lying then
					z.hum.Jump = true
				end
			end
		end
	end
	-- stuck detection every 1.5s
	if now - z.lastPosT > 1.5 then
		if (z.root.Position - z.lastPos).Magnitude < 1 and z.hum.WalkSpeed > 0 then
			z.stuck += 1
			z.hum.Jump = not z.entity.lying
			if z.stuck >= 3 then
				z.waypoints = nil
				z.extra.pathFailed = 3
				if z.stuck >= 6 then
					z.state, z.target = "Idle", nil -- give up; will wander
					z.stuck = 0
					z.extra.pathFailed = 0
				end
			end
		else
			z.stuck = 0
			z.extra.pathFailed = 0
		end
		z.lastPos, z.lastPosT = z.root.Position, now
	end
end

local function attack(z: any, p: any, now: number)
	local mult = (now < z.buffUntil) and 1.2 or 1
	z.attackReadyT = now + z.cfg.attackCd * (z.extra.cdMult or 1) * (z.extra.woundCd or 1) / mult
	mult *= (z.extra.woundDamage or 1) * (z.extra.damageMult or 1) -- E58 wounds, E59 a returning enemy
	z.model:SetAttribute("Attacking", now)
	local toT = (p.root.Position - z.root.Position)
	-- E26: face the target only when it is not right on top of us: lookAt toward a zero direction gives a NaN
	-- rotation, and the engine then throws the whole body out of the world (a boss landing a dive on its prey
	-- was left alive with no body, unkillable)
	local flat = Vector3.new(toT.X, 0, toT.Z)
	if flat.Magnitude > 0.05 then
		z.root.CFrame = CFrame.lookAt(z.root.Position, z.root.Position + flat)
	end
	task.delay(0.35, function()
		if z.state == "Dead" or z.state == "Stunned" or not p.root.Parent then
			return
		end
		if distanceTo(p, z.root.Position) > z.cfg.attackRange * 1.35 then
			return
		end
		if p.npc then
			if Service.StrikeExtra then
				Service.StrikeExtra(p, z.cfg.damage * mult, z.root.Position)
			end
		elseif p.vehicle and not p.vehicle.dead then
			vehicles.strike(p.vehicle, z, mult) -- VehicleThreat: {tank, heli} damage of this creature
		else
			local dealt = vitals.damage(p.player, z.cfg.damage * mult, z.root.Position, "zombie")
			if dealt > 0 then
				Specials.onHit(z, p.player, p.root)
				Eco.onHit(z, p.player)
			end
		end
	end)
end

local function alertHorde(z: any, pos: Vector3, now: number)
	for _, o in zs.all() do
		if
			o ~= z
			and (o.state == "Idle" or o.state == "Wander")
			and (o.root.Position - z.root.Position).Magnitude < 35
		then
			o.noisePos, o.noiseT = pos, now
		end
	end
end

local function tick(z: any, now: number)
	z.lastTick = now
	local cfg = z.cfg
	local nearest, dist = nearestPlayer(z.root.Position, reachesAir(cfg))
	local interval = AI.tickInterval(dist, Config.get("Balance").sleepDistance)
	if not interval and AI.staysAwake(z.extra.siegeGoal ~= nil, cfg.tier, z.noisePos and now - z.noiseT) then
		interval = 0.3
	end
	if not interval then
		if not z.asleep then
			z.asleep = true
			z.root.Anchored = true
			z.model:SetAttribute("Asleep", true)
		end
		z.nextTick = now + 1
		return
	end
	if z.asleep then
		z.asleep = false
		z.root.Anchored = false
		z.model:SetAttribute("Asleep", nil)
	end
	z.nextTick = now + interval
	-- E58 (FallenService): it lies there like a corpse and decides itself when to get up
	if z.extra.feign then
		z.extra.feign(z, now)
		return
	end
	Specials.tickBuffs(z, now)
	-- E16 golden runner (MayhemService): runs away from the nearest player instead of hunting
	if z.extra.flee and nearest then
		local away = z.root.Position - nearest.root.Position
		away = Vector3.new(away.X, 0, away.Z)
		if away.Magnitude < 0.5 then
			away = Vector3.new(1, 0, 0)
		end
		local turn = CFrame.Angles(0, math.rad(math.sin(now * 1.7) * 35), 0)
		z.hum.WalkSpeed = cfg.speed * z.extra.flee
		moveTo(z, z.root.Position + turn:VectorToWorldSpace(away.Unit) * 30, now)
		return
	end

	local night = daynight.isNight()
	local sight = cfg.sight * (night and 0.6 or 1)
	local crouchSight = Config.get("Controls").crouchSightMult
	local sees, target = false, nil
	if nearest then
		local range = sight * ((nearest.lit and night) and 1.6 or 1) * (nearest.crouched and crouchSight or 1)
		local to = nearest.root.Position - z.root.Position
		-- engines give the crew away: vehicles are noticed all around, not only in front
		local cone = if nearest.vehicle then 360 else 140
		if AI.inSightCone(z.root.CFrame.LookVector, to, cone, range) and not nearest.downed then
			sees = losClear(
				z.root.Position + Vector3.new(0, 2.5, 0),
				nearest.root.Position + Vector3.new(0, 1.5, 0),
				nearest.vehicle
			)
		end
		target = nearest
	end
	-- previous target stays "seen" if damaged us recently
	if
		not sees
		and z.target
		and now - z.lastSeenT < 2
		and target
		and target.player == z.target
		and not target.npc
	then
		sees = true
	end
	if sees and target then
		z.target, z.targetPos, z.lastSeenT = target.player, target.root.Position, now
	end
	-- mimics don't hunt until revealed (handled in Specials)
	-- abilities are aimed at players only; a person is clawed at like anybody else
	local ctx = {
		now = now,
		nearest = if target and not target.npc
			then {
				player = target.player,
				root = target.root,
				dist = dist,
				lit = target.lit,
				look = target.look,
				vehicle = target.vehicle,
				airborne = target.airborne,
			}
			else nil,
		sees = sees and not (target and target.npc),
	}
	local busy = now < z.busyUntil
	if not busy and (Eco.update(z, ctx) or Specials.update(z, ctx)) then
		return
	end
	if busy then
		return
	end

	-- Gate Assault (FortDefenseService): march on the gate and hit the barricade, unless a player is right there
	local siegeGoal: Vector3? = z.extra.siegeGoal
	if siegeGoal and not (sees and target and dist < 30) then
		local here = z.root.Position
		if (Vector3.new(siegeGoal.X, here.Y, siegeGoal.Z) - here).Magnitude > (z.extra.siegeRadius or 8) then
			z.hum.WalkSpeed = cfg.speed
			moveTo(z, siegeGoal, now)
		else
			z.hum:MoveTo(here)
			if now >= z.attackReadyT then
				z.attackReadyT = now + cfg.attackCd
				z.model:SetAttribute("Attacking", now)
				local hit = z.extra.siegeHit
				if hit then
					hit(cfg.damage)
				end
			end
		end
		return
	end

	local heard = z.noisePos ~= nil and now - z.noiseT < 6
	local stunned = now < z.stunnedUntil
	local inRange = sees and target ~= nil and dist <= cfg.attackRange
	local arrived = z.noisePos ~= nil and (z.root.Position - z.noisePos).Magnitude < 5
	local newState = AI.nextState(z.state, {
		hp = z.hp,
		stunned = stunned,
		seesTarget = sees,
		heardNoise = heard and z.state ~= "Chase",
		inAttackRange = inRange,
		lostFor = now - z.lastSeenT,
		loseAfter = 6,
		special = false,
		fleeing = z.fleeing,
		arrivedInvestigate = arrived,
		idleFor = now - z.stateT,
	})
	if newState ~= z.state then
		if newState == "Alert" then
			alertHorde(z, z.targetPos or z.root.Position, now)
			z.busyUntil = now + 0.45 -- brief "noticed you" pause
			z.model:SetAttribute("Telegraph", "alert")
			task.delay(0.45, function()
				z.model:SetAttribute("Telegraph", nil)
			end)
		end
		if newState == "Idle" or newState == "Wander" then
			z.noisePos, z.waypoints = nil, nil
		end
		zs.setState(z, newState)
	end
	-- speed (coordinated buff) applies per tick
	local speedMult = (now < z.buffUntil) and 1.2 or 1
	speedMult *= (z.extra.speedMult or 1) * (z.extra.woundSpeed or 1)
	if cfg.special ~= "ambush" or z.state ~= "Chase" then
		-- E47: own pace, and speed builds up from a standstill instead of jumping to full
		local want = cfg.speed
			* speedMult
			* (z.state == "Wander" and 0.4 or 1)
			* AI.pace(z.id, if cfg.tier == "boss" then 0 else MOTION.paceSpread)
		local still = z.state == "Idle" or z.state == "Stunned" or z.state == "Alert"
		z.extra.pace =
			AI.buildUp(if still then 0 else z.extra.pace or 0, want, now - (z.extra.paceT or now), MOTION)
		z.extra.paceT = now
		z.hum.WalkSpeed = z.extra.pace
	end

	local s = z.state
	if s == "Stunned" or s == "Idle" then
		z.hum:MoveTo(z.root.Position)
	elseif s == "Wander" then
		if
			not z.waypoints
			and (
				z.arrived
				or now - z.stateT < 0.2
				or (z.root.Position - (z.extra.wander or z.home)).Magnitude < 4
			)
		then
			local a = math.random() * math.pi * 2
			z.extra.wander = z.home + Vector3.new(math.cos(a), 0, math.sin(a)) * math.random(8, 28)
		end
		moveTo(z, z.extra.wander or z.home, now)
	elseif s == "Investigate" and z.noisePos then
		moveTo(z, z.noisePos, now)
	elseif (s == "Chase" or s == "Alert") and z.targetPos then
		local goal = z.targetPos
		if cfg.special == "flank" and target then
			goal += AI.flankOffset(z.id, z.targetPos - z.root.Position, dist)
		elseif cfg.tier ~= "boss" and s == "Chase" then
			goal += AI.weave(z.id, z.targetPos - z.root.Position, dist, now, MOTION)
		end
		moveTo(z, goal, now)
	elseif s == "Attack" and target then
		z.hum:MoveTo(z.root.Position)
		if now >= z.attackReadyT and (z.type ~= "Mimic" or z.extra.revealed) then
			attack(z, target, now)
		end
	elseif s == "Flee" and target then
		local away = z.root.Position - target.root.Position
		z.hum:MoveTo(z.root.Position + away.Unit * 20)
	end
end

function Service:Start()
	rayParams = sightParams()
	noise.Emitted:Connect(function(pos: Vector3, radius: number)
		local now = os.clock()
		for _, z in zs.all() do
			if z.state ~= "Dead" and z.state ~= "Chase" and z.state ~= "Attack" then
				local d = (z.root.Position - pos).Magnitude
				if
					AI.canHear(d, radius, z.cfg.hearing) and not (z.type == "Mimic" and not z.extra.revealed)
				then
					z.noisePos, z.noiseT = pos, now
					-- E55: tick wakes it (only clearing `asleep` here left the body anchored: it stood frozen for good)
					z.nextTick = math.min(z.nextTick, now)
				end
			end
		end
	end)
	zs.DamageFilter = Eco.modify
	Eco.init({
		vitals = vitals,
		noise = noise,
		combat = combat,
		zombies = zs,
		vehicles = vehicles,
		anti = anti,
		attack = attack,
		los = losClear,
	})
	zs.Died:Connect(function(z, info)
		Specials.onDeath(z)
		Eco.onDeath(z, info)
	end)
	RunService.Heartbeat:Connect(Profile.wrap("S/ZombieAI", function()
		local now = os.clock()
		refreshPlayers(now)
		-- rebuild ray filter occasionally (entities come and go)
		if now - rayT > 3 then
			rayT = now
			rayParams = sightParams()
		end
		processPaths()
		local list = {}
		for _, z in zs.all() do
			table.insert(list, z)
		end
		local n = #list
		if n == 0 then
			return
		end
		local done = 0
		for i = 1, n do
			cursor = cursor % n + 1
			local z = list[cursor]
			if z.state ~= "Dead" and now >= z.nextTick then
				local ok, err = pcall(tick, z, now)
				if not ok then
					log:error("AI tick failed for %s: %s", z.type, tostring(err))
					z.nextTick = now + 1
				end
				done += 1
				if done >= MAX_TICKS_PER_FRAME then
					break
				end
			end
		end
	end))
end

return Service
