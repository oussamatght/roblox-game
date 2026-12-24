--!strict
-- Phase E51: armed people (Config/Humans). Gangs shoot at players, at survivors and at the infected; survivors shoot at
-- gangs and infected and never at a player. Everybody uses the creature rig (ModelFactory/Zombies), so the clients
-- animate them (gait "soldier" in Logic/CreaturePose), and fires through "ShotFx", so shots look and sound like the
-- squad's. Server only: perception, cover, shooting, damage. RuinService decides where squads stand.
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Humans)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local Factory = require(ServerStorage.ModelFactory.Zombies)

local log = Logger.new("Human")
local HS = {}
HS.Deps = {
	"CombatService",
	"VitalsService",
	"ZombieService",
	"ZombieAIService",
	"NoiseService",
	"DayNightService",
	"PrefabService",
	"VehicleService",
}
HS.Died = Signal.new() -- (unit, info)

export type Unit = {
	id: number,
	type: string,
	side: string,
	stats: any,
	model: Model,
	hum: Humanoid,
	root: BasePart,
	gun: BasePart?,
	turn: AlignOrientation,
	hp: number,
	maxHp: number,
	state: string, -- Idle, Wander, Alert, Chase, Attack, Reload, Downed, Dead
	post: Vector3,
	owner: Player?,
	until_: number,
	squad: number,
	target: any?,
	lastSeen: number,
	lastPos: Vector3?,
	firstSeen: number,
	shots: number, -- left in this burst
	mag: number,
	nextShot: number,
	reloadUntil: number,
	coverAt: number,
	cover: Vector3?,
	goal: Vector3?,
	path: { Vector3 }?,
	pathAt: number,
	stuckAt: number,
	stuckPos: Vector3,
	strafeAt: number,
	nextTick: number,
	downUntil: number,
	entity: any?,
}

local combat, vitals, zs, zai, noise, daynight, prefabs, vehicles: any
local units: { [number]: Unit } = {}
local folders: { [string]: Folder } = {}
local nextId, nextSquad = 0, 0
local rng = Random.new()
local conns: { any } = {}
local rayParams: RaycastParams
local rayAt = -99

local function cfg(): any
	return Config.get("Humans")
end

function HS:Init(all)
	combat, vitals, zs, zai = all.CombatService, all.VitalsService, all.ZombieService, all.ZombieAIService
	noise, daynight, prefabs, vehicles =
		all.NoiseService, all.DayNightService, all.PrefabService, all.VehicleService
	for side, name in { foe = "Humans", ally = "Allies" } do
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = Workspace
		folders[side] = f
	end
end

function HS.units(): { [number]: Unit }
	return units
end

local function setState(u: Unit, s: string)
	if u.state ~= s then
		u.state = s
		u.model:SetAttribute("State", s)
	end
end

local function chest(u: Unit): Vector3
	return u.root.Position + Vector3.new(0, 1.6 * u.stats.scale, 0)
end

-- the shortest turn that takes direction a to direction b
local function between(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-4 then
		return if a:Dot(b) > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, a:Dot(b)))
end

-- Bodies are made in a T pose, so their arms never hang quite straight and the pose maths (which swings a straight arm)
-- would spread them. Turns the arm about its shoulder until it points down; returns where the hand is (arm space).
local function straighten(model: Model, side: string): Vector3
	local host = model:FindFirstChild(side .. " Arm") :: BasePart
	local art = model:FindFirstChild("Art_" .. string.lower(side) .. " arm") :: BasePart?
	local torso = model:FindFirstChild("Torso") :: BasePart
	local joint = torso:FindFirstChild(side .. " Shoulder") :: Motor6D
	local weld = art and art:FindFirstChildOfClass("Weld")
	if not art or not weld then
		return Vector3.new(0, -host.Size.Y / 2, 0)
	end
	local long = art.Size.X > art.Size.Y
	local out = if side == "Left" then -1 else 1
	local tip = weld.C0
		* (if long then Vector3.new(out * art.Size.X * 0.42, 0, 0) else Vector3.new(0, -art.Size.Y * 0.42, 0))
	local pivot = joint.C1.Position
	local reach = tip - pivot
	local turn = between(reach.Unit, -Vector3.yAxis)
	joint.C1 = (CFrame.new(pivot) * turn * CFrame.new(-pivot)):Inverse() * joint.C1
	-- the sleeve of a T-pose body ends a little outside the shoulder: tuck the arm into it
	joint.C0 += Vector3.new(-out * cfg().tuck[1], cfg().tuck[2], 0) * (host.Size.Y / 2)
	-- in the arm part's own space the hand did not move; `turn` maps it under the shoulder
	return tip
end

local function arm(u: Unit)
	local prefab = prefabs.get("Weapons", u.stats.weapon)
	local hand = u.model:FindFirstChild("Right Arm") :: BasePart?
	if not prefab or not hand then
		return
	end
	straighten(u.model, "Left")
	local grip = straighten(u.model, "Right")
	local joint = (u.model:FindFirstChild("Torso") :: BasePart):FindFirstChild("Right Shoulder") :: Motor6D
	local reach = (grip - joint.C1.Position).Unit
	local gun = prefab:Clone()
	local root = gun.PrimaryPart :: BasePart
	for _, d in gun:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("Weld") then
			d:Destroy()
		end
	end
	for _, d in gun:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, false, true
			if d ~= root then
				local w = Instance.new("Weld")
				w.Part0, w.Part1, w.C0 = root, d, root.CFrame:ToObjectSpace(d.CFrame)
				w.Parent = d
			end
		end
	end
	-- the barrel follows the arm: an arm raised forward aims the gun, its top away from the elbow
	local s = u.stats.scale
	local along = between(-Vector3.yAxis, reach) * CFrame.Angles(math.rad(-90), 0, 0)
	-- a joint, not a weld: the clients turn the gun with the elbow (E57)
	local w = Instance.new("Motor6D")
	w.Name = "Grip"
	w.Part0, w.Part1 = hand, root
	w.C0 = CFrame.new(grip) * along * CFrame.new(0, 0.28 * s, -0.25 * s)
	w.Parent = root
	gun.Name = "HeldWeapon"
	gun.Parent = u.model
	u.gun = root
end

local function die(u: Unit, info: any)
	setState(u, "Dead")
	u.hum.WalkSpeed = 0
	u.turn.Enabled = false
	u.root.CanCollide = false
	if u.entity then
		combat.unregister(u.entity)
		u.entity = nil
	end
	u.model:SetAttribute("Health", 0)
	HS.Died:Fire(u, info)
	task.delay(Config.get("Mayhem").corpse.seconds, function()
		units[u.id] = nil
		u.model:Destroy()
	end)
end

-- damage from anything that is not a player's weapon (players go through CombatService and end up here too)
local function hurt(u: Unit, amount: number, info: any): boolean
	if u.state == "Dead" or u.state == "Downed" then
		return false
	end
	u.hp -= amount * (1 - u.stats.armor)
	u.model:SetAttribute("Health", math.max(u.hp, 0) / u.maxHp)
	local by = info and info.player
	if by and u.side == "foe" and not u.target then
		local root = by.Character and by.Character:FindFirstChild("HumanoidRootPart")
		if root then
			u.lastPos, u.lastSeen = root.Position, os.clock()
		end
	end
	if u.hp > 0 then
		return false
	end
	if u.side == "ally" then
		-- survivors do not die: on one knee for a while
		u.hp, u.downUntil = 1, os.clock() + cfg().company.down
		setState(u, "Downed")
		u.hum:MoveTo(u.root.Position)
		return false
	end
	die(u, info)
	return true
end
HS.hurt = hurt

-- opts: side is the type's; world = stats, squad = id shared by comrades, owner + seconds = walks with that player
function HS.spawn(typeId: string, at: Vector3, opts: { [string]: any }?): Unit
	local o = opts or {}
	local stats = Logic.stats(cfg(), typeId, o.world or 1)
	nextId += 1
	local model = Factory.build(typeId, {
		scale = stats.scale,
		speed = stats.walk,
		art = stats.art,
		outfit = stats.outfit,
		tier = stats.tier,
		abilities = {},
	}, nil, rng)
	if stats.side == "ally" then
		-- not a target for the squad's aim help, and its own collision-free tag
		CollectionService:RemoveTag(model, "Zombie")
		CollectionService:AddTag(model, "Human")
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = "Zombie"
		end
	end
	model:SetAttribute("Gait", "soldier")
	model:SetAttribute("Health", 1)
	model:SetAttribute("State", "Idle")
	model:SetAttribute("ZombieType", typeId)
	model:SetAttribute("NameKey", stats.nameKey)
	model:SetAttribute("Side", stats.side)
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model.PrimaryPart :: BasePart
	local a = Instance.new("Attachment")
	a.Name, a.Parent = "TurnAt", root
	local turn = Instance.new("AlignOrientation")
	turn.Mode, turn.Attachment0 = Enum.OrientationAlignmentMode.OneAttachment, a
	turn.MaxTorque, turn.Responsiveness, turn.Enabled = 1e6, 22, false
	turn.Parent = root
	model.Parent = folders[stats.side]
	model:PivotTo(
		CFrame.new(at + Vector3.new(0, 3 * stats.scale, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	)
	root:SetNetworkOwner(nil)
	local now = os.clock()
	local u: Unit = {
		id = nextId,
		type = typeId,
		side = stats.side,
		stats = stats,
		model = model,
		hum = hum,
		root = root,
		turn = turn,
		hp = stats.hp,
		maxHp = stats.hp,
		state = "Idle",
		post = at,
		owner = o.owner,
		until_ = if o.seconds then now + o.seconds else math.huge,
		squad = o.squad or 0,
		lastSeen = -99,
		firstSeen = -99,
		shots = 0,
		mag = stats.mag,
		nextShot = 0,
		reloadUntil = 0,
		coverAt = -99,
		pathAt = 0,
		stuckAt = now,
		stuckPos = at,
		strafeAt = 0,
		nextTick = now + rng:NextNumber(0, 0.2),
		downUntil = 0,
	}
	arm(u)
	if u.side == "foe" then
		local s = stats.scale
		u.entity = combat.register({
			model = model,
			root = root,
			kind = "human",
			radius = 1.2 * s,
			height = 6 * s,
			headY = 2.3 * s,
			armor = 0, -- applied in hurt
			rewards = { xp = stats.xp, credits = stats.credits },
			alive = function()
				return u.state ~= "Dead"
			end,
			takeDamage = function(amount: number, info: any)
				return hurt(u, amount, info)
			end,
		})
	end
	units[u.id] = u
	return u
end

function HS.newSquad(): number
	nextSquad += 1
	return nextSquad
end

function HS.remove(u: Unit)
	if u.entity then
		combat.unregister(u.entity)
		u.entity = nil
	end
	units[u.id] = nil
	u.state = "Dead"
	u.model:Destroy()
end

function HS.companions(p: Player): { Unit }
	local out = {}
	for _, u in units do
		if u.owner == p and u.state ~= "Dead" then
			table.insert(out, u)
		end
	end
	return out
end

------------------------------------------------------------------------------------------------- senses
local function clear(from: Vector3, to: Vector3, vehicle: any?): boolean
	local hit = Workspace:Raycast(from, to - from, rayParams)
	return hit == nil or (vehicle ~= nil and hit.Instance:IsDescendantOf(vehicle.model))
end

type Mark = {
	kind: string, -- player, infected, human
	root: BasePart,
	crouched: boolean,
	player: Player?,
	z: any?,
	unit: Unit?,
	vehicle: any?,
}
local marks: { foe: { Mark }, ally: { Mark } } = { foe = {}, ally = {} }
local playerSpots: { Vector3 } = {}

-- one list of possible targets per side, rebuilt a few times a second
local function look()
	table.clear(marks.foe)
	table.clear(marks.ally)
	table.clear(playerSpots)
	local now = Workspace:GetServerTimeNow()
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			table.insert(playerSpots, root.Position)
			local film = p:GetAttribute("CinematicUntil")
			if
				not p:GetAttribute("Downed")
				and not p:GetAttribute("InSafeZone")
				and not p:GetAttribute("InShelter")
				and not (typeof(film) == "number" and film > now)
			then
				local v = vehicles.of(p)
				table.insert(marks.foe, {
					kind = "player",
					root = root,
					player = p,
					crouched = p:GetAttribute("Crouched") == true,
					vehicle = if v and not v.dead then v else nil,
				})
			end
		end
	end
	for _, z in zs.all() do
		if z.state ~= "Dead" and not z.asleep and not z.cfg.siege then
			local m: Mark = { kind = "infected", root = z.root, z = z, crouched = false }
			table.insert(marks.foe, m)
			table.insert(marks.ally, m)
		end
	end
	for _, u in units do
		if u.state ~= "Dead" and u.state ~= "Downed" then
			table.insert(
				if u.side == "foe" then marks.ally else marks.foe,
				{ kind = "human", root = u.root, unit = u, crouched = false }
			)
		end
	end
end

local function pick(u: Unit, alert: boolean, night: boolean): (Mark?, number)
	local eye = chest(u)
	local face = u.root.CFrame.LookVector
	local infectedSight = cfg().brain.infectedSight
	local list: { { m: Mark, d: number, s: number } } = {}
	for _, m in marks[u.side] do
		if m.root.Parent then
			local to = m.root.Position - eye
			local d = to.Magnitude
			if m.kind == "infected" and d > infectedSight then
				continue
			end
			if Logic.notices(cfg(), u.stats, face, to, alert, night, m.crouched) then
				table.insert(list, { m = m, d = d, s = Logic.priority(d, m.kind) })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.s < b.s
	end)
	for i = 1, math.min(#list, 3) do
		local c = list[i]
		if clear(eye, c.m.root.Position + Vector3.new(0, 1.2, 0), c.m.vehicle) then
			return c.m, c.d
		end
	end
	return nil, math.huge
end

------------------------------------------------------------------------------------------------- legs
local function walk(u: Unit, goal: Vector3, speed: number, now: number)
	u.hum.WalkSpeed = speed
	local pos = u.root.Position
	local flat = Vector3.new(goal.X - pos.X, 0, goal.Z - pos.Z).Magnitude
	if flat < 2.5 then
		u.hum:MoveTo(pos)
		u.path = nil
		return
	end
	if now - u.stuckAt > 1.2 then
		if (pos - u.stuckPos).Magnitude < 1.2 then
			u.hum.Jump = true
			u.pathAt = 0
			u.path = {}
		end
		u.stuckAt, u.stuckPos = now, pos
	end
	local path = u.path
	if path and #path > 0 then
		local wp = path[1]
		if Vector3.new(wp.X - pos.X, 0, wp.Z - pos.Z).Magnitude < 3 then
			table.remove(path, 1)
			wp = path[1]
		end
		if wp then
			u.hum:MoveTo(wp)
			if wp.Y - pos.Y > 1.5 then
				u.hum.Jump = true
			end
			return
		end
	end
	u.hum:MoveTo(goal)
	local open = clear(pos, Vector3.new(goal.X, pos.Y, goal.Z))
	if open and path == nil or now < u.pathAt then
		return
	end
	u.pathAt = now + 2.5
	task.spawn(function()
		local p = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5.5, AgentCanJump = true })
		local ok = pcall(function()
			p:ComputeAsync(pos, goal)
		end)
		if ok and p.Status == Enum.PathStatus.Success and u.state ~= "Dead" then
			local pts = {}
			for i, wp in p:GetWaypoints() do
				if i > 1 then
					table.insert(pts, wp.Position)
				end
			end
			u.path = pts
		else
			u.path = nil
		end
	end)
end

-- a spot near by where the enemy's line is blocked low and free high: kneel to hide, stand to shoot
local function findCover(u: Unit, threat: Vector3): Vector3?
	local b = cfg().brain
	local pos = u.root.Position
	local ground = pos.Y - 3 * u.stats.scale
	local best, bestCost = nil :: Vector3?, math.huge
	local a0 = rng:NextNumber(0, 6.28)
	for _, r in b.coverSearch do
		for k = 0, 4 do
			local a = a0 + k * 1.257 + r
			local p = Vector3.new(pos.X + math.cos(a) * r, ground, pos.Z + math.sin(a) * r)
			local eye = threat + Vector3.new(0, 1.5, 0)
			if not clear(eye, p + Vector3.new(0, b.coverLow, 0)) then
				local cost = r + (if clear(eye, p + Vector3.new(0, b.coverHigh, 0)) then 0 else 9)
				if cost < bestCost and clear(pos, p + Vector3.new(0, 3, 0)) then
					best, bestCost = p, cost
				end
			end
		end
		if best then
			return best
		end
	end
	return nil
end

------------------------------------------------------------------------------------------------- shooting
local function face(u: Unit, at: Vector3?)
	if not at then
		u.turn.Enabled, u.hum.AutoRotate = false, true
		return
	end
	local d = Vector3.new(at.X - u.root.Position.X, 0, at.Z - u.root.Position.Z)
	if d.Magnitude > 0.2 then
		u.hum.AutoRotate = false
		u.turn.CFrame = CFrame.lookAt(Vector3.zero, d)
		u.turn.Enabled = true
	end
end

local function shoot(u: Unit, m: Mark, dist: number)
	local s, b = u.stats, cfg().brain
	local muzzle = u.gun and u.gun:FindFirstChild("Muzzle")
	local from = if muzzle and muzzle:IsA("Attachment") then muzzle.WorldPosition else chest(u)
	local to = m.root.Position + Vector3.new(0, 0.8, 0)
	local speed = (m.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local rank = 1
	if m.player then
		for _, o in units do
			if o.id < u.id and o.state == "Attack" and o.target and o.target.player == m.player then
				rank += 1
			end
		end
	end
	local chance = Logic.chance(cfg(), s, dist, speed, m.crouched, os.clock() - u.firstSeen, rank)
	local hit = rng:NextNumber() < chance
	if hit then
		if m.player then
			if m.vehicle then
				vehicles.damage(m.vehicle, s.damage * b.vehicleShare, "human")
			else
				vitals.damage(m.player, s.damage, u.root.Position, "human")
			end
		elseif m.z then
			combat.damage(m.z.entity, s.damage * b.zombieMult, { weapon = s.weapon, pos = from })
		elseif m.unit then
			hurt(m.unit, s.damage, { pos = from })
		end
	else
		to += Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-1.5, 2.5), rng:NextNumber(-3, 3)) + (
			to - from
		).Unit * 14
	end
	u.model:SetAttribute("Attacking", os.clock())
	Net.fireAll("ShotFx", 0, s.weapon, from, { to }, "", false)
	noise.emit(from, b.noise, u.model)
end

------------------------------------------------------------------------------------------------- brain
local function rally(u: Unit, now: number)
	for _, o in units do
		if
			o ~= u
			and o.side == u.side
			and not o.target
			and o.state ~= "Dead"
			and (o.root.Position - u.root.Position).Magnitude < cfg().brain.tellRange
		then
			o.lastPos, o.lastSeen = u.lastPos, now
		end
	end
end

local function rest(u: Unit, now: number)
	-- nothing to shoot at: follow the player, or walk the camp
	u.target = nil
	face(u, nil)
	u.model:SetAttribute("Telegraph", nil)
	if u.mag < u.stats.mag * 0.5 and now >= u.reloadUntil then
		u.mag, u.reloadUntil = u.stats.mag, now + u.stats.reload
	end
	if u.hp < u.maxHp and u.side == "ally" then
		u.hp = math.min(u.maxHp, u.hp + cfg().company.regen * cfg().brain.tick)
		u.model:SetAttribute("Health", u.hp / u.maxHp)
	end
	local owner = u.owner
	if owner then
		local root = owner.Character and owner.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			setState(u, "Idle")
			return
		end
		local c = cfg().company
		local d = (root.Position - u.root.Position).Magnitude
		if d > c.catchUp and not vehicles.of(owner) then
			local back = root.CFrame * CFrame.new(if u.id % 2 == 0 then 5 else -5, 0, 9)
			local hit =
				Workspace:Raycast(back.Position + Vector3.new(0, 8, 0), Vector3.new(0, -30, 0), rayParams)
			if hit then
				u.model:PivotTo(CFrame.new(hit.Position + Vector3.new(0, 3.2, 0)))
				u.path = nil
			end
		elseif d > c.follow then
			local side = root.CFrame.RightVector * (if u.id % 2 == 0 then 5 else -5)
			walk(u, root.Position + side - root.CFrame.LookVector * 5, u.stats.run, now)
			setState(u, "Wander")
			return
		end
		u.hum:MoveTo(u.root.Position)
		setState(u, "Idle")
		return
	end
	if u.lastPos and now - u.lastSeen < cfg().brain.loseAfter * 2 and u.side == "foe" then
		walk(u, u.lastPos, u.stats.walk * 1.4, now) -- goes and looks
		setState(u, "Alert")
		return
	end
	u.lastPos = nil
	if not u.goal or (u.root.Position - u.goal).Magnitude < 5 or now > u.strafeAt then
		u.strafeAt = now + rng:NextNumber(6, 14)
		local a, r = rng:NextNumber(0, 6.28), rng:NextNumber(4, cfg().brain.patrol)
		u.goal = if rng:NextNumber() < 0.4
			then nil
			else u.post + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
	end
	if u.goal then
		walk(u, u.goal, u.stats.walk, now)
		setState(u, "Wander")
	else
		u.hum:MoveTo(u.root.Position)
		setState(u, "Idle")
	end
end

local function fight(u: Unit, m: Mark?, dist: number, now: number)
	local s, b = u.stats, cfg().brain
	local at = if m then m.root.Position else u.lastPos :: Vector3
	face(u, at)
	local reloading = now < u.reloadUntil
	if u.mag <= 0 and not reloading then
		u.mag, u.shots, u.reloadUntil = s.mag, 0, now + s.reload
		reloading = true
	end
	-- legs
	local act = Logic.move(s, dist, reloading, m ~= nil, u.hp / u.maxHp)
	if (act == "cover" or act == "strafe") and now - u.coverAt > b.coverEvery then
		u.coverAt = now
		u.cover = findCover(u, at)
	end
	local kneel = false
	if u.owner and (act == "advance") then
		-- companions do not run off after far targets
		local root = u.owner.Character and u.owner.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - u.root.Position).Magnitude > cfg().company.follow * 2 then
			walk(u, root.Position, s.run, now)
			act = ""
		end
	end
	if act == "advance" then
		walk(u, at, s.run, now)
	elseif act == "retreat" then
		local away = u.root.Position - at
		walk(u, u.root.Position + Vector3.new(away.X, 0, away.Z).Unit * 14, s.run, now)
	elseif u.cover and act ~= "" then
		walk(u, u.cover, s.run, now)
		kneel = (u.root.Position - u.cover).Magnitude < 5 and (reloading or u.shots <= 0)
	elseif act == "strafe" then
		if now > u.strafeAt then
			u.strafeAt = now + rng:NextNumber(1.2, 2.6)
			local side = (at - u.root.Position):Cross(Vector3.yAxis)
			local r = rng:NextNumber(b.strafe[1], b.strafe[2]) * (if rng:NextNumber() < 0.5 then -1 else 1)
			u.goal = u.root.Position + (if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis) * r
		end
		walk(u, u.goal or u.root.Position, s.walk * 1.3, now)
	end
	u.model:SetAttribute("Telegraph", if kneel then "crouch" else nil)
	-- trigger
	if reloading then
		setState(u, "Reload")
		return
	end
	setState(u, if m then "Attack" else "Chase")
	if not m or dist > s.range or now - u.firstSeen < s.windup then
		return
	end
	if u.shots <= 0 and now >= u.nextShot then
		u.shots = rng:NextInteger(s.burst[1], s.burst[2])
	end
	-- several rounds may fall into one think step
	local n = 0
	while u.shots > 0 and u.mag > 0 and now >= u.nextShot and n < 3 do
		n += 1
		u.shots -= 1
		u.mag -= 1
		u.nextShot = math.max(u.nextShot, now - b.tick) + s.interval
		if n == 1 then
			shoot(u, m, dist)
		else
			task.delay((n - 1) * s.interval, function()
				if u.state == "Attack" and m.root.Parent then
					shoot(u, m, dist)
				end
			end)
		end
		if u.shots <= 0 then
			u.nextShot = now + rng:NextNumber(s.pause[1], s.pause[2])
		end
	end
end

local function think(u: Unit, now: number, night: boolean)
	local near = math.huge
	for _, p in playerSpots do
		near = math.min(near, (p - u.root.Position).Magnitude)
	end
	if near > cfg().brain.sleep and not u.owner then -- companions never sleep: they catch up
		if not u.root.Anchored then
			u.root.Anchored = true
			setState(u, "Idle")
		end
		return
	end
	u.root.Anchored = false
	if u.root.Position.Y < Workspace.FallenPartsDestroyHeight + 60 or not u.root.Parent then
		HS.remove(u)
		return
	end
	if u.owner and (now > u.until_ or not u.owner.Parent) then
		if u.owner.Parent then
			Net.fire(u.owner, "Notify", "human.leaves")
		end
		HS.remove(u)
		return
	end
	if u.state == "Downed" then
		u.hum:MoveTo(u.root.Position)
		u.model:SetAttribute("Telegraph", "crouch")
		if now > u.downUntil then
			u.hp = u.maxHp * 0.6
			u.model:SetAttribute("Health", 0.6)
			u.model:SetAttribute("Telegraph", nil)
			setState(u, "Idle")
		end
		return
	end
	local alert = now - u.lastSeen < cfg().brain.loseAfter
	local m, d = pick(u, alert, night)
	if m then
		if not alert then
			u.firstSeen = now
			u.lastPos = m.root.Position
			setState(u, "Alert")
			rally(u, now)
		end
		u.target, u.lastSeen, u.lastPos = m, now, m.root.Position
		fight(u, m, d, now)
	elseif alert and u.lastPos and u.target then
		fight(u, nil, (u.lastPos - u.root.Position).Magnitude, now)
	else
		rest(u, now)
	end
end

function HS:Start()
	rayParams = combat.rayParams({ folders.foe, folders.ally })
	-- the infected hunt people as well
	zai.Extras = function(into: { any })
		for _, u in units do
			if u.state ~= "Dead" and u.state ~= "Downed" and not u.root.Anchored then
				table.insert(into, {
					npc = u,
					root = u.root,
					safe = false,
					downed = false,
					lit = false,
					look = u.root.CFrame.LookVector,
					crouched = false,
					airborne = false,
				})
			end
		end
	end
	zai.StrikeExtra = function(entry: any, damage: number, at: Vector3)
		hurt(entry.npc, damage, { pos = at })
	end
	table.insert(
		conns,
		noise.Emitted:Connect(function(pos: Vector3, radius: number, source: Instance?)
			if not source or not Players:GetPlayerFromCharacter(source) then
				return
			end
			local now = os.clock()
			for _, u in units do
				if u.side == "foe" and not u.target and (u.root.Position - pos).Magnitude < radius then
					u.lastPos, u.lastSeen = pos, now
				end
			end
		end)
	)
	local looked = 0
	table.insert(
		conns,
		RunService.Heartbeat:Connect(Profile.wrap("S/Humans", function()
			if next(units) == nil then
				return
			end
			local now = os.clock()
			if now - rayAt > 3 then
				rayAt = now
				rayParams = combat.rayParams({ folders.foe, folders.ally })
			end
			if now - looked > 0.2 then
				looked = now
				look()
			end
			local night = daynight.isNight()
			for _, u in units do
				if u.state ~= "Dead" and now >= u.nextTick then
					u.nextTick = now + cfg().brain.tick
					local ok, err = pcall(think, u, now, night)
					if not ok then
						log:error("%s failed: %s", u.type, tostring(err))
						u.nextTick = now + 1
					end
				end
			end
		end))
	)
end

function HS:Destroy()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	for _, u in units do
		u.model:Destroy()
	end
	table.clear(units)
	zai.Extras, zai.StrikeExtra = nil, nil
end

return HS
