--!strict
-- Cosmetics for every vehicle on every client: turret yaw/pitch (from replicated attributes, interpolated), wheel /
-- road-wheel spin by speed, exhaust smoke by throttle, damage smoke/fire, gun VFX, horn, commander-spotted highlights.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Net = require(Shared.Net.Client)
local Theme = require(Shared.UI.Theme)
local Mix = require(Shared.Audio.Mix)

local VV = {}
VV.Deps = { "VFXController", "AudioController", "CameraController" }
local vfx, audio, camera: any
local STEER = Config.get("Vehicles").drive

type Wheel = { motor: Motor6D, radius: number, spin: number, front: boolean }
type Visual = {
	model: Model,
	yaw: number,
	pitch: number,
	wheels: { Wheel },
	steer: number,
	wheelbase: number,
	yawM: Motor6D?,
	pitchM: Motor6D?,
	smoke: Smoke?,
	exhaust: ParticleEmitter?,
	rotor: Motor6D?,
	tail: Motor6D?,
	rotorAngle: number,
	wash: ParticleEmitter?,
	washAtt: Attachment?,
	props: { Motor6D },
	gear: { BasePart },
	gearShown: boolean,
	seats: { Seat | VehicleSeat },
	loop: AudioPlayer?,
}
local visuals: { [Model]: Visual } = {}
local highlights: { [Model]: Highlight } = {}

function VV:Init(all)
	vfx, audio = all.VFXController, all.AudioController
	camera = all.CameraController
end

-- Phase E5 rear lamps: off = dark red plastic, headlights on = glowing, braking = bright with a small red light
local TAIL_OFF, TAIL_ON, TAIL_BRAKE =
	Color3.fromRGB(90, 18, 18), Color3.fromRGB(170, 26, 20), Color3.fromRGB(255, 46, 32)
local function rearLamps(m: Model)
	local tails: { BasePart } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Taillight" then
			table.insert(tails, d)
			local glow = Instance.new("PointLight")
			glow.Name, glow.Color, glow.Range, glow.Brightness, glow.Enabled =
				"Glow", TAIL_BRAKE, 7, 1.2, false
			glow.Parent = d
		end
	end
	if #tails == 0 then
		return
	end
	local function update()
		local braking = m:GetAttribute("Braking") == true
		local on = braking or m:GetAttribute("Lights") == true
		for _, t in tails do
			t.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
			t.Color = braking and TAIL_BRAKE or on and TAIL_ON or TAIL_OFF
			local glow = t:FindFirstChild("Glow") :: PointLight?
			if glow then
				glow.Enabled = braking
			end
		end
	end
	m:GetAttributeChangedSignal("Braking"):Connect(update)
	m:GetAttributeChangedSignal("Lights"):Connect(update)
	update()
end

local function track(m: Instance)
	if not m:IsA("Model") or visuals[m] then
		return
	end
	rearLamps(m)
	local v: Visual = {
		model = m,
		yaw = 0,
		pitch = 0,
		wheels = {},
		steer = 0,
		wheelbase = 0,
		rotorAngle = 0,
		props = {},
		gear = {},
		gearShown = true,
		seats = {},
	}
	for _, d in m:GetDescendants() do
		if d:IsA("Motor6D") then
			if d.Name == "TurretYaw" then
				v.yawM = d
			elseif d.Name == "GunPitch" then
				v.pitchM = d
			elseif d.Name == "Rotor" then
				v.rotor = d
			elseif d.Name == "TailRotor" then
				v.tail = d
			elseif string.sub(d.Name, 1, 4) == "Prop" then
				table.insert(v.props, d)
			elseif string.sub(d.Name, 1, 5) == "Wheel" then
				local p = d.Part1
				table.insert(v.wheels, {
					motor = d,
					radius = math.max(p and p:GetAttribute("Art") and p.Size.Y / 2 or 1.6, 0.4),
					spin = 0,
					front = d.C0.Position.Z < 0 and p ~= nil and p:GetAttribute("Art") == true,
				})
				v.wheelbase = math.max(v.wheelbase, math.abs(d.C0.Position.Z) * 2)
			end
		elseif d:IsA("BasePart") and d:GetAttribute("GearPart") then
			table.insert(v.gear, d)
		end
		if d:IsA("Seat") or d:IsA("VehicleSeat") then
			table.insert(v.seats, d)
		end
	end
	local ch = m.PrimaryPart
	local ex = ch and ch:FindFirstChild("Exhaust") :: Attachment?
	if ex then
		local pe = Instance.new("ParticleEmitter")
		pe.Rate, pe.Lifetime, pe.Speed = 0, NumberRange.new(0.6, 1.2), NumberRange.new(1, 3)
		pe.Size = NumberSequence.new(0.4, 1.6)
		pe.Transparency = NumberSequence.new(0.5, 1)
		pe.Color = ColorSequence.new(Theme.Color.TextDim)
		pe.Parent = ex
		v.exhaust = pe
	end
	-- E15b: engine / rotor loop (Config/Audio, original synthesized sounds); silent while the id is empty
	local loopId = if v.rotor then Config.get("Audio").vehicles.rotor else Config.get("Audio").vehicles.engine
	-- E17: an Audio API player with an emitter on the chassis (distance curve "engine", Config/Audio.mixer.ranges)
	if ch and loopId ~= "" then
		local s = Mix.player(loopId, { parent = ch, kind = "engine", looping = true })
		if s then
			s.Name = "EngineLoop"
			s:Play()
			v.loop = s
		end
	end
	if v.rotor then
		-- rotor wash: dust kicked up where the downdraft meets the ground
		local terrainAtt = Instance.new("Attachment")
		terrainAtt.Name = "RotorWash"
		terrainAtt.Parent = Workspace.Terrain
		local pe = Instance.new("ParticleEmitter")
		pe.Rate, pe.Lifetime, pe.Speed, pe.SpreadAngle =
			0, NumberRange.new(0.8, 1.4), NumberRange.new(18, 30), Vector2.new(180, 5)
		pe.Size = NumberSequence.new(1, 4)
		pe.Transparency = NumberSequence.new(0.55, 1)
		pe.Color = ColorSequence.new(Color3.fromRGB(150, 138, 110))
		pe.EmissionDirection = Enum.NormalId.Top
		pe.Parent = terrainAtt
		v.wash, v.washAtt = pe, terrainAtt
		m.Destroying:Connect(function()
			terrainAtt:Destroy()
		end)
	end
	visuals[m] = v
end

local function beam(a: Vector3, b: Vector3, seconds: number, color: Color3)
	local p0 = Instance.new("Attachment")
	p0.WorldPosition = a
	p0.Parent = Workspace.Terrain
	local p1 = Instance.new("Attachment")
	p1.WorldPosition = b
	p1.Parent = Workspace.Terrain
	local bm = Instance.new("Beam")
	bm.Attachment0, bm.Attachment1, bm.Width0, bm.Width1, bm.FaceCamera = p0, p1, 0.25, 0.25, true
	bm.Color = ColorSequence.new(color)
	bm.Parent = p0
	task.delay(seconds, function()
		p0:Destroy()
		p1:Destroy()
	end)
	return p0, p1
end

local function boom(pos: Vector3, size: number)
	local e = Instance.new("Explosion")
	e.Position, e.BlastRadius, e.BlastPressure, e.DestroyJointRadiusPercent = pos, size, 0, 0
	e.Parent = Workspace
end

-- E47: people inside a closed body (config `openSeats` = the seats that are out in the open) are not drawn: a seated
-- avatar is bigger than the cabins and stuck out through the roofs
local ridersT = 0
local hidden: { [Model]: { [BasePart | Decal]: boolean } } = {}
local function hideRiders()
	local inside: { [Model]: boolean } = {}
	local me = Players.LocalPlayer.Character
	local list = Config.get("Vehicles").vehicles
	for m, v in visuals do
		local cfg = m:GetAttribute("ArtSource") and list[m:GetAttribute("VehicleType")]
		if not cfg then
			continue
		end
		for _, seat in v.seats do
			local char = seat.Occupant and seat.Occupant.Parent
			local index = seat:GetAttribute("SeatIndex")
			if char and char:IsA("Model") and not table.find(cfg.openSeats or {}, index) then
				inside[char] = true
			end
		end
	end
	camera.setBodyHidden(me ~= nil and inside[me] == true)
	for char in inside do
		if char == me then
			continue
		end
		local parts = hidden[char] or {}
		hidden[char] = parts
		for _, d in char:GetDescendants() do
			if (d:IsA("BasePart") or d:IsA("Decal")) and not parts[d] then
				parts[d] = true
				d.LocalTransparencyModifier = 1
			end
		end
	end
	for char, parts in hidden do
		if not inside[char] then
			for d in parts do
				d.LocalTransparencyModifier = 0
			end
			hidden[char] = nil
		end
	end
end

function VV:Start()
	local function watch(folder: Instance)
		for _, m in folder:GetChildren() do
			track(m)
		end
		folder.ChildAdded:Connect(function(m)
			task.wait(0.2)
			track(m)
		end)
		folder.ChildRemoved:Connect(function(m)
			visuals[m :: Model] = nil
		end)
	end
	local f = Workspace:FindFirstChild("Vehicles") or Workspace:WaitForChild("Vehicles", 30)
	if f then
		watch(f)
	end
	Net.on("VehicleFx", function(kind: string, a: any, b: any, c: any, d: any)
		local sounds = Config.get("Audio").vehicles
		if kind == "mg" then
			vfx.tracer(a, b)
			vfx.muzzleFlash(CFrame.lookAt(a, b), 0.8)
			-- E22: c = true when the round hit an infected: blood instead of dust
			if c == true then
				vfx.blood(b, (a - b).Unit)
			else
				vfx.impact(b, "Concrete")
			end
			audio.play(sounds.mg, a, 0.8, nil, "gun")
		elseif kind == "cannon" then
			vfx.muzzleFlash(CFrame.lookAt(a, b), 2.4)
			vfx.tracer(a, b)
			if c ~= "Smoke" then
				boom(b, 8)
			end
			if d == true then
				vfx.blood(b, Vector3.new(0, 1, 0))
			end
			audio.play(sounds.cannon, a, 1, nil, "explosion")
		elseif kind == "destroyed" then
			boom(a, 16)
			audio.play(sounds.explode, a, 1, nil, "explosion")
			Mix.blast(a)
		elseif kind == "horn" then
			audio.play(sounds.horn, a, 1, nil, "engine")
		elseif kind == "rope" then
			beam(a, b, c + 0.3, Theme.Color.Black)
		elseif kind == "winch" then
			-- a = vehicle uid, b = target instance, c = seconds: cable follows the target as it rises
			local hookPos: Vector3? = nil
			for m in visuals do
				if m:GetAttribute("VehicleUid") == a then
					local hook = m:FindFirstChild("WinchHook") :: BasePart?
					hookPos = hook and hook.Position
				end
			end
			local target = b :: Instance
			local tp = target and (target:IsA("Model") and target:GetPivot().Position)
			if hookPos and tp then
				local _, p1 = beam(hookPos, tp, c, Theme.Color.Amber)
				local t0 = os.clock()
				task.spawn(function()
					while os.clock() - t0 < c and p1.Parent do
						p1.WorldPosition = (tp :: Vector3):Lerp(hookPos :: Vector3, (os.clock() - t0) / c)
						RunService.RenderStepped:Wait()
					end
				end)
			end
			audio.play(sounds.winch, hookPos, 0.8, nil, "world")
		end
	end)
	RunService.RenderStepped:Connect(Profile.wrap("C/VehicleVisual", function(dt)
		ridersT += dt
		if ridersT > 0.2 then
			ridersT = 0
			hideRiders()
		end
		local now = Workspace:GetServerTimeNow()
		for m, v in visuals do
			local ch = m.PrimaryPart
			if not ch or not m.Parent then
				visuals[m] = nil
				continue
			end
			local ty = m:GetAttribute("TurretYaw") or 0
			local tp = m:GetAttribute("TurretPitch") or 0
			v.yaw += ((ty - v.yaw + math.pi) % (2 * math.pi) - math.pi) * math.min(1, 10 * dt)
			v.pitch += (tp - v.pitch) * math.min(1, 10 * dt)
			if v.yawM then
				v.yawM.Transform = CFrame.Angles(0, v.yaw, 0)
			end
			if v.pitchM then
				v.pitchM.Transform = CFrame.Angles(v.pitch, 0, 0)
			end
			if v.rotor then
				local rpm = m:GetAttribute("RotorRPM") or 0
				v.rotorAngle += rpm * 40 * dt
				v.rotor.Transform = CFrame.Angles(0, v.rotorAngle, 0)
				if v.tail then
					v.tail.Transform = CFrame.Angles(v.rotorAngle * 1.6, 0, 0)
				end
				if v.wash and v.washAtt then
					local hit = Workspace:Raycast(ch.Position, Vector3.new(0, -45, 0))
					v.wash.Rate = (hit and rpm > 0.3) and (60 * rpm * (1 - hit.Distance / 45)) or 0
					if hit then
						v.washAtt.WorldPosition = hit.Position
					end
				end
			end
			if #v.props > 0 then
				-- propellers / fans spin with engine power (server RotorRPM); fast enough to read as a blur
				local rpm = m:GetAttribute("RotorRPM") or 0
				v.rotorAngle += (rpm * 55 + 3) * dt * (rpm > 0.05 and 1 or 0.05)
				for _, pm in v.props do
					pm.Transform = CFrame.Angles(0, 0, v.rotorAngle)
				end
			end
			if #v.gear > 0 then
				local down = m:GetAttribute("GearDown") ~= false
				if down ~= v.gearShown then
					v.gearShown = down
					for _, gp in v.gear do
						gp.Transparency = down and 0 or 1
					end
				end
			end
			local speed = ch.AssemblyLinearVelocity:Dot(ch.CFrame.LookVector)
			-- E47: every wheel rolls at its own size, and the front ones steer into the turn (from the hull's real yaw)
			local steer = 0
			if math.abs(speed) > STEER.steerFrom then
				local yawRate = ch.CFrame:VectorToObjectSpace(ch.AssemblyAngularVelocity).Y
				steer = math.clamp(math.atan(yawRate * v.wheelbase / speed), -STEER.steerMax, STEER.steerMax)
			end
			v.steer += (steer - v.steer) * math.min(1, 8 * dt)
			for _, w in v.wheels do
				w.spin -= speed * dt / w.radius
				w.motor.Transform = CFrame.Angles(0, if w.front then v.steer else 0, 0)
					* CFrame.Angles(w.spin, 0, 0)
			end
			if v.exhaust then
				v.exhaust.Rate = 4 + math.abs(speed) * 0.6
			end
			if v.loop then
				local mixCfg = Config.get("Audio").mix
				local rpm = m:GetAttribute("RotorRPM") or 0
				local manned = false
				for _, seat in v.seats do
					if seat.Occupant then
						manned = true
						break
					end
				end
				local running = manned or math.abs(speed) > 1 or rpm > 0.05
				local loop = v.loop :: AudioPlayer
				loop.Volume += ((running and mixCfg.engineVolume or 0) - loop.Volume) * math.min(1, 4 * dt)
				loop.PlaybackSpeed = if v.rotor
					then mixCfg.rotorPitchMin + rpm * mixCfg.rotorPitchPerRpm
					else math.min(
						mixCfg.enginePitchMax,
						mixCfg.enginePitchMin + math.abs(speed) * mixCfg.enginePitchPerStud
					)
			end
			local hp = m:GetAttribute("Health") or 1
			if hp < 0.35 and not v.smoke then
				local s = Instance.new("Smoke")
				s.Size, s.Opacity, s.RiseVelocity, s.Color = 4, 0.35, 4, Color3.fromRGB(40, 40, 40)
				s.Parent = ch
				v.smoke = s
			elseif hp >= 0.35 and v.smoke then
				(v.smoke :: Smoke):Destroy()
				v.smoke = nil
			end
		end
		-- commander-spotted infected get a red outline for every player
		for _, z in CollectionService:GetTagged("Zombie") do
			local model = z :: Model
			local spotted = (model:GetAttribute("SpottedUntil") or 0) > now
				and model:GetAttribute("State") ~= "Dead"
			local h = highlights[model]
			if spotted and not h then
				local hl = Instance.new("Highlight")
				hl.FillTransparency, hl.OutlineColor, hl.FillColor = 0.85, Theme.Color.Red, Theme.Color.Red
				hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				hl.Parent = model
				highlights[model] = hl
			elseif not spotted and h then
				h:Destroy()
				highlights[model] = nil
			end
		end
	end))
end

return VV
