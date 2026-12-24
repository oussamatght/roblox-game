--!strict
-- Procedural infected animation (Motor6D.Transform) on the client, only for zombies near the camera.
-- Server only moves the rig; this keeps server cost flat. Also draws Mimic "survivor" cries as map pings.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Profile = require(ReplicatedStorage.Shared.Util.Profile)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Loc = require(ReplicatedStorage.Shared.Localization)
local Config = require(ReplicatedStorage.Shared.Config)

local Pose = require(ReplicatedStorage.Shared.Logic.CreaturePose)
local Motion = require(ReplicatedStorage.Shared.Logic.BossMotion)
local Limbs = require(ReplicatedStorage.Shared.Logic.Limbs)
local AnimLod = require(ReplicatedStorage.Shared.Logic.AnimLod)

local A = {}
A.Deps = { "AudioController", "CameraController", "BossFXController", "LimbController" }
local audio: any
local camera: any
local bossFx: any
local limbs: any -- E57 LimbController

type Rig = {
	model: Model,
	root: BasePart,
	rootJoint: Motor6D,
	neck: Motor6D,
	rs: Motor6D,
	ls: Motor6D,
	rh: Motor6D,
	lh: Motor6D,
	phase: number,
	veins: BasePart?,
	scale: number,
	lastAttack: number,
	lodDt: number, -- Phase E12: time since this rig was last posed
	lodSlot: number, -- spreads skipped frames across rigs
	seen: boolean, -- E60: was it in the picture the last time?
	shadows: { BasePart }?, -- E60: its parts that cast one
	shaded: boolean,
	gait: string, -- Phase E20: Logic/CreaturePose style of this kind
	wingL: Motor6D?,
	wingR: Motor6D?,
	deathStyle: string?,
	deadT: number,
	lift: number, -- smoothed body offset (burrowed / airborne)
	-- E47 smoothing and reactions
	seed: number,
	swing: number,
	arm: number,
	turn: number,
	lookYaw: number,
	lookPitch: number,
	facing: Vector3,
	hitT: number,
	hitSide: number,
	health: number,
	mode: string, -- state + warning of the last pose; a change cross-fades instead of snapping
	fade: number,
	fadeTime: number,
	low: string?, -- E58: "crawl" or "lie" while its body is on the ground
	from: Pose.Pose?,
	last: Pose.Pose?,
	-- E55: bosses and mini bosses move by Logic/BossMotion
	kit: Motion.Kit?,
	bornT: number,
	attacks: number,
	tele: string?,
	teleT: number,
	strike: string?,
	strikeT: number,
	stage: number,
	stageT: number,
	exposed: boolean,
	exposedT: number,
	step: number,
	-- E57: knees and elbows (nil = this body has no limb meshes)
	bends: any?,
	run: number,
	move: Vector3,
}
local rigs: { [Model]: Rig } = {}
local close: { [Model]: Rig } = {} -- the bodies worth a look every frame
local LOD = Config.get("Perf").animLod -- Phase E12: replaces the fixed 90-stud ANIM_RANGE
local MOVE = Config.get("Balance").zombieMotion -- E47
local BOSS = Config.get("BossMotion") -- E55
local LIMBS = Config.get("Limbs") -- E57
local WOUNDS = Config.get("Wounds") -- E58
local skip: { Instance } = {} -- what the feet of a body never stand on: bodies
local frame = 0

local function register(m: Instance)
	if not m:IsA("Model") or rigs[m] then
		return
	end
	local torso = m:WaitForChild("Torso", 5) :: BasePart?
	local root = m.PrimaryPart or m:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not torso or not root then
		return
	end
	local function j(name: string, part: Instance): Motor6D
		return part:WaitForChild(name, 5) :: Motor6D
	end
	local cfg = Config.get("Zombies")[m.Name]
	local ok, rig = pcall(function(): Rig
		return {
			model = m,
			root = root,
			rootJoint = j("RootJoint", root),
			neck = j("Neck", torso),
			rs = j("Right Shoulder", torso),
			ls = j("Left Shoulder", torso),
			rh = j("Right Hip", torso),
			lh = j("Left Hip", torso),
			phase = math.random() * 6,
			veins = torso:FindFirstChild("Veins") :: BasePart?,
			scale = m:GetAttribute("Scale") or 1,
			lastAttack = 0,
			lodDt = 0,
			lodSlot = math.random(0, 9),
			seen = false,
			shadows = nil,
			shaded = true,
			gait = m:GetAttribute("Gait") or Pose.gait(cfg, m.Name), -- E51: armed people bring their own
			wingL = torso:FindFirstChild("WingL") :: Motor6D?,
			wingR = torso:FindFirstChild("WingR") :: Motor6D?,
			deathStyle = cfg and cfg.deathStyle,
			deadT = 0,
			lift = 0,
			seed = math.random(),
			swing = 0,
			arm = 0.85,
			turn = 0,
			lookYaw = 0,
			lookPitch = 0,
			facing = root.CFrame.LookVector,
			hitT = -10,
			hitSide = 0,
			health = m:GetAttribute("Health") or 1,
			mode = "",
			fade = 1,
			fadeTime = MOVE.blend,
			low = nil,
			from = nil,
			last = nil,
			kit = Motion.kit(BOSS, m.Name, cfg),
			-- the entrance only plays for a boss that has just been spawned, not for one that streams in later
			bornT = if m:GetAttribute("Boss") and m:GetAttribute("State") ~= "Chase"
				then os.clock()
				else -100,
			attacks = 0,
			tele = nil,
			teleT = -100,
			strike = nil,
			strikeT = -100,
			stage = m:GetAttribute("Phase") or 1,
			stageT = -100,
			exposed = false,
			exposedT = -100,
			step = 0,
			bends = limbs.attach(m, torso, m:GetAttribute("Scale") or 1),
			run = 0,
			move = Vector3.new(0, 0, -1),
		}
	end)
	if ok then
		if rig.bends then
			local held = m:FindFirstChild("HeldWeapon")
			local root0 = held and held:IsA("Model") and held.PrimaryPart
			rig.bends.grip = root0 and root0:FindFirstChild("Grip") :: Motor6D?
		end
		rigs[m], close[m] = rig, rig
	end
end

-- the heads of nearby players, refreshed once per frame: infected keep their eyes on the closest one
local prey: { Vector3 } = {}
local function refreshPrey()
	table.clear(prey)
	for _, p in Players:GetPlayers() do
		local head = p.Character and p.Character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			table.insert(prey, head.Position)
		end
	end
end

local function lookGoal(r: Rig): (number, number)
	local eyes = r.root.Position + Vector3.new(0, 1.5 * r.scale, 0)
	local best, bestD = nil :: Vector3?, MOVE.lookRange
	for _, pos in prey do
		local d = (pos - eyes).Magnitude
		if d < bestD then
			best, bestD = pos, d
		end
	end
	if not best then
		return 0, 0
	end
	local l = r.root.CFrame:VectorToObjectSpace(best - eyes)
	local yaw = math.atan2(-l.X, -l.Z)
	if math.abs(yaw) > MOVE.lookBehind then
		return 0, 0 -- behind it: no owl necks
	end
	return yaw, math.atan2(-l.Y, math.max(Vector2.new(l.X, l.Z).Magnitude, 0.1))
end

local function mix(a: Pose.Pose, b: Pose.Pose, k: number): Pose.Pose
	return {
		body = a.body:Lerp(b.body, k),
		lift = a.lift + (b.lift - a.lift) * k,
		rs = a.rs:Lerp(b.rs, k),
		ls = a.ls:Lerp(b.ls, k),
		rh = a.rh:Lerp(b.rh, k),
		lh = a.lh:Lerp(b.lh, k),
		neck = a.neck:Lerp(b.neck, k),
		wing = a.wing + (b.wing - a.wing) * k,
	}
end

-- a heavy boss puts its foot down: a deep thud, a ring of dust, and the ground shakes for players close by
local function footfall(r: Rig, swing: number)
	local s = BOSS.steps
	local cam = Workspace.CurrentCamera
	if r.scale < s.minScale or swing < 0.3 or not cam then
		return
	end
	local d = (cam.CFrame.Position - r.root.Position).Magnitude
	local near = 1 - d / s.range
	if near <= 0 then
		return
	end
	local size = r.scale / s.minScale
	camera.addShake(s.shake * size * near * near)
	audio.play(
		Config.get("Audio").footsteps[s.sound],
		r.root.Position,
		s.volume,
		s.pitch / math.sqrt(size),
		"zombie"
	)
	local cf = r.root.CFrame
	local side = if r.step % 2 == 0 then 0.6 else -0.6
	bossFx.dust(cf * Vector3.new(side * r.scale, -3 * r.scale, -r.scale), s.dust * r.scale)
end

local function bossPose(
	r: Rig,
	kit: Motion.Kit,
	state: string?,
	tele: string?,
	t: number
): (Pose.Pose, string)
	local m = r.model
	if tele ~= r.tele then
		if tele then
			r.teleT = t
		else
			r.strike, r.strikeT = r.tele, t
		end
		r.tele = tele
	end
	local stage = m:GetAttribute("Phase") or 1
	if stage ~= r.stage then
		if stage > r.stage then
			r.stageT = t
		end
		r.stage = stage
	end
	local exposed = m:GetAttribute("Exposed") == true
	if exposed and not r.exposed then
		r.exposedT = t
	end
	r.exposed = exposed
	local step = math.floor(r.phase / math.pi - 0.5)
	if step ~= r.step then
		r.step = step
		if state ~= "Dead" and not kit.style.hover then
			footfall(r, r.swing)
		end
	end
	return Motion.sample(kit, {
		t = t,
		phase = r.phase,
		swing = r.swing,
		seed = r.seed,
		state = state,
		telegraph = tele,
		teleT = t - r.teleT,
		strike = r.strike,
		strikeT = t - r.strikeT,
		attackT = t - r.lastAttack,
		attacks = r.attacks,
		bornT = t - r.bornT,
		phaseT = t - r.stageT,
		exposed = exposed,
		exposedT = t - r.exposedT,
		dead = r.deadT,
		enraged = m:GetAttribute("Enraged") == true,
		lookYaw = r.lookYaw,
		lookPitch = r.lookPitch,
		turn = r.turn,
		hit = math.clamp(1 - (t - r.hitT) / MOVE.hitTime, 0, 1),
		hitSide = r.hitSide,
	})
end

-- E57: the pose with knees and elbows; nil while the limbs of this body are stiff
local function bend(
	r: Rig,
	p: Pose.Pose,
	gait: string,
	state: string?,
	tele: string?,
	lunge: number,
	dt: number,
	d: number
): any?
	local b = r.bends
	if not b then
		return nil
	end
	if d > LIMBS.near or not limbs.update(b) then
		limbs.rest(b)
		return nil
	end
	if state ~= "Dead" then
		limbs.feel(b, r.root, dt, d, skip)
	end
	return Limbs.bend(LIMBS, p, {
		gait = gait,
		state = state,
		telegraph = tele,
		dragging = r.model:GetAttribute("Wound") ~= nil,
		phase = r.phase,
		swing = r.swing,
		run = r.run,
		seed = r.seed,
		hunt = math.clamp((r.arm - 0.85) / 0.65, 0, 1),
		lunge = lunge,
		dead = if r.low == "lie" then 9 else r.deadT,
		boss = r.kit ~= nil,
		stiffArms = b.stiffArms,
		move = r.move,
		groundR = b.groundR,
		groundL = b.groundL,
	}, b.right, b.left)
end

-- E58: a shot arm hangs, a pretender breathes a little and moves a finger now and then (look closely)
local function hurtPose(r: Rig, p: Pose.Pose, playing: boolean, t: number): Pose.Pose
	local m = r.model
	local right, left = m:GetAttribute("ArmR"), m:GetAttribute("ArmL")
	if not (right or left or playing) then
		return p
	end
	p = table.clone(p)
	if playing then
		local every, len = WOUNDS.fallen.twitch[1], WOUNDS.fallen.twitch[2]
		local at = (t + r.seed * 17) % (every * (0.7 + r.seed * 0.6))
		local jerk = if at < len then math.sin(at / len * math.pi * 3) * 0.16 else 0
		p.rs *= CFrame.Angles(0, 0, jerk)
		p.neck *= CFrame.Angles(0, jerk * 0.5, 0)
		p.lift += math.sin(t * 1.1 + r.seed * 6) * 0.012
		return p
	end
	local s = math.sin(r.phase + 0.6) * r.swing
	if right then
		p.rs = CFrame.Angles(0, 0, 0.12 + 0.3 * s) * CFrame.Angles(0.05 * math.sin(t * 2), 0, 0)
	end
	if left then
		p.ls = CFrame.Angles(0, 0, -0.12 + 0.3 * s) * CFrame.Angles(0.05 * math.sin(t * 2), 0, 0)
	end
	return p
end

local function pose(r: Rig, dt: number, t: number, d: number)
	local m = r.model
	local state = m:GetAttribute("State")
	local tele = m:GetAttribute("Telegraph")
	local v = r.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local speed = v.Magnitude
	-- E47: feet keep pace with the ground, and every change (speed, arms, turning, gaze) eases in
	local ease = 1 - math.exp(-dt * MOVE.ease)
	local kit = r.kit
	-- E58: without its legs it crawls; a pretender lies like a corpse
	local wound = m:GetAttribute("Wound")
	local gait = if wound == "crawl" then "crawl" else r.gait
	local playing = m:GetAttribute("Playing") == true
	if kit then
		-- E55: the legs of a boss that turns on the spot step round instead of sliding
		local pace = math.max(speed, math.abs(r.turn) * MOVE.turnStep * r.scale)
		r.phase += dt * Motion.cadence(kit, pace, r.scale)
		r.swing += (Pose.swing(pace, r.scale) - r.swing) * ease
	else
		local style = LIMBS.styles[gait]
		if style and r.bends and r.bends.ready and d <= LIMBS.near then
			-- E57: real legs take steps of their own length, along the way the body really goes (people side-step)
			r.run += (Limbs.run(LIMBS, speed, r.scale) - r.run) * ease
			local leg = r.bends.right
			local stride = Limbs.stride(style, r.run, leg.upper + leg.lower)
			r.phase += dt * Limbs.cadence(LIMBS, stride, speed, r.scale)
			if speed > 0.6 then
				r.move = r.move:Lerp(r.root.CFrame:VectorToObjectSpace(v).Unit, ease)
			end
		else
			r.phase += dt * Pose.cadence(gait, speed, r.scale)
		end
		r.swing += (Pose.swing(speed, r.scale) - r.swing) * ease
	end
	local swing = r.swing
	local face = r.root.CFrame.LookVector
	local spin = math.asin(math.clamp(r.facing:Cross(face).Y, -1, 1)) / math.max(dt, 1 / 240)
	r.facing = face
	r.turn += (math.clamp(spin / MOVE.turnFull, -1, 1) - r.turn) * ease
	local hunting = state == "Chase" or state == "Attack" or state == "Alert"
	local wantYaw, wantPitch = 0, 0
	if hunting then
		wantYaw, wantPitch = lookGoal(r)
	end
	r.lookYaw += (wantYaw - r.lookYaw) * ease
	r.lookPitch += (wantPitch - r.lookPitch) * ease
	local health = m:GetAttribute("Health") or 1
	if health < r.health - 0.001 then
		r.hitT, r.hitSide = t, math.random() * 2 - 1
	end
	r.health = health
	local armGoal = (state == "Chase" or state == "Attack" or state == "Alert") and 1.5 or 0.85
	r.arm += (armGoal - r.arm) * ease
	-- the strike: a fast swing that eases out
	local since = (t - r.lastAttack) / MOVE.lungeTime
	local lunge = if since < 1 then math.sin(math.pi * math.sqrt(math.max(since, 0))) else 0
	if state == "Dead" then
		r.deadT += dt
	else
		r.deadT = 0
	end
	local p: Pose.Pose
	local mode = tostring(state) .. "/" .. tostring(tele)
	-- E20 deaths of the world bosses (sink, burst, dissolve...) stay as they are
	if kit and not (state == "Dead" and r.deathStyle) then
		p, mode = bossPose(r, kit, state, tele, t)
	else
		p = Pose.sample({
			gait = gait,
			state = if playing then "Dead" else state,
			telegraph = tele,
			t = t,
			phase = r.phase,
			swing = swing,
			armRaise = r.arm,
			lunge = lunge,
			dead = if playing then 9 else r.deadT,
			deathStyle = r.deathStyle,
			enraged = m:GetAttribute("Enraged") == true,
			seed = r.seed,
			lookYaw = r.lookYaw,
			lookPitch = r.lookPitch,
			turn = r.turn,
			hit = math.clamp(1 - (t - r.hitT) / MOVE.hitTime, 0, 1),
			hitSide = r.hitSide,
		})
	end
	if not kit then
		p = hurtPose(r, p, playing, t)
	end
	local low = if playing then "lie" elseif wound == "crawl" then "crawl" else nil
	if mode ~= r.mode or low ~= r.low then
		-- going down takes a moment, getting up takes longer
		if low ~= r.low and r.last then
			r.fadeTime = if r.low == "lie" then WOUNDS.fallen.rise elseif low == "crawl" then 0.45 else 0.01
		elseif r.fade >= 1 then
			r.fadeTime = MOVE.blend
		end
		if low ~= r.low or r.fadeTime == MOVE.blend then
			r.from, r.fade = r.last, 0
		end
		r.mode, r.low = mode, low
	end
	r.fade = math.min(1, r.fade + dt / r.fadeTime)
	if r.from and r.fade < 1 and (kit or state ~= "Dead") then
		p = mix(r.from, p, r.fade * r.fade * (3 - 2 * r.fade))
	end
	r.last = p
	-- E57: the bent limbs go on top of the finished pose, so blending and boss clips stay as they were
	local strike = if kit then math.clamp(1 - (t - r.lastAttack) / 0.5, 0, 1) else lunge
	local bent = bend(r, p, gait, if playing then "Dead" else state, tele, strike, dt, d)
	if bent then
		p = bent.pose
		limbs.pose(r.bends, bent)
	end
	r.rs.Transform, r.ls.Transform = p.rs, p.ls
	r.rh.Transform, r.lh.Transform = p.rh, p.lh
	r.neck.Transform = p.neck
	if r.wingL and r.wingR then
		r.wingL.Transform = CFrame.Angles(0, 0, p.wing)
		r.wingR.Transform = CFrame.Angles(0, 0, -p.wing)
	end
	-- dug in: sink below the floor; airborne boss: climb out of sight
	local goal = if m:GetAttribute("Burrowed") then -7 elseif m:GetAttribute("Airborne") then 45 else 0
	r.lift += (goal - r.lift) * math.min(dt * (if goal == 0 then 14 else 5), 1)
	local body = CFrame.new(p.body.Position * r.scale + Vector3.new(0, 0, (p.lift + r.lift) * r.scale))
		* p.body.Rotation
	r.rootJoint.Transform = body
	if r.veins then
		local boost = m:GetAttribute("Coordinated") and 0.35 or 0
		r.veins.Transparency = math.clamp(0.8 - boost - 0.1 * math.sin(t * 3 + r.phase), 0.2, 1)
	end
end

-- E60: four times a second: how far does "every frame" reach, and who casts a shadow?
local cut = LOD.near
local packed = false
local looked = 0
local function lookRound(now: number, camPos: Vector3)
	if now - looked < LOD.tick then
		return
	end
	looked = now
	local list = {}
	table.clear(close)
	for model, r in rigs do
		if not model.Parent then
			rigs[model] = nil
			continue
		end
		local d = (r.root.Position - camPos).Magnitude
		if d < (LOD.far + LOD.margin) * (if r.kit then math.max(r.scale, 1) else 1) then
			close[model] = r
			table.insert(list, d)
		else
			r.lodDt = 0
		end
	end
	table.sort(list)
	cut = AnimLod.cut(list, LOD)
	packed = (list[LOD.crowd] or math.huge) < LOD.mid
	local reach = math.min(list[LOD.shadow.count] or math.huge, LOD.shadow.range)
	for model, r in close do
		local want = r.kit ~= nil or (r.root.Position - camPos).Magnitude <= reach
		if want ~= r.shaded then
			r.shaded = want
			local parts = r.shadows
			if not parts then
				parts = {}
				for _, d in model:GetDescendants() do
					if d:IsA("BasePart") and d.CastShadow and d.Transparency < 1 then
						table.insert(parts, d)
					end
				end
				r.shadows = parts
			end
			for _, p in parts :: { BasePart } do
				p.CastShadow = want
			end
		end
	end
end

function A:Init(all)
	audio, camera, bossFx = all.AudioController, all.CameraController, all.BossFXController
	limbs = all.LimbController
end

function A:Start()
	for _, tag in { "Zombie", "Human", "Walker" } do
		for _, m in CollectionService:GetTagged(tag) do
			task.spawn(register, m)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(m)
			task.spawn(register, m)
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(m)
			rigs[m :: Model], close[m :: Model] = nil, nil
		end)
	end
	RunService.RenderStepped:Connect(Profile.wrap("C/ZombieAnim", function(dt)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local t = os.clock()
		local camPos = cam.CFrame.Position
		frame += 1
		refreshPrey()
		limbs.frame()
		table.clear(skip)
		for _, name in { "Zombies", "Humans", "Allies" } do
			table.insert(skip, Workspace:FindFirstChild(name))
		end
		for _, plr in Players:GetPlayers() do
			table.insert(skip, plr.Character)
		end
		lookRound(t, camPos)
		local view = cam.ViewportSize
		local half = AnimLod.half(cam.FieldOfView, view.X / math.max(view.Y, 1))
		local look = cam.CFrame.LookVector
		for model, r in close do
			if not model.Parent then
				rigs[model], close[model] = nil, nil
				continue
			end
			-- Phase E12 LOD: farther zombies are posed less often with the accumulated dt (same motion speed)
			r.lodDt += dt
			if
				r.deadT > LIMBS.still
				and not r.kit
				and not r.deathStyle
				and model:GetAttribute("State") == "Dead"
			then
				continue -- E57: it has fallen and lies still
			end
			-- E55: a boss four times the size is still seen in motion four times as far away
			local to = r.root.Position - camPos
			local d = to.Magnitude / (if r.kit then math.max(r.scale, 1) else 1)
			local seen = AnimLod.seen(look, to, half, LOD.size * math.max(r.scale, 1))
			local every = AnimLod.every(LOD, d, if r.kit then LOD.near else cut, seen, r.kit ~= nil, packed)
			-- it comes into the picture: catch up at once
			local due = (frame + r.lodSlot) % math.max(every, 1) == 0 or (seen and not r.seen)
			r.seen = seen
			if every > 0 and due and not model:GetAttribute("Asleep") then
				pose(r, r.lodDt, t, d)
				r.lodDt = 0
			elseif every == 0 then
				r.lodDt = 0
			end
		end
	end))
	-- attack lunge: remember when the server stamped an attack
	local function watch(m: Instance)
		m:GetAttributeChangedSignal("Attacking"):Connect(function()
			local r = rigs[m :: Model]
			if r then
				r.lastAttack = os.clock()
				r.attacks += 1
				local typeId = m:GetAttribute("ZombieType")
				local set = type(typeId) == "string" and Config.get("Audio").zombies[typeId]
				if set then
					audio.play(set.attack, r.root.Position, 0.75, nil, "zombie")
				end
			end
		end)
		m:GetAttributeChangedSignal("State"):Connect(function()
			local state = m:GetAttribute("State")
			local r = rigs[m :: Model]
			if not r then
				return
			end
			local typeId = m:GetAttribute("ZombieType")
			local set = type(typeId) == "string" and Config.get("Audio").zombies[typeId]
			if set and (state == "Alert" or state == "Chase" or state == "Dead") then
				local key = state == "Dead" and "death" or (state == "Alert" and "alert" or "idle")
				audio.play(set[key], r.root.Position, 0.7, nil, "zombie")
			end
		end)
	end
	for _, tag in { "Zombie", "Human" } do
		for _, m in CollectionService:GetTagged(tag) do
			watch(m)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(watch)
	end

	Net.on("MimicCry", function(pos: Vector3)
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.Transparency, part.Size =
			true, false, false, 1, Vector3.one
		part.Position = pos + Vector3.new(0, 4, 0)
		part.Parent = Workspace
		local gui = Instance.new("BillboardGui")
		gui.Size, gui.AlwaysOnTop, gui.MaxDistance = UDim2.fromOffset(180, 30), true, 120
		local l = Instance.new("TextLabel")
		l.Size, l.BackgroundTransparency, l.TextColor3, l.TextScaled =
			UDim2.fromScale(1, 1), 1, Color3.fromRGB(120, 220, 120), true
		l.Font, l.Text = Enum.Font.SourceSansBold, "🆘 " .. Loc.t("mimic.cry")
		l.Parent = gui
		gui.Parent = part
		task.delay(8, function()
			part:Destroy()
		end)
	end)
end

return A
