--!strict
-- Phase E20: behaviours of the world ecosystems' creatures (Config/Ecosystems.abilities). Runs inside the zombie AI
-- tick before the archetype's own special (Lib/ZombieSpecials). Everything that hurts is decided here on the server:
-- players through VitalsService, vehicles through VehicleService.strike. Clients only get EcoFx cues and attributes
-- (Telegraph, Burrowed, Enraged, Morph, Adapted) to draw warnings.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local Ecosystem = require(Shared.Logic.Ecosystem)
local MapData = require(Shared.Logic.MapData)
local Threat = require(Shared.Logic.VehicleThreat)
local Specials = require(script.Parent.ZombieSpecials)

local X = {}

local svc: any = {}
local eco: any
local rng = Random.new()
local FLAT = Vector3.new(1, 0, 1)
local WARN = Color3.fromRGB(220, 50, 40)

function X.init(services: any)
	svc = services
	eco = Config.get("Ecosystems")
end

local function alive(z: any): boolean
	return z.state ~= "Dead" and z.model.Parent ~= nil and os.clock() >= z.stunnedUntil
end

local function glow(z: any): Color3
	local w = eco.worlds[z.cfg.world or 1]
	return Color3.fromRGB(w.glow[1], w.glow[2], w.glow[3])
end
X.glow = glow

local function ground(pos: Vector3): Vector3
	local hit = Workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -60, 0), svc.combat.rayParams())
	return hit and hit.Position or pos
end
X.ground = ground

local function telegraph(z: any, kind: string, seconds: number)
	z.model:SetAttribute("Telegraph", kind)
	z.busyUntil = os.clock() + seconds
	z.hum:MoveTo(z.root.Position)
	task.delay(seconds, function()
		if z.model:GetAttribute("Telegraph") == kind then
			z.model:SetAttribute("Telegraph", nil)
		end
	end)
end
X.telegraph = telegraph

local function warn(pos: Vector3, radius: number, seconds: number, color: Color3?)
	Net.fireAll("EcoFx", "circle", pos, radius, seconds, color or WARN)
end
X.warn = warn

-- ===== statuses =====
local slows: { [Player]: { mult: number, untilT: number } } = {}

function X.status(player: Player, id: string)
	local s = eco.statuses[id]
	if not s then
		return
	end
	if s.dps then
		Specials.applyDot(player, s.dps, s.seconds)
	end
	if s.slow then
		local untilT = os.clock() + s.seconds
		local cur = slows[player]
		local mult = if cur and cur.untilT > os.clock() then math.min(cur.mult, s.slow) else s.slow
		slows[player] = { mult = mult, untilT = untilT }
		player:SetAttribute("StatusSlow", mult)
		svc.vitals.recalc(player)
		task.delay(s.seconds + 0.02, function()
			local now = slows[player]
			if now and now.untilT <= os.clock() then
				slows[player] = nil
				if player.Parent then
					player:SetAttribute("StatusSlow", nil)
					svc.vitals.recalc(player)
				end
			end
		end)
	end
	player:SetAttribute("Status", id)
	player:SetAttribute("StatusUntil", Workspace:GetServerTimeNow() + s.seconds)
end

-- ===== damage helpers (shared with Lib/EcoBosses) =====
local function rootOf(p: Player): BasePart?
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if hum and hum.Health > 0 then root else nil
end

-- enclosed vehicle the player sits in (bikes leave the rider exposed)
function X.vehicleOf(player: Player): any?
	local v = svc.vehicles.of(player)
	return if v and not v.dead and v.cfg.class ~= "bike" then v else nil
end

-- Hurts a player, or the vehicle around them. Returns the damage dealt.
function X.hurt(z: any, player: Player, mult: number, status: string?): number
	local v = X.vehicleOf(player)
	if v then
		return svc.vehicles.strike(v, z, mult)
	end
	local buff = if os.clock() < z.buffUntil then 1.2 else 1
	local dealt = svc.vitals.damage(player, z.cfg.damage * mult * buff, z.root.Position, "zombie")
	if dealt > 0 and status then
		X.status(player, status)
	end
	return dealt
end

export type Target = { player: Player, root: BasePart, vehicle: any? }

-- players (or their hulls) within `radius` of a point
function X.targets(pos: Vector3, radius: number): { Target }
	local out: { Target } = {}
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if root then
			local v = X.vehicleOf(p)
			local d = if v
				then Threat.hullDistance(v.chassis.CFrame, v.cfg.size, pos)
				else (root.Position - pos).Magnitude
			if d <= radius then
				table.insert(out, { player = p, root = root, vehicle = v })
			end
		end
	end
	return out
end

function X.inAir(p: Player): boolean
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.FloorMaterial == Enum.Material.Air
end

-- area hit; `jumpable` ground waves miss players who are in the air
function X.blast(z: any, pos: Vector3, radius: number, mult: number, status: string?, jumpable: boolean?)
	for _, t in X.targets(pos, radius) do
		if not (jumpable and not t.vehicle and X.inAir(t.player)) then
			X.hurt(z, t.player, mult, status)
		end
	end
end

function X.push(root: BasePart, v: Vector3)
	local p = Players:GetPlayerFromCharacter(root.Parent)
	if p and not svc.vehicles.of(p) then
		svc.anti.exempt(p, 1.5)
		root.AssemblyLinearVelocity = v
	end
end

function X.disorient(player: Player, seconds: number)
	player:SetAttribute("Disoriented", os.clock() + seconds)
	player:SetAttribute("CompassJammed", true)
	task.delay(seconds, function()
		if (player:GetAttribute("Disoriented") or 0) <= os.clock() + 0.05 then
			player:SetAttribute("Disoriented", nil)
			player:SetAttribute("CompassJammed", nil)
		end
	end)
end

-- ===== active abilities: (z, near, numbers) -> started? =====
type Act = (any, any, any) -> boolean
local ACT: { [string]: Act } = {}
X.ACT = ACT

local function flatDir(from: Vector3, to: Vector3, fallback: Vector3): Vector3
	local d = (to - from) * FLAT
	return d.Magnitude > 0.1 and d.Unit or fallback
end
X.flatDir = flatDir

local function face(z: any, dir: Vector3)
	z.root.CFrame = CFrame.lookAt(z.root.Position, z.root.Position + dir)
end

function ACT.charge(z, near, a)
	if near.dist < a.min or near.dist > a.max or near.airborne then
		return false
	end
	local dir = flatDir(z.root.Position, near.root.Position, z.root.CFrame.LookVector)
	face(z, dir)
	telegraph(z, "charge", a.windup)
	z.busyUntil = os.clock() + a.windup + a.seconds + 0.2
	local from = ground(z.root.Position)
	Net.fireAll("EcoFx", "line", from, from + dir * a.speed * a.seconds, 3 * z.cfg.scale, a.windup, glow(z))
	task.delay(a.windup, function()
		local t = 0
		local hit: { [Player]: boolean } = {}
		while t < a.seconds and alive(z) do
			z.hum.WalkSpeed = a.speed
			z.hum:MoveTo(z.root.Position + dir * 30)
			for _, q in X.targets(z.root.Position, 4.5 * z.cfg.scale) do
				if not hit[q.player] then
					hit[q.player] = true
					X.hurt(z, q.player, a.damage, z.cfg.onHit)
					X.push(q.root, dir * a.push + Vector3.new(0, 25, 0))
				end
			end
			t += task.wait(0.1)
		end
		if z.state ~= "Dead" then
			z.hum.WalkSpeed = z.cfg.speed
		end
	end)
	return true
end

function ACT.shockwave(z, near, a)
	if near.dist > a.range then
		return false
	end
	telegraph(z, "slam", a.windup)
	local pos = ground(z.root.Position)
	warn(pos, a.radius, a.windup)
	task.delay(a.windup, function()
		if alive(z) then
			Net.fireAll("EcoFx", "wave", pos, a.radius, glow(z))
			X.blast(z, pos, a.radius, a.damage, z.cfg.onHit, true)
		end
	end)
	return true
end

function ACT.cleave(z, near, a)
	if near.dist > a.range or near.airborne then
		return false
	end
	face(z, flatDir(z.root.Position, near.root.Position, z.root.CFrame.LookVector))
	telegraph(z, "cleave", a.windup + (a.hits - 1) * a.between)
	for i = 1, a.hits do
		task.delay(a.windup + (i - 1) * a.between, function()
			if not alive(z) then
				return
			end
			z.model:SetAttribute("Attacking", os.clock())
			Net.fireAll("EcoFx", "slash", z.root.CFrame, a.range, glow(z))
			for _, q in X.targets(z.root.Position, a.range) do
				local dir = flatDir(z.root.Position, q.root.Position, z.root.CFrame.LookVector)
				if q.vehicle or dir:Dot(z.root.CFrame.LookVector) > 0.2 then
					X.hurt(z, q.player, a.damage, z.cfg.onHit)
				end
			end
		end)
	end
	return true
end

function ACT.summon(z, _near, a)
	local kids = z.extra.kids or {}
	z.extra.kids = kids
	for i = #kids, 1, -1 do
		if kids[i].state == "Dead" then
			table.remove(kids, i)
		end
	end
	if #kids >= a.limit then
		return false
	end
	telegraph(z, "summon", 1)
	svc.noise.emit(z.root.Position, 110, z.model)
	task.delay(0.8, function()
		if not alive(z) then
			return
		end
		local pool = Ecosystem.ofTier(eco, z.cfg.world, "normal")
		for i = 1, a.count do
			local ang = rng:NextNumber(0, math.pi * 2) + i
			local pos = ground(z.root.Position + Vector3.new(math.cos(ang), 0, math.sin(ang)) * a.ring)
			Net.fireAll("EcoFx", "dig", pos, glow(z))
			local kid = svc.zombies.spawn(
				pool[rng:NextInteger(1, #pool)],
				pos,
				{ exact = true, trial = z.extra.trial }
			)
			if kid then
				kid.noisePos, kid.noiseT = z.targetPos or z.root.Position, os.clock()
				table.insert(kids, kid)
			end
		end
	end)
	return true
end

function ACT.burrow(z, near, a)
	if near.dist < a.min or near.dist > a.max or near.airborne then
		return false
	end
	z.busyUntil = os.clock() + a.under + a.rise + 0.4
	z.hum:MoveTo(z.root.Position)
	z.model:SetAttribute("Burrowed", true)
	Net.fireAll("EcoFx", "dig", ground(z.root.Position), glow(z))
	task.delay(a.under, function()
		if z.state == "Dead" or not near.root.Parent then
			z.model:SetAttribute("Burrowed", nil)
			return
		end
		local pos = ground(near.root.Position)
		warn(pos, a.radius, a.rise)
		task.wait(a.rise)
		z.model:SetAttribute("Burrowed", nil)
		if z.state == "Dead" then
			return
		end
		z.root.CFrame = CFrame.new(pos + Vector3.new(0, 3 * z.cfg.scale, 0)) * z.root.CFrame.Rotation
		Net.fireAll("EcoFx", "dig", pos, glow(z))
		X.blast(z, pos, a.radius, a.damage, z.cfg.onHit)
	end)
	return true
end

-- puts a creature behind a player, never through a wall
function X.behind(z: any, root: BasePart, distance: number)
	local from = root.Position
	local back = -(root.CFrame.LookVector * FLAT)
	back = back.Magnitude > 0.1 and back.Unit or Vector3.zAxis
	local wall = Workspace:Raycast(from, back * distance, svc.combat.rayParams())
	local pos = ground(from + back * (wall and math.max(wall.Distance - 1.5, 0) or distance))
	local y = pos.Y + 3 * z.cfg.scale
	z.root.CFrame = CFrame.lookAt(Vector3.new(pos.X, y, pos.Z), Vector3.new(from.X, y, from.Z + 0.01))
end

function ACT.phase(z, near, a)
	if near.dist < a.min or near.dist > a.max or near.airborne then
		return false
	end
	telegraph(z, "blink", a.windup)
	z.busyUntil = os.clock() + a.windup + 0.5
	Net.fireAll("EcoFx", "smoke", z.root.Position, glow(z))
	task.delay(a.windup, function()
		if not alive(z) or not near.root.Parent then
			return
		end
		X.behind(z, near.root, 6)
		Net.fireAll("EcoFx", "smoke", z.root.Position, glow(z))
		task.wait(0.4)
		if alive(z) then
			z.model:SetAttribute("Attacking", os.clock())
			X.blast(z, z.root.Position, a.radius, a.damage, z.cfg.onHit)
		end
	end)
	return true
end

function ACT.drag(z, near, a)
	if near.dist < a.min or near.dist > a.max or near.airborne then
		return false
	end
	telegraph(z, "drag", a.windup)
	Net.fireAll("EcoFx", "chain", z.root, near.root, a.windup + 0.3, glow(z))
	task.delay(a.windup, function()
		if not alive(z) or not near.root.Parent then
			return
		end
		local to = z.root.Position - near.root.Position
		if to.Magnitude > a.max * 1.2 or not svc.los(z.root.Position, near.root.Position, near.vehicle) then
			return -- the prey broke the line in time
		end
		X.hurt(z, near.player, a.damage, z.cfg.onHit)
		if near.vehicle then
			if near.vehicle.maxHp <= a.lightHp then
				svc.vehicles.hinder(near.vehicle, a.hinder, a.hinderSeconds)
			end
		else
			local dir = flatDir(near.root.Position, z.root.Position, Vector3.zAxis)
			X.push(near.root, dir * a.pull + Vector3.new(0, 18, 0))
		end
	end)
	return true
end

function ACT.emp(z, near, a)
	if near.dist > a.range then
		return false
	end
	telegraph(z, "emp", a.windup)
	warn(ground(z.root.Position), a.range, a.windup, glow(z))
	task.delay(a.windup, function()
		if not alive(z) then
			return
		end
		Net.fireAll("EcoFx", "burst", z.root.Position, a.range, glow(z))
		for _, q in X.targets(z.root.Position, a.range) do
			X.hurt(z, q.player, a.damage, "shock")
			if q.vehicle then
				svc.vehicles.hinder(q.vehicle, a.hinder, a.hinderSeconds)
			end
		end
	end)
	return true
end

-- scream aimed at aircraft: hurts the airframe a little and throws the pilot's aim and compass off
function ACT.jam(z, near, a)
	if near.dist > a.range or not (near.vehicle and near.vehicle.cfg.air) then
		return false
	end
	telegraph(z, "scream", 1)
	task.delay(0.7, function()
		if alive(z) and near.vehicle and not near.vehicle.dead then
			Net.fireAll("EcoFx", "burst", z.root.Position, 25, glow(z))
			X.hurt(z, near.player, 1)
			X.disorient(near.player, a.seconds)
		end
	end)
	return true
end

function ACT.fuse(z, near, a)
	if near.dist > a.range then
		return false
	end
	telegraph(z, "fuse", a.seconds)
	z.busyUntil = os.clock() + a.seconds + 1
	warn(ground(z.root.Position), a.radius, a.seconds)
	task.delay(a.seconds, function()
		if not alive(z) then
			return -- shot in time
		end
		local pos = z.root.Position
		Net.fireAll("EcoFx", "burst", pos, a.radius, glow(z))
		svc.noise.emit(pos, 160, z.model)
		X.blast(z, pos, a.radius, a.damage, z.cfg.onHit)
		svc.combat.damage(z.entity, z.maxHp * 50, { weapon = "self", fused = true })
	end)
	return true
end

local function bolt(z: any, near: any, a: any): boolean
	if near.dist > a.range or near.dist < 7 then
		return false
	end
	telegraph(z, "spit", 0.45)
	task.delay(0.4, function()
		if not alive(z) or not near.root.Parent then
			return
		end
		local from = z.root.Position + Vector3.new(0, 1.8 * z.cfg.scale, 0)
		local body: BasePart = if near.vehicle then near.vehicle.chassis else near.root
		local dist = (body.Position - from).Magnitude
		local lead = body.AssemblyLinearVelocity * math.min(dist / a.speed, 1.2) * 0.6
		local to = body.Position + lead - (if near.vehicle then Vector3.zero else Vector3.new(0, 2, 0))
		local wall = Workspace:Raycast(from, to - from, svc.combat.rayParams())
		if wall then
			to = wall.Position
		end
		local time = (to - from).Magnitude / a.speed
		Net.fireAll("EcoFx", "bolt", from, to, time, glow(z))
		task.wait(time)
		X.blast(z, to, a.radius, a.damage, a.status)
		if a.pool then
			Specials.hazard(ground(to), a.radius, z.cfg.damage * a.poolShare, a.pool, glow(z))
		end
	end)
	return true
end
ACT.shard, ACT.acid, ACT.kite = bolt, bolt, bolt

function ACT.lob(z, near, a)
	if near.dist > a.range or near.dist < 10 or near.airborne then
		return false
	end
	telegraph(z, "lob", 0.6)
	local pos = ground(near.root.Position + near.root.AssemblyLinearVelocity * FLAT * 0.5)
	warn(pos, a.radius, a.windup)
	Net.fireAll("EcoFx", "lob", z.root.Position + Vector3.new(0, 3, 0), pos, a.windup, glow(z))
	task.delay(a.windup, function()
		Net.fireAll("EcoFx", "burst", pos, a.radius, Color3.fromRGB(255, 150, 60))
		X.blast(z, pos, a.radius, a.damage)
	end)
	return true
end

-- ===== flight =====
local function land(z: any)
	local lv = z.root:FindFirstChild("FlyV")
	if lv then
		lv:Destroy()
		for _, name in { "FlyO", "FlyA" } do
			local d = z.root:FindFirstChild(name)
			if d then
				d:Destroy()
			end
		end
		z.hum.PlatformStand = false
	end
end

local function flyTo(z: any, goal: Vector3, speed: number)
	local lv = z.root:FindFirstChild("FlyV") :: LinearVelocity?
	if not lv then
		local att = Instance.new("Attachment")
		att.Name = "FlyA"
		att.Parent = z.root
		local n = Instance.new("LinearVelocity")
		n.Name, n.Attachment0, n.MaxForce = "FlyV", att, math.huge
		n.RelativeTo = Enum.ActuatorRelativeTo.World
		n.Parent = z.root
		local ao = Instance.new("AlignOrientation")
		ao.Name, ao.Mode, ao.Attachment0 = "FlyO", Enum.OrientationAlignmentMode.OneAttachment, att
		ao.Responsiveness, ao.MaxTorque = 25, math.huge
		ao.Parent = z.root
		z.hum.PlatformStand = true
		lv = n
	end
	local d = goal - z.root.Position
	local v = if d.Magnitude > 1 then d.Unit * math.min(speed, d.Magnitude * 4) else Vector3.zero;
	(lv :: LinearVelocity).VectorVelocity = v
	local flat = d * FLAT
	local ao = z.root:FindFirstChild("FlyO") :: AlignOrientation?
	if ao and flat.Magnitude > 0.5 then
		ao.CFrame = CFrame.lookAt(Vector3.zero, flat)
	end
end

-- Runs a creature's abilities. Returns true when it took over this AI tick.
function X.update(z: any, ctx: any): boolean
	local list = z.cfg.abilities
	if not list or #list == 0 then
		return false
	end
	local now, near = ctx.now, ctx.nearest
	local A = eco.abilities
	local ex = z.extra
	local dt = math.clamp(now - (ex.ecoT or now), 0, 1)
	ex.ecoT = now
	local speed, cd = 1, 1
	-- passives
	for _, id in list do
		local a = A[id]
		if id == "regen" then
			if z.hp < z.maxHp and now - (ex.hurtT or 0) > a.delay then
				z.hp = math.min(z.maxHp, z.hp + z.maxHp * a.perSecond * dt)
				z.model:SetAttribute("Health", z.hp / z.maxHp)
			end
		elseif id == "enrage" then
			if z.hp / z.maxHp < a.below then
				speed *= a.speed
				cd *= a.cooldown
				if not ex.enraged then
					ex.enraged = true
					z.model:SetAttribute("Enraged", true)
				end
			end
		elseif id == "morph" then
			local form = if math.floor((now - z.stateT0) / a.every) % 2 == 0 then "heavy" else "swift"
			if ex.form ~= form then
				ex.form = form
				z.model:SetAttribute("Morph", form)
			end
			speed *= a[form].speed
		elseif id == "ambush" and near and near.look then
			local to = z.root.Position - near.root.Position
			if to.Magnitude > 1 and near.look:Dot(to.Unit) < 0 then
				speed *= a.speed
			end
		elseif id == "trail" and z.state == "Chase" and now >= (ex.trailT or 0) then
			ex.trailT = now + a.cd
			Specials.hazard(ground(z.root.Position), a.radius, a.dps, a.seconds, glow(z))
		end
	end
	ex.speedMult, ex.cdMult = speed, cd
	if not near or not (ctx.sees or z.state == "Chase") then
		land(z)
		return false
	end
	local flies = Ecosystem.has(list, "fly")
	-- actives: one at a time, in config order
	if ctx.sees and now >= (ex.nextAb or 0) then
		for _, id in list do
			local act = ACT[id]
			local key = "ab_" .. id
			if act and now >= (ex[key] or 0) and act(z, near, A[id]) then
				ex[key] = now + A[id].cd * cd
				ex.nextAb = now + A.gap
				if flies then
					z.busyUntil = now -- fliers strike on the wing
				end
				return not flies
			end
		end
	end
	if flies then
		local a = A.fly
		local body: BasePart = if near.vehicle then near.vehicle.chassis else near.root
		local ready = now >= z.attackReadyT
		local floor = ground(z.root.Position).Y
		-- dive when ready to strike, otherwise circle above the prey
		local goal = if ready or near.airborne
			then body.Position + Vector3.new(0, 1.5, 0)
			else body.Position + Vector3.new(
				math.cos(now + z.id) * 14,
				a.height,
				math.sin(now + z.id) * 14
			)
		-- E26: the ceiling counts from a sky region's ground
		local top = a.ceiling + MapData.altitudeAt(z.root.Position.X, z.root.Position.Z)
		goal = Vector3.new(goal.X, math.clamp(goal.Y, math.min(floor + 3 * z.cfg.scale, top), top), goal.Z)
		svc.zombies.setState(z, "Chase")
		flyTo(z, goal, z.cfg.speed * speed * (if near.airborne then a.chase else a.cruise))
		if ready and near.dist <= a.reach then
			svc.attack(z, near, now)
		end
		return true
	end
	if Ecosystem.has(list, "kite") and near.dist < A.kite.keep * 0.65 and near.dist > 6 and ctx.sees then
		-- keeps its distance: backs off from whoever comes close, bites only when cornered
		local away = flatDir(near.root.Position, z.root.Position, Vector3.zAxis)
		z.hum.WalkSpeed = z.cfg.speed * speed
		z.hum:MoveTo(z.root.Position + away * 14)
		return true
	end
	return false
end

-- Damage the creature takes (before plates). Called for every hit by ZombieService.
function X.modify(z: any, amount: number, info: any): number
	local cfg, ex = z.cfg, z.extra
	local now = os.clock()
	ex.hurtT = now
	if not eco or (info and (info.weapon == "admin" or info.weapon == "self")) then
		return amount
	end
	local kind = Ecosystem.damageType(info, eco.damageTypes)
	amount *= Ecosystem.affinity(cfg, kind, eco.affinity)
	if z.model:GetAttribute("Exposed") then
		amount *= eco.exposed
	end
	if z.model:GetAttribute("Cocoon") then
		return amount * eco.cocoonTaken
	end
	if z.model:GetAttribute("Burrowed") or z.model:GetAttribute("Airborne") then
		return amount * eco.burrowedTaken
	end
	for _, id in cfg.abilities or {} do
		local a = eco.abilities[id]
		if id == "shield" and info and info.pos and (kind == "bullet" or kind == "melee") then
			local to = (info.pos - z.root.Position) * FLAT
			if
				to.Magnitude > 1
				and to.Unit:Dot(z.root.CFrame.LookVector) > a.arc
				and not info.plateBreaker
			then
				amount *= 1 - a.block
			end
		elseif id == "morph" and ex.form then
			amount *= a[ex.form].taken
		elseif id == "adapt" and info and info.weapon then
			if ex.adaptId ~= info.weapon or now - (ex.adaptT or 0) > a.forget then
				ex.adaptId, ex.adaptN = info.weapon, 0
				z.model:SetAttribute("Adapted", nil)
			end
			ex.adaptT = now
			ex.adaptN += 1
			if ex.adaptN > a.hits then
				amount *= a.resist
				z.model:SetAttribute("Adapted", true)
			end
		end
	end
	return amount
end

function X.onHit(z: any, player: Player)
	if z.cfg.onHit and z.cfg.tier ~= "normal" then
		X.status(player, z.cfg.onHit)
	end
end

function X.onDeath(z: any, info: any)
	land(z)
	local list = z.cfg.abilities
	if list and Ecosystem.has(list, "split") and not z.extra.mini and not (info and info.fused) then
		local pos, s = z.root.Position, eco.abilities.split
		for i = 1, s.count do
			local kid = svc.zombies.spawn(z.type, pos + Vector3.new(i == 1 and -3 or 3, 0, 0), {
				exact = true,
				trial = z.extra.trial,
				hpMult = s.share,
				sizeMult = s.size,
				rewardMult = s.share,
			})
			if kid then
				kid.extra.mini = true
				kid.noisePos, kid.noiseT = pos, os.clock()
			end
		end
	end
end

return X
