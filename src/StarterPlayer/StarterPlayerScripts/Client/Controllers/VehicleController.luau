--!strict
-- Local crew experience. Driver: arcade raycast-suspension physics on the network-owned chassis (forces only; the
-- server validates speed). Gunner: turret sight camera + aim/fire intents. Everyone: chase camera, seat cycling,
-- exit, lights, horn, shell select, vehicle HUD (speed, fuel, hull, components, ammo, role).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local MapData = require(Shared.Logic.MapData)
local DriveHold = require(Shared.Logic.DriveHold)
local Handling = require(Shared.Logic.Handling)
local Loc = require(Shared.Localization)
local Rtl = require(Shared.UI.Rtl)
local Net = require(Shared.Net.Client)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)

local VC = {}
VC.Deps = { "CameraController", "InputController" }
local camera, input: any

local SUSPENSION_REST = 0.45 -- studs of compression at rest
local TIP_SHARE = 2
local DAMPING_RATIO = 0.55
local UPRIGHT_SECONDS = 2.5
local HELI_LIFT_MARGIN = 2.2 -- lift force headroom over weight at full rotor RPM
local AUTOLAND_SPEED = 6
local ASSIST = {
	-- E22 "mouse": the plane flies where the camera looks (banks into the turn by itself), W / S = throttle
	mouse = { speed = 1, response = 2.4, hold = true, levelRate = 0.8, mouse = true },
	beginner = { speed = 0.75, response = 3, hold = true, levelRate = 1 },
	normal = { speed = 1, response = 2.4, hold = true, levelRate = 0.8 },
	expert = { speed = 1, response = 1, hold = false, levelRate = 0.5 },
}

local model: Model? = nil
local chassis: BasePart? = nil
local cfg: any = nil
local role: string? = nil
local state: any = nil
local rig: { forces: { VectorForce }, atts: { Attachment }, drive: VectorForce, att0: Attachment }? = nil
local heli: { lv: LinearVelocity, ao: AlignOrientation, att: Attachment, heading: number, vel: Vector3, landing: boolean }? =
	nil
local plane: {
	lv: LinearVelocity,
	ao: AlignOrientation,
	att: Attachment,
	spd: number,
	throttle: number,
	heading: number,
	pitch: number,
	roll: number,
	sink: number,
	onGround: boolean,
	stalled: boolean,
	gearDown: boolean,
}? =
	nil
local planeRay = RaycastParams.new()
local heliUp, heliDown = false, false
local controls: any = nil
local flipT = 0
local sendT = 0
local panel: Frame? = nil
local lines: { [string]: TextLabel } = {}

function VC:Init(all)
	camera, input = all.CameraController, all.InputController
end

local function moveVector(): Vector3
	-- Phase E14: keyboard and gamepad come from the camera controller (it owns the left stick); the default
	-- ControlModule is only the touch fallback (mobile thumbstick). In Studio a test can drive through the
	-- "TestDrive" Vector3 attribute on the local player (Studio only, ignored on live servers).
	if RunService:IsStudio() then
		local t = Players.LocalPlayer:GetAttribute("TestDrive")
		if typeof(t) == "Vector3" then
			return t
		end
	end
	local own = camera.moveIntent()
	if own.Magnitude > 0.05 then
		return own
	end
	-- Phase E15b: the default control module only knows W A S D; with other walk keys (AZERTY) its keyboard
	-- vector would steer from the wrong keys, so it is only used for touch (virtual stick)
	-- E47: touch only for everyone; on a PC the module could still report a key that was held when the player sat down
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch or camera.uiOpen() then
		return own
	end
	if not controls then
		local ok, pm = pcall(function()
			return require(
				(Players.LocalPlayer :: any).PlayerScripts:WaitForChild("PlayerModule") :: ModuleScript
			)
		end)
		if ok and pm then
			controls = (pm :: any):GetControls()
		end
	end
	return controls and controls:GetMoveVector() or Vector3.zero
end

-- collective (helicopter) / throttle (plane): Space/RB up, Ctrl/LB down; in Studio the TestDrive attribute's Y
-- drives it too (E14b, so aircraft can be flown by an automated test)
local function liftInput(): number
	local v = (heliUp and 1 or 0) - (heliDown and 1 or 0)
	if v == 0 and RunService:IsStudio() then
		local t = Players.LocalPlayer:GetAttribute("TestDrive")
		if typeof(t) == "Vector3" and t.Y ~= 0 then
			v = math.sign(t.Y)
		end
	end
	return v
end

local function findVehicle(uid: number): Model?
	local f = Workspace:FindFirstChild("Vehicles")
	for _, m in f and f:GetChildren() or {} do
		if m:GetAttribute("VehicleUid") == uid then
			return m :: Model
		end
	end
	return nil
end

-- E52: the solid feet a parked vehicle rests on (E47) dug into every bump while driving. The driver's machine moves the
-- vehicle, so it lets them pass through the ground as long as the suspension carries the weight.
local lifted: { BasePart } = {}
local function liftSkids(ch: BasePart?)
	for _, s in lifted do
		s.CanCollide = true
	end
	table.clear(lifted)
	for _, s in ch and (ch.Parent :: Instance):GetDescendants() or {} do
		if s:IsA("BasePart") and s.Name == "RestSkid" and s.CanCollide then
			s.CanCollide = false
			table.insert(lifted, s)
		end
	end
end

local function teardownRig()
	liftSkids(nil)
	if plane then
		plane.lv:Destroy()
		plane.ao:Destroy()
		plane.att:Destroy()
		plane = nil
	end
	if heli then
		heli.lv:Destroy()
		heli.ao:Destroy()
		heli.att:Destroy()
		heli = nil
	end
	if rig then
		for _, f in rig.forces do
			f:Destroy()
		end
		for _, a in rig.atts do
			a:Destroy()
		end
		rig.drive:Destroy()
		rig.att0:Destroy()
		rig = nil
	end
end

local function buildHeliRig(ch: BasePart)
	teardownRig()
	local att = Instance.new("Attachment")
	att.Name = "Flight"
	att.Parent = ch
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0, lv.RelativeTo, lv.VelocityConstraintMode, lv.MaxForce =
		att, Enum.ActuatorRelativeTo.World, Enum.VelocityConstraintMode.Vector, 0
	lv.Parent = ch
	local ao = Instance.new("AlignOrientation")
	ao.Mode, ao.Attachment0, ao.Responsiveness, ao.MaxTorque, ao.RigidityEnabled =
		Enum.OrientationAlignmentMode.OneAttachment, att, 12, 0, false
	ao.Parent = ch
	local _, y = ch.CFrame:ToEulerAnglesYXZ()
	heli = { lv = lv, ao = ao, att = att, heading = y, vel = Vector3.zero, landing = false }
end

-- E52: eased driver inputs and what the body feels (Config/Vehicles.handling)
local feel = { throttle = 0, steer = 0, push = 0, side = 0, vel = Vector3.zero, air = 0, fall = 0 }
local function resetFeel()
	feel.throttle, feel.steer, feel.push, feel.side, feel.air, feel.fall = 0, 0, 0, 0, 0, 0
	feel.vel = Vector3.zero
end

local function heliPhysics(dt: number)
	local ch, c, h, m = chassis, cfg, heli, model
	if not ch or not c or not h or not m then
		return
	end
	local rpm = m:GetAttribute("RotorRPM") or 0
	local mass = ch.AssemblyMass
	local a = ASSIST[Players.LocalPlayer:GetAttribute("Setting_flightAssist") or "normal"] or ASSIST.normal
	local mv = moveVector()
	local hd = Config.get("Vehicles").handling
	feel.throttle = Handling.ease(feel.throttle, -mv.Z, hd.stick[1], hd.stick[2], dt)
	feel.steer = Handling.ease(feel.steer, mv.X, hd.stick[1], hd.stick[2], dt)
	local fwdIn, sideIn = feel.throttle, feel.steer
	local coll = liftInput()
	if coll ~= 0 then
		h.landing = false
	end
	-- heading follows the look direction (mouse / right stick / touch drag); expert turns slower and keeps momentum
	local want = camera.yaw()
	-- E47: skids on the ground and no climb input = the helicopter stays exactly where it is (it used to turn toward
	-- the camera and slide on the pad as soon as the rotor had power)
	planeRay.FilterType = Enum.RaycastFilterType.Exclude
	planeRay.FilterDescendantsInstances = { m, Players.LocalPlayer.Character :: Instance }
	local rest = c.size[2] * 0.25 + Config.get("Vehicles").air.groundGap
	if coll <= 0 and Workspace:Raycast(ch.Position, Vector3.new(0, -rest, 0), planeRay) then
		local _, y = ch.CFrame:ToEulerAnglesYXZ()
		h.heading, h.vel, h.landing = y, Vector3.zero, false
		h.lv.VectorVelocity = Vector3.zero
		h.lv.MaxForce = mass * Workspace.Gravity * 0.5 -- holds it still, too weak to lift
		h.ao.MaxTorque = 0
		return
	end
	local before = h.heading
	h.heading += ((want - h.heading + math.pi) % (2 * math.pi) - math.pi) * math.min(
		1,
		c.turn * dt * (a.hold and 1.5 or 0.8)
	)
	if m:GetAttribute("TailRotorBroken") then
		h.heading += Config.get("Vehicles").air.tailSpin * dt
	end
	local headingCF = CFrame.Angles(0, h.heading, 0)
	local maxS = c.maxSpeed * a.speed * math.clamp(rpm, 0, 1)
	local target = headingCF:VectorToWorldSpace(Vector3.new(sideIn, 0, -fwdIn)) * maxS
	local vy = coll * c.climb
	if coll == 0 and not a.hold then
		vy = -3 -- expert: no altitude hold, gentle sink
	end
	if h.landing then
		target = Vector3.zero
		vy = -AUTOLAND_SPEED
	end
	-- E52: near the ground it slows its fall by itself, so setting it down is not a crash
	local below = Workspace:Raycast(ch.Position, Vector3.new(0, -60, 0), planeRay)
	if below and vy < 0 then
		vy = Handling.sink(hd, vy, math.max(below.Distance - rest, 0))
	end
	if rpm < 0.65 then
		vy = math.min(vy, -10 * (1 - rpm)) -- autorotation
	end
	if ch.Position.Y > c.ceiling + MapData.airBase(ch.Position.X, ch.Position.Z) then -- E26: sky island airspace
		vy = math.min(vy, -4)
	end
	h.vel = h.vel:Lerp(target + Vector3.new(0, vy, 0), math.min(1, a.response * dt))
	if below and coll <= 0 and rpm >= 0.65 then -- the brake may not lag behind the ground
		local least = Handling.sink(hd, -math.huge, math.max(below.Distance - rest, 0))
		h.vel = Vector3.new(h.vel.X, math.max(h.vel.Y, least), h.vel.Z)
	end
	h.lv.VectorVelocity = h.vel
	h.lv.MaxForce = mass * Workspace.Gravity * HELI_LIFT_MARGIN * rpm
	local pitch = -fwdIn * math.rad(c.tilt)
	-- banks into a turn, and is never quite still in the air
	local turning = Handling.wrap(h.heading - before) / math.max(dt, 1 / 240)
	feel.side += (math.clamp(turning * hd.bank, -0.6, 0.6) - feel.side) * (1 - math.exp(-4 * dt))
	local flying = math.clamp(ch.AssemblyLinearVelocity.Magnitude / c.maxSpeed, 0, 1)
	local t = os.clock()
	pitch += math.sin(t * 1.1) * hd.sway
	local roll = -sideIn * math.rad(c.tilt) + feel.side * flying + math.sin(t * 0.8 + 1) * hd.sway
	h.ao.CFrame = headingCF * CFrame.Angles(pitch, 0, roll)
	h.ao.MaxTorque = mass * 400 * math.max(rpm, 0.05)
	h.ao.Responsiveness = 8 + 8 * a.levelRate
	sendT += dt
	if sendT > 0.1 then
		sendT = 0
		Net.fire("VehicleDrive", math.clamp(fwdIn, -1, 1), math.clamp(sideIn, -1, 1))
	end
end

local function buildPlaneRig(ch: BasePart)
	teardownRig()
	local att = Instance.new("Attachment")
	att.Name = "Flight"
	att.Parent = ch
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0, lv.RelativeTo, lv.VelocityConstraintMode, lv.MaxForce =
		att, Enum.ActuatorRelativeTo.World, Enum.VelocityConstraintMode.Vector, 0
	lv.Parent = ch
	local ao = Instance.new("AlignOrientation")
	ao.Mode, ao.Attachment0, ao.Responsiveness, ao.MaxTorque, ao.RigidityEnabled =
		Enum.OrientationAlignmentMode.OneAttachment, att, 18, 0, false
	ao.Parent = ch
	planeRay.FilterType = Enum.RaycastFilterType.Exclude
	planeRay.FilterDescendantsInstances = { model :: Instance, Players.LocalPlayer.Character :: Instance }
	local _, y = ch.CFrame:ToEulerAnglesYXZ()
	local fwd = ch.AssemblyLinearVelocity:Dot(ch.CFrame.LookVector)
	plane = {
		lv = lv,
		ao = ao,
		att = att,
		spd = math.max(0, fwd),
		throttle = 0,
		heading = y,
		pitch = 0,
		roll = 0,
		sink = 0,
		onGround = true,
		stalled = false,
		gearDown = true,
	}
end

-- Fixed-wing flight model (arcade, airspeed based). The pilot's client owns the chassis; the server only validates
-- speed / ceiling / crash damage. Inputs: stick (move vector) = pitch/roll, Space/R1 and Ctrl/L1 = throttle up/down,
-- G / R3 = landing gear. Control authority scales with airspeed; below `stall` the wing stops lifting and the nose drops.
local function planePhysics(dt: number)
	local ch, c, p, m = chassis, cfg, plane, model
	if not ch or not c or not p or not m then
		return
	end
	local air = Config.get("Vehicles").air
	local g = Workspace.Gravity
	local mass = ch.AssemblyMass
	local a = ASSIST[Players.LocalPlayer:GetAttribute("Setting_flightAssist") or "mouse"] or ASSIST.mouse
	local mv = moveVector()
	local pitchIn, rollIn = mv.Z, mv.X -- stick back (S) = nose up, stick right (D) = bank right
	local power = (m:GetAttribute("RotorRPM") or 0) -- engine power the server says is available (fuel, damage, spool-up)
	p.gearDown = m:GetAttribute("GearDown") ~= false
	local throttleIn = liftInput()
	if a.mouse then
		-- mouse flight: W / S work the throttle; the nose follows the camera instead
		throttleIn = math.clamp(throttleIn - pitchIn, -1, 1)
		pitchIn = 0
	end
	p.throttle = math.clamp(p.throttle + throttleIn * (c.throttleRate or 0.5) * dt, 0, 1)
	-- ground contact: ray below the chassis, gear height above the belly
	local belly = c.size[2] * 0.25
	local hit = Workspace:Raycast(ch.Position, Vector3.new(0, -(belly + air.gearHeight + 4), 0), planeRay)
	local height = hit and (ch.Position.Y - hit.Position.Y - belly) or math.huge
	p.onGround = height < 1.2
	-- airspeed: thrust - drag - climb/dive energy exchange - gear drag; belly-sliding with the gear up burns speed fast
	local look = CFrame.Angles(0, p.heading, 0) * CFrame.Angles(p.pitch, 0, 0)
	local climb = look.LookVector.Y
	local drag = c.drag * p.spd * (p.gearDown and 1.35 or 1)
		+ (p.onGround and not p.gearDown and air.bellySlideDrag * p.spd or 0)
	if p.onGround then
		drag += 0.35 -- rolling resistance
		if p.throttle < 0.05 then
			drag += 3 -- idle brakes
		end
	end
	p.spd = math.max(0, p.spd + (c.thrust * p.throttle * power - drag - climb * g * 0.28) * dt)
	-- E22: never faster than the airframe limit (the server pulls back anything past maxSpeed × speedTolerance)
	p.spd = math.min(p.spd, c.maxSpeed * a.speed)
	-- mouse flight: where the camera looks, relative to the current heading / pitch
	local dh = (camera.yaw() - p.heading + math.pi) % (2 * math.pi) - math.pi
	local wantPitch = math.clamp(camera.pitch() + 0.12, -1, 1)
	local authority = math.clamp(p.spd / c.stall, 0, 1)
	local lift = math.clamp((p.spd / c.stall) ^ 2, 0, 1)
	p.stalled = not p.onGround and p.spd < c.stall * 0.92
	if p.onGround then
		p.sink = 0
		if p.spd < c.rotate then
			-- below rotation speed the nose wheel cannot leave the runway; steering is by nose wheel / rudder
			p.pitch += (0 - p.pitch) * math.min(1, 6 * dt)
			p.roll += (0 - p.roll) * math.min(1, 6 * dt)
		else
			if a.mouse then
				local step = c.pitchRate * 0.7 * dt
				p.pitch = math.clamp(p.pitch + math.clamp(wantPitch - p.pitch, -step, step), -0.05, 0.6)
			else
				p.pitch = math.clamp(p.pitch + pitchIn * c.pitchRate * 0.7 * dt, -0.05, 0.6)
			end
			p.roll += (0 - p.roll) * math.min(1, 3 * dt)
		end
		local steer = rollIn
		if a.mouse and rollIn == 0 then
			steer = -math.clamp(dh * 2, -1, 1) -- taxi towards the camera
		end
		p.heading -= steer * (c.yawRate * 3) * math.min(1, p.spd / 14) * dt
	else
		local wantRoll = -rollIn * 1.15
		if a.mouse then
			local step = c.pitchRate * authority * dt
			p.pitch = math.clamp(p.pitch + math.clamp(wantPitch - p.pitch, -step, step), -1.2, 1.2)
			if rollIn == 0 then
				wantRoll = math.clamp(dh * 2.5, -1.1, 1.1) -- bank into the turn towards the camera
			end
		else
			p.pitch = math.clamp(p.pitch + pitchIn * c.pitchRate * authority * dt, -1.2, 1.2)
		end
		p.roll += (wantRoll - p.roll) * math.min(1, c.rollRate * (0.5 + authority) * dt)
		if a.hold and pitchIn == 0 and not a.mouse then
			p.pitch += (0 - p.pitch) * math.min(1, a.levelRate * 0.5 * dt) * authority -- assisted pitch hold
		end
		if a.hold and rollIn == 0 and not a.mouse then
			p.roll += (0 - p.roll) * math.min(1, a.levelRate * 0.9 * dt)
		end
		p.heading += math.sin(p.roll) * c.yawRate * 2.2 * authority * dt -- banked turn
		if p.stalled then
			-- wing stalls: nose falls through, speed is regained in the dive
			p.pitch -= (1 - lift) * 0.9 * dt
			p.sink = math.min(p.sink + g * (1 - lift) * 0.5 * dt, air.stallSink)
		else
			p.sink = math.max(0, p.sink - 30 * dt)
		end
	end
	if ch.Position.Y > c.ceiling + MapData.airBase(ch.Position.X, ch.Position.Z) then
		p.pitch = math.min(p.pitch, -0.05)
		p.spd = math.max(0, p.spd - 12 * dt)
	end
	local orient = CFrame.Angles(0, p.heading, 0) * CFrame.Angles(p.pitch, 0, 0) * CFrame.Angles(0, 0, p.roll)
	local vel = orient.LookVector * p.spd + Vector3.new(0, -p.sink, 0)
	if p.onGround and vel.Y < 0 then
		vel = Vector3.new(vel.X, 0, vel.Z)
	end
	p.lv.VectorVelocity = vel
	p.lv.MaxForce = mass * g * 12
	p.ao.CFrame = orient
	p.ao.MaxTorque = mass * 900
	p.ao.Responsiveness = p.onGround and 30 or 16
	sendT += dt
	if sendT > 0.1 then
		sendT = 0
		Net.fire("VehicleDrive", math.clamp(p.throttle, -1, 1), math.clamp(rollIn, -1, 1))
	end
end

local function buildRig(ch: BasePart, c: any)
	teardownRig()
	local sx, sz = c.size[1], c.size[3]
	local corners = c.class == "bike"
			and {
				Vector3.new(0, 0, -sz * 0.38),
				Vector3.new(0, 0, sz * 0.38),
				Vector3.new(-0.6, 0, 0),
				Vector3.new(0.6, 0, 0),
			}
		or {
			Vector3.new(-sx * 0.4, 0, -sz * 0.4),
			Vector3.new(sx * 0.4, 0, -sz * 0.4),
			Vector3.new(-sx * 0.4, 0, sz * 0.4),
			Vector3.new(sx * 0.4, 0, sz * 0.4),
		}
	if c.class ~= "bike" and sz > Config.get("Vehicles").handling.longFrom then
		table.insert(corners, Vector3.new(-sx * 0.4, 0, 0))
		table.insert(corners, Vector3.new(sx * 0.4, 0, 0))
	end
	local r = { forces = {}, atts = {} } :: any
	for i, p in corners do
		local a = Instance.new("Attachment")
		a.Name, a.Position = "Susp" .. i, p
		a.Parent = ch
		local f = Instance.new("VectorForce")
		f.Attachment0, f.RelativeTo, f.ApplyAtCenterOfMass, f.Force =
			a, Enum.ActuatorRelativeTo.World, false, Vector3.zero
		f.Parent = ch
		table.insert(r.atts, a)
		table.insert(r.forces, f)
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "Drive"
	a0.Parent = ch
	local d = Instance.new("VectorForce")
	d.Attachment0, d.RelativeTo, d.ApplyAtCenterOfMass, d.Force =
		a0, Enum.ActuatorRelativeTo.World, true, Vector3.zero
	d.Parent = ch
	r.drive, r.att0 = d, a0
	rig = r
	liftSkids(ch)
end

local worstDt = 1 / 60
local function physics(dt: number)
	worstDt = DriveHold.frame(worstDt, dt)
	local ch, c, r = chassis, cfg, rig
	if not ch or not c or not r or not model then
		return
	end
	local mass = ch.AssemblyMass
	local g = Workspace.Gravity
	local k = mass * g / (#r.forces * SUSPENSION_REST)
	local damp = 2 * math.sqrt(k * mass / #r.forces) * DAMPING_RATIO
	local restLen = c.size[2] * 0.25 + c.ride
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances =
		{ model, Players.LocalPlayer.Character :: Instance, Workspace:FindFirstChild("Zombies") :: Instance }
	local h = Config.get("Vehicles").handling
	local up = ch.CFrame.UpVector
	local look, right = ch.CFrame.LookVector, ch.CFrame.RightVector
	local vel = ch.AssemblyLinearVelocity
	-- how hard the car speeds up, brakes and corners right now: the body leans with it
	local felt = (vel - feel.vel) / math.max(dt, 1 / 240)
	feel.vel = vel
	local smooth = 1 - math.exp(-6 * dt)
	feel.push += (math.clamp(felt:Dot(look) / h.leanAt, -1, 1) - feel.push) * smooth
	feel.side += (math.clamp(felt:Dot(right) / h.leanAt, -1, 1) - feel.side) * smooth
	local grounded = 0
	local push = Vector3.new(0, -mass * g, 0)
	for i, a in r.atts do
		local origin = a.WorldPosition
		local hit = Workspace:Raycast(origin, -up * (restLen + SUSPENSION_REST * 2), params)
		if hit then
			grounded += 1
			local compression = (restLen + SUSPENSION_REST) - hit.Distance
			local v = ch:GetVelocityAtPosition(origin):Dot(up)
			-- tipping moves less mass per corner than bouncing does: plan for the lighter case
			local share = mass / (#r.forces * TIP_SHARE)
			local at = a.Position
			local lean = Handling.lean(h, c.class, math.sign(at.X), math.sign(at.Z), feel.push, feel.side)
			local off = compression - SUSPENSION_REST - lean
			local f = DriveHold.spring(k, damp, k * SUSPENSION_REST, off, v, share, worstDt)
			r.forces[i].Force = up * f
			push += up * f
		else
			r.forces[i].Force = Vector3.zero
		end
	end
	local mv = moveVector()
	local tune = Config.get("Vehicles").drive
	local throttle, steer = DriveHold.input(-mv.Z, tune.inputDead), DriveHold.input(mv.X, tune.inputDead)
	if model:GetAttribute("NoFuel") then
		throttle = 0
	end
	local mobility = model:GetAttribute("Mobility") or 1
	local ease = h.steer[c.class] or h.steer.wheeled
	feel.throttle = Handling.ease(feel.throttle, throttle, h.throttle[1], h.throttle[2], dt)
	feel.steer = Handling.ease(feel.steer, steer, ease[1], ease[2], dt)
	throttle = DriveHold.input(feel.throttle, tune.inputDead)
	steer = feel.steer
	local fwd = vel:Dot(look)
	if grounded > 0 then
		if feel.air > 0.25 and feel.fall > 12 then
			camera.addShake(feel.fall * h.landShake)
		end
		feel.air, feel.fall = 0, 0
		local handbrake = input.isDown("Sprint") and c.class ~= "tracked"
		local target: number? = nil -- no throttle: coast, then hold still (Logic/DriveHold)
		if throttle ~= 0 and not handbrake then
			target = throttle * (throttle > 0 and c.maxSpeed or c.reverse) * mobility
		end
		local pull = if target then Handling.accel(h, c.accel, c.maxSpeed, throttle, fwd) else c.accel
		r.drive.Force =
			DriveHold.force(tune, mass, g, push, look, right, vel, target, pull, handbrake, worstDt)
		-- steering: tracked vehicles pivot in place, wheeled need rolling speed, nobody turns on a coin at full speed
		local yawRate = Handling.yawRate(h, c.class, c.turn, steer, fwd, handbrake) * math.max(mobility, 0.4)
		local av = ch.AssemblyAngularVelocity
		local calm = math.exp(-h.settle * dt)
		ch.AssemblyAngularVelocity =
			Vector3.new(av.X * calm, av.Y + (yawRate - av.Y) * (1 - math.exp(-9 * dt)), av.Z * calm)
		if c.class == "bike" then
			-- E52: the rider balances: the bike stands, and leans into bends instead of falling out of them
			local want = Handling.bikeLean(h, yawRate, fwd)
			local roll = math.asin(math.clamp(-right.Y, -1, 1)) -- + = right side down
			local turned = ch.AssemblyAngularVelocity
			-- a turn about the nose axis by the right-hand rule lowers the right side
			ch.AssemblyAngularVelocity = turned
				- look * turned:Dot(look)
				+ look * (want - roll) * h.bike.balance
		end
	else
		-- in the air: no engine, and the vehicle comes back level so it lands on its wheels
		r.drive.Force = Vector3.zero
		feel.air += dt
		feel.fall = math.max(feel.fall, -vel.Y)
		if up.Y > 0.3 then
			local tip = up:Cross(Vector3.yAxis) * h.airLevel
			local av = ch.AssemblyAngularVelocity
			local k = 1 - math.exp(-4 * dt)
			ch.AssemblyAngularVelocity =
				Vector3.new(av.X + (tip.X - av.X) * k, av.Y, av.Z + (tip.Z - av.Z) * k)
		end
	end
	-- flip recovery
	if up.Y < 0.3 then
		flipT += dt
		if flipT > UPRIGHT_SECONDS then
			flipT = 0
			local p = ch.Position
			local _, y = ch.CFrame:ToEulerAnglesYXZ()
			model:PivotTo(CFrame.new(p + Vector3.new(0, 4, 0)) * CFrame.Angles(0, y, 0))
		end
	else
		flipT = 0
	end
	sendT += dt
	if sendT > 0.1 then
		sendT = 0
		Net.fire("VehicleDrive", math.clamp(throttle, -1, 1), math.clamp(steer, -1, 1))
	end
end

-- E15b: nobody in the gunner seat -> the driver works the turret (the server checks the same rule)
local function soloGunner(): boolean
	local m = model
	if not m then
		return false
	end
	for _, s in m:GetChildren() do
		if s:IsA("Seat") and s:GetAttribute("Role") == "Gunner" and s.Occupant then
			return false
		end
	end
	return true
end

local function hullYaw(ch: BasePart): number
	local l = ch.CFrame.LookVector
	return math.atan2(-l.X, -l.Z)
end

-- E15b: behind and above the vehicle, looking down the road (Config/Vehicles.chaseCam), so the hull no longer fills
-- the screen and the crosshair sits on what the turret / nose gun will hit
-- E52: the camera comes back behind the vehicle, floats over bumps, and widens with speed
local view = { yaw = 0, looked = 0, y = 0, boom = 0, fov = 0 }
local function chaseCam(yaw: number, pitch: number, dt: number): (CFrame, number?)
	local ch, c = chassis :: BasePart, cfg
	local cc = Config.get("Vehicles").chaseCam
	local vel = ch.AssemblyLinearVelocity
	local fwd = vel:Dot(ch.CFrame.LookVector)
	local now = os.clock()
	if math.abs(Handling.wrap(yaw - view.yaw)) > 0.0015 then
		view.looked = now -- the player looks around
	end
	-- aircraft turn toward the camera and a turret aims with it: there the view stays where it is put
	if not c.air and c.class ~= "heli" and c.class ~= "plane" and not (c.turret and soloGunner()) then
		local turn = Handling.follow(cc, yaw, hullYaw(ch), now - view.looked, fwd, dt)
		if turn ~= 0 then
			camera.nudge(turn, 0)
			yaw += turn
		end
	end
	view.yaw = yaw
	local share = math.clamp(vel.Magnitude / c.maxSpeed, 0, 1)
	view.fov += (share * share * cc.speedFov - view.fov) * (1 - math.exp(-3 * dt))
	local y = ch.Position.Y
	view.y += (y - view.y) * (1 - math.exp(-cc.bump * dt))
	view.y = math.clamp(view.y, y - cc.bumpMax, y + cc.bumpMax)
	local dist = math.max(c.size[3] * (if c.air then cc.airDistMult else cc.distMult), cc.minDist)
		* (1 + share * cc.speedDist)
	local lift = math.max(c.size[2] * cc.liftMult, cc.liftMin)
	local focus = Vector3.new(ch.Position.X, view.y + c.size[2] * 0.5 + lift, ch.Position.Z)
	local rot = CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(math.clamp(pitch, math.rad(cc.pitchMin), math.rad(cc.pitchMax)), 0, 0)
	local back = rot:VectorToWorldSpace(Vector3.zAxis)
	local params = RaycastParams.new()
	params.FilterType, params.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
	params.FilterDescendantsInstances = {
		model :: Instance,
		Players.LocalPlayer.Character :: Instance,
		Workspace:FindFirstChild("Zombies") :: Instance,
	}
	local hit = Workspace:Raycast(focus, back * dist, params)
	view.boom = Handling.boom(view.boom, dist, if hit then math.max(hit.Distance - 0.8, 1) else nil, dt)
	local want = focus + back * view.boom
	return CFrame.lookAt(want, focus + rot.LookVector * cc.lookAhead), view.fov
end

-- E15b: the world point under the crosshair (screen centre), so guns hit what the player points at even though the
-- chase camera sits above and behind the barrel
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
-- E22: "<mag> / <reserve>", "Reloading" or "EMPTY" for a pilot / hull gun (server attributes on the model)
local function gunText(attr: string, w: any): string
	local m = model :: Model
	local n = m:GetAttribute(attr)
	local left = if type(n) == "number" then n else w.mag
	local reserve = m:GetAttribute(attr .. "Reserve")
	if left == -2 then
		return Loc.t("veh.emptyShort")
	elseif left < 0 then
		return Loc.t("veh.reloading")
	end
	return if type(reserve) == "number" then string.format("%d / %d", left, reserve) else tostring(left)
end

local function aimPoint(): Vector3
	-- Studio tests can point the crosshair with a "TestAim" Vector3 attribute (like TestDrive; ignored on live servers)
	if RunService:IsStudio() then
		local t = Players.LocalPlayer:GetAttribute("TestAim")
		if typeof(t) == "Vector3" then
			return t
		end
	end
	local cam = (Workspace.CurrentCamera :: Camera).CFrame
	aimParams.FilterDescendantsInstances = { model :: Instance, Players.LocalPlayer.Character :: Instance }
	local reach = Config.get("Vehicles").chaseCam.aimReach
	local hit = Workspace:Raycast(cam.Position, cam.LookVector * reach, aimParams)
	return if hit then hit.Position else cam.Position + cam.LookVector * reach
end

local function gunnerCam(yaw: number, pitch: number): CFrame
	local m = model :: Model
	local mant = m:FindFirstChild("Mantlet") :: BasePart?
	local base = mant and mant.Position + Vector3.new(0, 1.2, 0)
		or (chassis :: BasePart).Position + Vector3.new(0, cfg.size[2], 0)
	return CFrame.new(base) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
end

local function setLine(key: string, text: string, color: Color3?)
	local l = lines[key]
	if l then
		l.Text = text
		l.TextColor3 = color or Theme.text()
		if key == "help" then
			l.Visible = false
		elseif key == "ammo" or key == "flight" then
			l.Visible = text ~= ""
		elseif key ~= "exit" then
			l.Visible = true
		end
	end
end

local function renderHud()
	if not panel then
		return
	end
	(panel :: Frame).Visible = model ~= nil and state ~= nil
	if not state then
		return
	end
	setLine("title", Loc.t("veh." .. state.id) .. "  ·  " .. Loc.t("role." .. state.role), Theme.Color.Amber)
	setLine(
		"speed",
		string.format(
			"%s %d  ·  %s %d%%",
			Loc.t("veh.speed"),
			math.floor(state.speed),
			Loc.t("veh.fuel"),
			math.floor(state.fuel * 100)
		),
		state.fuel < 0.15 and Theme.Color.Red or nil
	)
	setLine(
		"hull",
		string.format("%s %d%%", Loc.t("veh.hull"), math.floor(state.hp * 100)),
		state.hp < 0.3 and Theme.Color.Red or nil
	)
	local comps = {}
	for name, f in state.comps do
		table.insert(
			comps,
			(f <= 0 and "✕ " or "") .. Loc.t("vcomp." .. name) .. " " .. math.floor(f * 100) .. "%"
		)
	end
	table.sort(comps)
	setLine("comps", table.concat(comps, "  "), nil)
	if state.shells or state.mag > 0 or state.reserve > 0 then
		local ammoText = string.format("%s %d / %d", Loc.t("veh.ammo"), state.mag, state.reserve)
		if state.shells then
			ammoText ..= "  ·  " .. Loc.t("vammo." .. state.shell)
		end
		if state.reloading then
			ammoText ..= string.format(
				"  ·  %s %d%%",
				Loc.t("veh.reloading"),
				math.floor(state.reloading * 100)
			)
		end
		setLine("ammo", ammoText, nil)
	else
		setLine("ammo", "", nil)
	end
	if plane and state.role == "Driver" and cfg then
		local alt = chassis and math.floor((chassis :: BasePart).Position.Y) or 0
		local text = string.format(
			"%s %d%%  ·  %s %d  ·  %s",
			Loc.t("veh.thr"),
			math.floor(plane.throttle * 100),
			Loc.t("veh.alt"),
			alt,
			Loc.t(plane.gearDown and "veh.gearDown" or "veh.gearUp")
		)
		if plane.stalled then
			text ..= "  ·  " .. Loc.t("veh.stall")
		end
		setLine("flight", text, plane.stalled and Theme.Color.Red or nil)
	else
		setLine("flight", "", nil)
	end
	-- E15b: pilot weapon ammo (server sets PilotGunMag / PilotRockets on the model; -1 = reloading)
	if
		cfg
		and cfg.hullGun
		and model
		and (state.role == "Gunner" or (state.role == "Driver" and soloGunner()))
	then
		setLine(
			"ammo",
			lines.ammo.Text
				.. "  ·  "
				.. Loc.t("veh.pilot.hull")
				.. " "
				.. gunText("PilotGunMag", cfg.hullGun),
			nil
		)
	end
	if state.role == "Driver" and cfg and (cfg.pilotGun or cfg.rockets) and model then
		local parts = {}
		for _, w in { { "gun", cfg.pilotGun, "PilotGunMag" }, { "rocket", cfg.rockets, "PilotRockets" } } do
			if w[2] then
				table.insert(parts, Loc.t("veh.pilot." .. w[1]) .. " " .. gunText(w[3], w[2]))
			end
		end
		setLine("ammo", table.concat(parts, "  ·  "), nil)
	end
	local helpKey = state.role == "Gunner" and "gunner" or state.role == "Winch" and "winch" or "crew"
	if state.role == "Driver" then
		helpKey = cfg and cfg.class == "plane" and "plane"
			or (cfg and cfg.class == "heli" and "pilot" or "driver")
		if cfg and (cfg.pilotGun or cfg.rockets) then
			helpKey ..= "Armed"
		elseif cfg and cfg.turret and soloGunner() then
			helpKey = "driverGun"
		end
	elseif state.role == "Passenger" and cfg and cfg.class == "heli" then
		helpKey = "heliPassenger"
	end
	setLine("help", Loc.t("veh.help." .. helpKey), Theme.Color.TextDim)
	-- E38: how to refill (R): ammo and fuel, at a service point or from your own supplies
	setLine(
		"service",
		Loc.t("veh.serviceHint", { key = input.label("Reload") }),
		if state.fuel < 0.25 then Theme.Color.Red else Theme.Color.TextDim
	)
	-- E15b: always tell an armed seat how to shoot (other help lines stay hidden to keep the panel small)
	local armed = helpKey == "gunner" or helpKey == "driverGun" or helpKey:sub(-5) == "Armed"
	if lines.help then
		lines.help.Visible = armed
	end
end

local function nextSeat()
	local m = model
	if not m then
		return
	end
	local mine = Players.LocalPlayer:GetAttribute("VehicleSeat") or 0
	local seats = {}
	for _, s in m:GetChildren() do
		if s:IsA("Seat") then
			table.insert(seats, s)
		end
	end
	table.sort(seats, function(a, b)
		return (a:GetAttribute("SeatIndex") :: number) < (b:GetAttribute("SeatIndex") :: number)
	end)
	for k = 1, #seats do
		local s = seats[(mine + k - 1) % #seats + 1]
		if not s.Occupant then
			Net.fire("VehicleSeat", s:GetAttribute("SeatIndex"))
			return
		end
	end
end

local function roleAction()
	if not state or not cfg then
		return
	end
	if (state.role == "Gunner" or (state.role == "Driver" and soloGunner())) and state.shells then
		local i = table.find(state.shells, state.shell) or 1
		Net.fire("VehicleShell", state.shells[i % #state.shells + 1])
	elseif state.role == "Winch" then
		Net.fire("HeliWinch")
	elseif state.role == "Driver" and cfg.sling then
		Net.fire("HeliSling")
	elseif state.role == "Passenger" and cfg.class == "heli" then
		Net.fire("HeliFastRope")
	end
end

local function bindCrewActions()
	ContextActionService:BindAction("EchoVehExit", function(_, st)
		if st == Enum.UserInputState.Begin then
			Net.fire("VehicleExit")
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
	ContextActionService:SetTitle("EchoVehExit", "⏏")
	ContextActionService:BindAction("EchoVehSeat", function(_, st)
		if st == Enum.UserInputState.Begin then
			nextSeat()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.C, Enum.KeyCode.DPadDown)
	ContextActionService:SetTitle("EchoVehSeat", "⇄")
	ContextActionService:BindAction("EchoVehMisc", function(_, st, inp)
		if st ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		if inp.KeyCode == Enum.KeyCode.L then
			Net.fire("VehicleToggle", "lights")
		elseif inp.KeyCode == Enum.KeyCode.H or inp.KeyCode == Enum.KeyCode.ButtonL3 then
			Net.fire("VehicleToggle", "horn")
		elseif inp.KeyCode == Enum.KeyCode.R and state and state.shells then
			roleAction()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.L, Enum.KeyCode.H, Enum.KeyCode.ButtonL3, Enum.KeyCode.R)
	ContextActionService:BindAction("EchoVehAction", function(_, st)
		if st == Enum.UserInputState.Begin then
			roleAction()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle("EchoVehAction", "✦")
end

local function bindHeliActions()
	local function flag(which: string)
		return function(_, st: Enum.UserInputState)
			local down = st == Enum.UserInputState.Begin or st == Enum.UserInputState.Change
			if which == "up" then
				heliUp = down
			else
				heliDown = down
			end
			return Enum.ContextActionResult.Sink
		end
	end
	-- high priority so Space does not make the seated pilot jump out
	ContextActionService:BindActionAtPriority(
		"EchoHeliUp",
		flag("up"),
		true,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.Space,
		Enum.KeyCode.ButtonR1
	)
	ContextActionService:BindActionAtPriority(
		"EchoHeliDown",
		flag("down"),
		true,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.LeftControl,
		Enum.KeyCode.ButtonL1
	)
	ContextActionService:SetTitle("EchoHeliUp", "▲")
	ContextActionService:SetTitle("EchoHeliDown", "▼")
	ContextActionService:BindAction("EchoHeliLand", function(_, st)
		if st ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Sink
		end
		if heli then
			heli.landing = not heli.landing
		elseif plane then
			Net.fire("VehicleToggle", "gear")
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.G, Enum.KeyCode.ButtonR3)
	ContextActionService:SetTitle("EchoHeliLand", "⤓")
end

local function unbindHeliActions()
	heliUp, heliDown = false, false
	ContextActionService:UnbindAction("EchoHeliUp")
	ContextActionService:UnbindAction("EchoHeliDown")
	ContextActionService:UnbindAction("EchoHeliLand")
end

local function unbindCrewActions()
	unbindHeliActions()
	ContextActionService:UnbindAction("EchoVehAction")
	ContextActionService:UnbindAction("EchoVehExit")
	ContextActionService:UnbindAction("EchoVehSeat")
	ContextActionService:UnbindAction("EchoVehMisc")
end

local retryPending = false
local function refresh()
	local me = Players.LocalPlayer
	local uid = me:GetAttribute("VehicleId")
	local newRole = me:GetAttribute("VehicleRole")
	if not uid then
		if model then
			teardownRig()
			unbindCrewActions()
			camera.setProvider(nil)
			model, chassis, cfg, role, state = nil, nil, nil, nil, nil
			renderHud()
		end
		return
	end
	local m = findVehicle(uid)
	if not m or not m.PrimaryPart then
		-- E22: the seat attribute can arrive before the vehicle model has streamed in (vehicles spawned far away,
		-- e.g. planes on the runway); without this retry no flight / drive rig was ever built and the plane sat still
		if not retryPending then
			retryPending = true
			task.delay(0.25, function()
				retryPending = false
				refresh()
			end)
		end
		return
	end
	local first = model == nil
	model = m
	chassis = m.PrimaryPart
	cfg = Config.get("Vehicles").vehicles[m:GetAttribute("VehicleType")]
	role = newRole
	if first then
		-- E47: look along the vehicle when getting in (it is what the chase camera and aircraft steering follow)
		local _, y = (chassis :: BasePart).CFrame:ToEulerAnglesYXZ()
		camera.setLook(y, math.rad(-8))
		resetFeel()
		view.yaw, view.y, view.boom, view.fov = y, (chassis :: BasePart).Position.Y, 8, 0
		bindCrewActions()
	end
	if role == "Driver" and (cfg.class == "heli" or cfg.class == "plane") then
		bindHeliActions()
	else
		unbindHeliActions()
	end
	if role == "Driver" and chassis and cfg.class == "plane" then
		buildPlaneRig(chassis :: BasePart)
	elseif role == "Driver" and chassis and cfg.class == "heli" then
		buildHeliRig(chassis :: BasePart)
	elseif role == "Driver" and chassis then
		buildRig(chassis :: BasePart, cfg)
	else
		teardownRig()
	end
	if role == "Gunner" then
		camera.setProvider(function(yaw, pitch)
			return gunnerCam(yaw, pitch)
		end)
	elseif role == "Passenger" and cfg.class ~= "bike" then
		-- passengers fire from ports: first-person at their seat
		camera.setProvider(nil)
	else
		camera.setProvider(chaseCam)
	end
	renderHud()
end

function VC:Start()
	local me = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "VehicleHUD", false, 2
	gui.Parent = me:WaitForChild("PlayerGui")
	local compact = UserInputService.TouchEnabled
	local p = C.panel(gui, {
		AnchorPoint = compact and Vector2.new(0, 0) or Vector2.new(1, 0),
		Position = compact and UDim2.new(0, 16, 0, 140) or UDim2.new(1, -16, 0, 146), -- E52: below the guide line
		Size = UDim2.fromOffset(compact and 280 or 300, 128),
		BackgroundTransparency = 0.28,
		Visible = false,
	})
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 1)
	Rtl.mark(list, "row") -- Phase E12: rows start at the reading start, also after a language switch
	Rtl.applyOne(list, Loc.isRtl(), nil)
	list.Parent = p
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom =
		UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 5), UDim.new(0, 4)
	pad.Parent = p
	for _, key in { "title", "speed", "hull", "comps", "ammo", "flight", "service", "help" } do
		local height = (key == "comps" or key == "help") and 16 or 14
		lines[key] = C.label(p, "", {
			Size = UDim2.new(1, 0, 0, height),
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextSize = Theme.size(key == "title" and 14 or 11),
		})
	end
	lines.help.Visible = false
	lines.exit = C.label(
		p,
		"",
		{ Size = UDim2.new(1, 0, 0, 16), TextSize = Theme.size(11), TextColor3 = Theme.Color.Amber }
	)
	lines.exit.Text = Loc.t("veh.exitHint")
	lines.exit:SetAttribute("TextKey", "veh.exitHint")
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(300, 128)
	sizeLimit.MinSize = Vector2.new(compact and 280 or 260, 128)
	sizeLimit.Parent = p
	panel = p
	me:GetAttributeChangedSignal("VehicleId"):Connect(refresh)
	me:GetAttributeChangedSignal("VehicleRole"):Connect(refresh)
	Net.on("VehicleState", function(s)
		state = s
		renderHud()
	end)
	Loc.Changed:Connect(renderHud)
	-- E22: Reload (R) in a vehicle buys its ammunition back when you are at the Garage, a bay, a pad or an outpost.
	-- E38 fix: also in unarmed vehicles (cars, transport helicopters, the cargo plane), which only need fuel; before,
	-- R did nothing in them, so they could never be refuelled.
	input.ActionBegan:Connect(function(action: string)
		if action == "Reload" and model and cfg and role ~= "Passenger" then -- E47: a passenger's R is their own gun
			task.spawn(Net.invoke, "VehicleService", "rearm")
		end
	end)
	local aimT, fireT = 0, 0
	local gunT, rocketT = 0, 0
	RunService.Heartbeat:Connect(Profile.wrap("C/Vehicle", function(dt)
		if not model or not chassis then
			return
		end
		if role == "Driver" and plane then
			planePhysics(dt)
		elseif role == "Driver" and heli then
			heliPhysics(dt)
		elseif role == "Driver" and rig then
			physics(dt)
		end
		-- E15b: pilots fire their nose gun (Fire) and rockets (Aim); a driver alone in a tank / APC works the turret
		local free = not me:GetAttribute("UIOpen")
		if role == "Driver" and cfg and (cfg.pilotGun or cfg.rockets) then
			local target = aimPoint()
			gunT += dt
			rocketT += dt
			if cfg.pilotGun and free and input.isDown("Fire") and gunT >= 60 / cfg.pilotGun.rpm then
				gunT = 0
				Net.fire("VehiclePilotFire", "gun", target)
				camera.addShake(0.08)
				task.delay(0.15, renderHud)
			end
			if cfg.rockets and free and input.isDown("Aim") and rocketT >= 60 / cfg.rockets.rpm then
				rocketT = 0
				Net.fire("VehiclePilotFire", "rocket", target)
				camera.addShake(0.5)
				task.delay(0.15, renderHud)
			end
			return
		end
		local gunning = (role == "Gunner" or (role == "Driver" and soloGunner())) and cfg and cfg.turret
		if gunning then
			aimT += dt
			fireT += dt
			if aimT >= 0.07 then
				aimT = 0
				local ch = chassis :: BasePart
				local hy = hullYaw(ch)
				-- E22: driver and gunner both point the barrel from the mantlet at whatever the crosshair is on (the
				-- camera sits above / behind the gun, so its own angles would miss by the parallax)
				local mant = (model :: Model):FindFirstChild("Mantlet") :: BasePart?
				local from = if mant then mant.Position else ch.Position + Vector3.new(0, cfg.size[2], 0)
				local d = (aimPoint() - from).Unit
				local yaw, pitch = math.atan2(-d.X, -d.Z), math.asin(math.clamp(d.Y, -1, 1))
				local rel = (yaw - hy + math.pi) % (2 * math.pi) - math.pi
				-- pitch is relative to the hull's own pitch so slopes do not skew elevation limits
				local hullPitch = math.asin(math.clamp(ch.CFrame.LookVector.Y, -1, 1))
				Net.fire("VehicleAim", rel, math.clamp(pitch - hullPitch, -1.5, 1.5))
			end
			if input.isDown("Fire") and not me:GetAttribute("UIOpen") and fireT >= 60 / cfg.turret.rpm then
				fireT = 0
				Net.fire("VehicleFire", aimPoint())
				camera.addShake(cfg.turret.kind == "cannon" and 0.9 or 0.12)
			end
			-- E15b coaxial hull gun (right click / LT): for zombies too close for the cannon
			gunT += dt
			if cfg.hullGun and input.isDown("Aim") and free and gunT >= 60 / cfg.hullGun.rpm then
				gunT = 0
				Net.fire("VehiclePilotFire", "gun", aimPoint())
				camera.addShake(0.08)
				task.delay(0.15, renderHud)
			end
		end
	end))
end

return VC
