--!strict
-- Phase E63: the surprises come alive (Config/Surprises). Presentation only: SurpriseService owns the rules and writes
-- the state as attributes on each model; this controller moves the pieces (attribute Anim), plays effects and sounds,
-- marks the things to bring, and shows a small panel: what it is, what to do, how far you are, time left.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local C = require(Shared.UI.Components)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Profile = require(Shared.Util.Profile)
local Theme = require(Shared.UI.Theme)
local Title = require(Shared.UI.Title)

local SC = {}
SC.Deps = { "AudioController", "VFXController" }

local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- engine textures, not asset ids
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local AXIS = { X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis }
-- semitones above the lowest note of the four storm stones, and the carousel's own little waltz
local STONES = { 0, 4, 7, 12 }
local WALTZ = { 0, 7, 7, 3, 7, 7, -2, 5, 5, 2, 5, 5, 0, 7, 7, 3, 8, 7, 5, 2, 3, 0, -5, 0 }

type Mover = {
	model: Model,
	anim: string,
	n: number,
	parts: { BasePart },
	rels: { CFrame },
	parent: Mover?,
	rel: CFrame, -- to the parent mover's base (or the world)
	base: CFrame,
	cf: CFrame, -- where it is now
	k: number, -- a value that eases (lid, bite, door ...)
	hidden: boolean,
}
type Site = {
	id: string,
	model: Model,
	name: string,
	def: any,
	at: CFrame,
	movers: { Mover },
	slots: { BasePart },
	glows: { BasePart },
	bulbs: { BasePart },
	power: number, -- 0 asleep .. 1 running
	spin: number,
	won: number,
	walk: number, -- phase of the legs
	stand: CFrame, -- walker, mammoth: where it is now
	flame: ParticleEmitter?,
	noteAt: number,
	note: number,
	next: number,
	shot: number,
	gem: { [number]: number }, -- stone n glows until
	conns: { RBXScriptConnection },
}

local me = Players.LocalPlayer
local audio, vfx: any
local cfg: any
local sound: any
local sites: { [Model]: Site } = {}
local byId: { [string]: Site } = {}
local fxFolder: Folder
local panel: Frame
local pTitle, pDo, pTime: TextLabel, TextLabel, TextLabel
local pFill: Frame
local pieceMarks: { [Model]: BillboardGui } = {}

function SC:Init(all)
	audio, vfx = all.AudioController, all.VFXController
	cfg = Config.get("Surprises")
	sound = Config.get("Audio")
end

local function clock(): number
	return Workspace:GetServerTimeNow()
end

local function ease(from: number, to: number, speed: number, dt: number): number
	return from + (to - from) * (1 - math.exp(-speed * dt))
end

------------------------------------------------------------------ small effects

local function ghost(size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame = size, cf
	p.Parent = fxFolder
	return p
end

local function burst(at: Vector3, texture: string, count: number, o: { [string]: any }, life: number)
	local p = ghost(Vector3.new(2, 0.4, 2), CFrame.new(at))
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate = texture, 0
	e.SpreadAngle = Vector2.new(180, 180)
	for k, v in o do
		(e :: any)[k] = v
	end
	e.Parent = p
	e:Emit(count)
	task.delay(life, p.Destroy, p)
end

local function dust(at: Vector3, count: number, size: number, color: Color3?)
	burst(at, SMOKE, count, {
		Lifetime = NumberRange.new(0.8, 1.8),
		Speed = NumberRange.new(4, 14),
		Drag = 3,
		Color = ColorSequence.new(color or Color3.fromRGB(140, 126, 106)),
		Size = NumberSequence.new(size, size * 2.6),
		Transparency = NumberSequence.new(0.35, 1),
	}, 2)
end

local function sparks(at: Vector3, count: number, color: Color3)
	burst(at, SPARK, count, {
		Lifetime = NumberRange.new(0.5, 1.4),
		Speed = NumberRange.new(8, 26),
		Drag = 1.5,
		LightEmission = 1,
		Color = ColorSequence.new(color),
		Size = NumberSequence.new(0.9, 0),
		Acceleration = Vector3.new(0, -14, 0),
	}, 1.6)
end

-- pieces that fly off and fall
local function shards(at: Vector3, color: Color3, mat: Enum.Material, count: number, size: number)
	for _ = 1, count do
		local p = ghost(
			Vector3.new(
				size * (0.4 + math.random()),
				size * (0.6 + math.random()),
				size * (0.4 + math.random())
			),
			CFrame.new(at) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		)
		p.Color, p.Material = color, mat
		local dir = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 22
		local t = 0.7 + math.random() * 0.5
		TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(at + dir + Vector3.new(0, -at.Y + 0.4, 0))
				* CFrame.Angles(math.random() * 9, math.random() * 9, 0),
		}):Play()
		task.delay(t, function()
			TweenService:Create(p, TweenInfo.new(0.6), { Transparency = 1 }):Play()
			task.wait(0.6)
			p:Destroy()
		end)
	end
end

local function bolt(a: Vector3, b: Vector3, wide: number)
	local from, n = a, math.clamp(math.floor((b - a).Magnitude / 4), 3, 9)
	for i = 1, n do
		local to = if i == n
			then b
			else a:Lerp(b, i / n) + Vector3.new(
				math.random() - 0.5,
				math.random() - 0.5,
				math.random() - 0.5
			) * 4
		local p = ghost(Vector3.new(wide, wide, (to - from).Magnitude), CFrame.lookAt(from:Lerp(to, 0.5), to))
		p.Material, p.Color = Enum.Material.Neon, Color3.fromRGB(160, 210, 255)
		TweenService
			:Create(p, TweenInfo.new(0.35), { Transparency = 1, Size = Vector3.new(0.02, 0.02, p.Size.Z) })
			:Play()
		task.delay(0.36, p.Destroy, p)
		from = to
	end
end

-- a red disc that fills up: get out of here
local function warning(at: Vector3, radius: number, seconds: number)
	local base = ghost(
		Vector3.new(0.12, radius * 2, radius * 2),
		CFrame.new(at + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	)
	base.Shape = Enum.PartType.Cylinder
	base.Material, base.Color, base.Transparency = Enum.Material.Neon, Color3.fromRGB(200, 40, 30), 0.72
	local fill = base:Clone()
	fill.Size, fill.Transparency = Vector3.new(0.16, 0.5, 0.5), 0.45
	fill.Parent = fxFolder
	TweenService:Create(
		fill,
		TweenInfo.new(seconds, Enum.EasingStyle.Linear),
		{ Size = Vector3.new(0.16, radius * 2, radius * 2) }
	):Play()
	task.delay(seconds, function()
		base:Destroy()
		fill:Destroy()
	end)
end

local function blast(at: Vector3)
	local e = Instance.new("Explosion")
	e.BlastPressure, e.DestroyJointRadiusPercent, e.BlastRadius, e.Position = 0, 0, 12, at
	e.Parent = Workspace
	audio.play(sound.vehicles.explode, at, 1, nil, "explosion")
end

local function tone(at: Vector3, semitone: number, volume: number)
	audio.play(sound.ui.notify, at, volume, 0.75 * 2 ^ (semitone / 12), "world")
end

------------------------------------------------------------------ collecting the pieces of a model

local function collect(m: Model): { Mover }
	local out: { Mover } = {}
	local function visit(node: Instance, parent: Mover?)
		for _, d in node:GetChildren() do
			if not d:IsA("Model") then
				continue
			end
			local anim = d:GetAttribute("Anim")
			local own = parent
			if type(anim) == "string" then
				local base = d:GetPivot()
				local mv: Mover = {
					model = d,
					anim = anim,
					n = (d:GetAttribute("N") :: any) or 0,
					parts = {},
					rels = {},
					parent = parent,
					rel = if parent then parent.base:ToObjectSpace(base) else base,
					base = base,
					cf = base,
					k = 0,
					hidden = false,
				}
				for _, p in d:GetChildren() do
					if p:IsA("BasePart") and p.Name ~= "HitBody" then
						table.insert(mv.parts, p)
						table.insert(mv.rels, base:ToObjectSpace(p.CFrame))
					end
				end
				table.insert(out, mv)
				own = mv
			end
			visit(d, own)
		end
	end
	visit(m, nil)
	return out
end

local function show(mv: Mover, on: boolean)
	if mv.hidden == not on then
		return
	end
	mv.hidden = not on
	for _, p in mv.parts do
		p.LocalTransparencyModifier = if on then 0 else 1
		for _, l in p:GetChildren() do
			if l:IsA("Light") then
				l.Enabled = on
			end
		end
	end
end

local function hook(inst: Instance)
	if not inst:IsA("Model") or sites[inst] or not inst:IsDescendantOf(Workspace) or not inst.PrimaryPart then
		return
	end
	local id = inst:GetAttribute("SurpriseId")
	local def: any = nil
	for _, d in cfg.sites do
		def = if d.id == id then d else def
	end
	if not def then
		return
	end
	local s: Site = {
		id = id :: string,
		model = inst,
		name = def.model,
		def = def,
		at = inst:GetPivot(),
		movers = collect(inst),
		slots = {},
		glows = {},
		bulbs = {},
		power = 0,
		spin = 0,
		won = 0,
		walk = 0,
		stand = inst:GetPivot(),
		flame = nil,
		noteAt = 0,
		note = 0,
		next = 0,
		shot = 0,
		gem = {},
		conns = {},
	}
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "Slot" then
				s.slots[d:GetAttribute("N") :: number] = d
			elseif d.Name == "Glow" then
				table.insert(s.glows, d)
			elseif d.Name == "Bulb" then
				table.insert(s.bulbs, d)
			elseif d.Name == "Flame" then
				local e = Instance.new("ParticleEmitter")
				e.Texture, e.Rate, e.Enabled = FIRE, 120, false
				e.Lifetime, e.Speed = NumberRange.new(0.5, 1), NumberRange.new(24, 40)
				e.EmissionDirection, e.SpreadAngle = Enum.NormalId.Bottom, Vector2.new(9, 9)
				e.LightEmission, e.Size = 0.9, NumberSequence.new(3, 7)
				e.Transparency = NumberSequence.new(0.1, 1)
				e.Parent = d
				s.flame = e
			end
		end
	end
	sites[inst], byId[s.id] = s, s
end

local function unhook(inst: Instance)
	local s = sites[inst :: Model]
	if s then
		for _, c in s.conns do
			c:Disconnect()
		end
		sites[inst :: Model] = nil
		if byId[s.id] == s then
			byId[s.id] = nil
		end
	end
end

------------------------------------------------------------------ poses: how each kind of piece moves

local ID = CFrame.identity
type Frame_ = { t: number, now: number, dt: number, eye: Vector3, state: string }
local poses: { [string]: (Site, Mover, Frame_) -> CFrame } = {}

poses.ride = function(s)
	return CFrame.Angles(0, s.spin, 0)
end

poses.horse = function(s, mv)
	return CFrame.new(0, math.sin(s.spin * 3 + mv.n * 2.1) * 0.95 * s.power, 0)
end

poses.spin = function(s, mv)
	local axis = AXIS[(mv.model:GetAttribute("Axis") :: any) or "Y"]
	local idle = if mv.model:GetAttribute("OnlyOn") then 0 else 0.18
	mv.k += (mv.model:GetAttribute("Speed") :: number) * (idle + s.power * (1 - idle)) * s.next
	return CFrame.fromAxisAngle(axis, mv.k)
end

poses.hammer = function(s, _, f)
	local hit = s.model:GetAttribute("HitAt")
	local y = 0
	if type(hit) == "number" then
		local d = f.now - hit
		if d > -0.28 and d < 0 then
			y = -12.2 * ((d + 0.28) / 0.28) ^ 2
		elseif d >= 0 and d < 0.7 then
			y = -12.2 + math.max(0, math.sin(d * 26)) * 0.35 * (1 - d)
		elseif d >= 0.7 and d < 3 then
			y = -12.2 * (1 - (d - 0.7) / 2.3)
		end
	end
	return CFrame.new(0, y + math.sin(f.t * 1.3) * 0.08, 0)
end

------------------------------ the tree

poses.eye = function(_, mv, f)
	local open = mv.model:GetAttribute("Open") == true and mv.model:GetAttribute("Dead") ~= true
	local peek = f.state == "idle"
		and math.sin(f.t * 0.37 + mv.n * 1.9) > 0.55
		and (f.eye - mv.base.Position).Magnitude > 34
	mv.k = ease(mv.k, if open then 1 elseif peek then 0.45 else 0, if open then 12 else 7, f.dt)
	return ID
end

poses.lidUp = function(_, mv)
	return CFrame.Angles(math.rad(-62) * (mv.parent :: Mover).k, 0, 0)
end

poses.lidDown = function(_, mv)
	return CFrame.Angles(math.rad(50) * (mv.parent :: Mover).k, 0, 0)
end

poses.iris = function(_, mv, f)
	local d = mv.base:PointToObjectSpace(f.eye)
	local yaw = math.clamp(math.atan2(-d.X, -d.Z), -0.5, 0.5)
	local pitch = math.clamp(math.atan2(d.Y, math.max(1, -d.Z)), -0.4, 0.4)
	return CFrame.Angles(pitch, yaw, 0)
end

------------------------------ things that break

poses.ice = function(_, mv)
	show(mv, mv.model:GetAttribute("Dead") ~= true)
	return ID
end

poses.crystal = function(_, mv, f)
	show(mv, mv.model:GetAttribute("Dead") ~= true)
	local hum = if mv.model:GetAttribute("Open") then 1 else 0.25
	return CFrame.Angles(0, 0, math.sin(f.t * 5 + mv.n * 1.7) * 0.015 * hum)
end

poses.heart = function(s, _, f)
	return CFrame.new(0, math.sin(f.t * 1.4) * 0.25 + s.won * 2.6, 0)
		* CFrame.Angles(f.t * 0.3, f.t * (0.5 + s.won * 5), 0)
end

------------------------------ walkers

-- the whole body stands where the server says, and leans into its steps
local function body(s: Site, mv: Mover, f: Frame_, stride: number): CFrame
	local at, yaw = s.model:GetAttribute("WAt"), s.model:GetAttribute("WYaw")
	local want = if typeof(at) == "Vector3" and type(yaw) == "number"
		then CFrame.new(at) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, s.at:ToObjectSpace(mv.base).Y, 0)
		else mv.base
	local was = s.stand.Position
	if (want.Position - was).Magnitude > 60 or mv.k == 0 then
		s.stand, mv.k = want, 1
	else
		s.stand = s.stand:Lerp(want, 1 - math.exp(-7 * f.dt))
	end
	local moved = Vector3.new(s.stand.X - was.X, 0, s.stand.Z - was.Z).Magnitude
	s.walk += moved / stride
	s.shot = ease(s.shot, math.min(1, moved / math.max(f.dt, 0.001) / 5), 8, f.dt) -- how much it walks
	return mv.rel:ToObjectSpace(s.stand)
end

poses.mammoth = function(s, mv, f)
	return body(s, mv, f, 2.6)
		* CFrame.new(0, math.abs(math.sin(s.walk)) * 0.35 * s.shot, 0)
		* CFrame.Angles(0, 0, math.sin(s.walk) * 0.04 * s.shot)
end

poses.walker = function(s, mv, f)
	-- folded on its legs until it wakes
	local up = ease(
		mv.parts[1] and mv.model:GetAttribute("Up") :: number? or 0,
		if s.model:GetAttribute("WAt") then 1 else 0,
		1.6,
		f.dt
	)
	mv.model:SetAttribute("Up", up)
	return body(s, mv, f, 3) * CFrame.new(0, -3.1 * (1 - up) + math.abs(math.sin(s.walk)) * 0.4 * s.shot, 0)
end

poses.leg = function(s, mv)
	local side = if s.name == "walker"
		then mv.n * math.pi
		else mv.n * math.pi + (if mv.n > 2 then math.pi / 2 else 0)
	local up = if s.name == "walker"
		then ((mv.parent :: Mover).model:GetAttribute("Up") :: number? or 0)
		else 1
	return CFrame.Angles(math.sin(s.walk + side) * 0.5 * s.shot, 0, 0)
		* CFrame.new(0, 3.1 * (1 - up) * 0.9, 0)
end

poses.head = function(s, _, f)
	local free = if s.model:GetAttribute("WAt") then 1 else 0
	return CFrame.Angles(
		math.sin(f.t * 1.1) * 0.1 * free - s.shot * 0.12,
		math.sin(f.t * 0.7) * 0.22 * free,
		0
	)
end

poses.torso = function(s, mv, f)
	local aim = s.model:GetAttribute("Aim")
	local want = 0
	if typeof(aim) == "Vector3" then
		local d = s.stand:PointToObjectSpace(aim)
		want = math.atan2(-d.X, -d.Z)
	end
	local diff = (want - mv.k + math.pi) % (2 * math.pi) - math.pi
	mv.k += diff * (1 - math.exp(-8 * f.dt))
	return CFrame.Angles(0, mv.k, 0)
end

poses.gun = function(s, mv, f)
	mv.k += (if typeof(s.model:GetAttribute("Aim")) == "Vector3" then 22 else 0) * f.dt
	return CFrame.Angles(0, 0, mv.k)
end

------------------------------ machines

poses.rocket = function(s, mv, f)
	local at = s.model:GetAttribute("Launch")
	local y, shake = 0, 0
	local fly = false
	if type(at) == "number" then
		local d = f.now - at
		fly = d > -1.2 and d < 7
		shake = if d < 1.5 and d > -1.2 then 0.12 else 0
		y = if d > 0 then 9 * d * d else 0
		show(mv, d < 7)
	else
		show(mv, true)
	end
	if s.flame then
		s.flame.Enabled = fly
	end
	local r = CFrame.new((math.random() - 0.5) * shake, y, (math.random() - 0.5) * shake)
	return r
end

poses.reel = function(s, mv, f)
	local want = if s.model:GetAttribute("Cast") then 1 else 0
	mv.k += (want * 1.2 + s.power * 0.1 + (if s.model:GetAttribute("Bite") then 9 else 0)) * f.dt
	return CFrame.fromAxisAngle(Vector3.xAxis, mv.k)
end

poses.line = function(s, mv, f)
	local caught = s.model:GetAttribute("Catch")
	mv.k = ease(mv.k, if caught then 1 else 0, if caught then 2.4 else 5, f.dt)
	local jerk = if s.model:GetAttribute("Bite") then math.sin(f.t * 34) * 0.5 else math.sin(f.t * 1.3) * 0.08
	return CFrame.new(jerk * 0.4, jerk + mv.k * 8, 0) * CFrame.Angles(0, mv.k * math.sin(f.t) * 0.6, 0)
end

poses.catch = function(s, mv)
	show(mv, s.model:GetAttribute("Catch") == mv.n)
	return ID
end

poses.barrel = function(s, mv, f)
	local ready = s.model:GetAttribute("Aim") ~= nil
	mv.k = ease(mv.k, if ready then 1 elseif s.model:GetAttribute("Ready") then 0.55 else 0.12, 2, f.dt)
	s.shot = math.max(0, s.shot - f.dt * 0.9)
	return CFrame.Angles(math.rad(26) * mv.k, 0, 0) * CFrame.new(0, 0, s.shot * 3.4)
end

poses.piston = function(s, _, f)
	local beat = f.t * 2.2 % 1
	return CFrame.new(0, -(1 - (if beat < 0.2 then beat * 5 else 1 - (beat - 0.2) / 0.8)) * 1.3 * s.power, 0)
end

------------------------------ the worm

poses.worm = function(s, mv, f)
	local at, hit = s.model:GetAttribute("HitPos"), s.model:GetAttribute("HitAt")
	local k = 0
	if typeof(at) == "Vector3" and type(hit) == "number" then
		local d = f.now - hit
		local up = s.def.strike.up
		if d > 0 and d < up + 1 then
			k = if d < 0.3 then d / 0.3 elseif d < up then 1 else 1 - (d - up)
		end
		mv.k = k
		for _, x in s.movers do
			if x ~= mv then
				show(x, x.anim == "piston" or k > 0)
			end
		end
		show(mv, k > 0)
		local world = CFrame.new(at) * CFrame.new(0, -26 + (k - 1) * 22 + 24, 0)
		return mv.rel:ToObjectSpace(world)
	end
	for _, x in s.movers do
		show(x, x.anim == "piston")
	end
	return ID
end

poses.seg = function(_, mv, f)
	local a = f.t * 2.6 + mv.n * 0.5
	local w = 0.12 * mv.n
	return CFrame.new(math.sin(a) * w, 0, math.cos(a * 0.8) * w)
		* CFrame.Angles(math.sin(a) * 0.05, 0, math.cos(a) * 0.05)
end

poses.maw = function(_, _, f)
	local a = f.t * 2.6 + 4
	return CFrame.new(math.sin(a) * 1, 0, math.cos(a * 0.8) * 1)
		* CFrame.Angles(math.sin(f.t * 2.1) * 0.22, 0, math.cos(f.t * 1.7) * 0.22)
end

poses.petal = function(_, _, f)
	return CFrame.Angles(0.35 + math.sin(f.t * 5) * 0.32, 0, 0)
end

------------------------------ the train

poses.train = function(s, mv, f)
	local goal = (s.model:GetAttribute("Goal") :: number?) or 1
	local done = ((s.model:GetAttribute("Done") :: number?) or 0) / goal
	local near = 0
	if f.state == "won" then
		near = 1
	elseif f.state == "on" then
		near = math.clamp((done - 0.72) / 0.28, 0, 1)
	end
	mv.k = ease(mv.k, near, 3, f.dt)
	local seen = mv.k > 0.01
	-- it is more fog than steel until it stands still
	for i, p in mv.parts do
		p.LocalTransparencyModifier = if not seen
			then 1
			else math.clamp(1 - mv.k * 1.05 + math.sin(f.t * 9 + i) * 0.05, 0, 1)
	end
	for _, x in s.movers do
		if x.parent == mv then
			for _, p in x.parts do
				p.LocalTransparencyModifier = if not seen then 1 else math.clamp(1 - mv.k * 1.05, 0, 1)
			end
		end
	end
	for _, g in s.glows do
		local l = g:FindFirstChildOfClass("PointLight")
		if l and g:IsDescendantOf(mv.model) then
			l.Enabled = seen
		end
	end
	return CFrame.new(0, 0, 110 * (1 - mv.k) ^ 1.6)
end

poses.door = function(_, mv, f)
	mv.k = ease(mv.k, if f.state == "won" then 1 else 0, 4, f.dt)
	return CFrame.new(0, 0, 2.1 * mv.k)
end

------------------------------ the well, the plant, the organ, the vault

poses.hand = function(s, mv, f)
	local rise = (s.model:GetAttribute("Rise") :: number?) or 0
	mv.k = ease(mv.k, if f.state == "won" then 1.25 else rise, 2.2, f.dt)
	return CFrame.new(0, mv.k * 9, 0)
		* CFrame.Angles(
			math.sin(f.t * 0.9) * 0.06,
			math.sin(f.t * 0.5) * 0.5 * mv.k,
			math.sin(f.t * 1.1) * 0.05
		)
end

poses.finger = function(s, mv, f)
	local curl = if f.state == "won" then 0.1 else 0.45 + math.sin(f.t * 2.2 - mv.n * 0.7) * 0.4
	return CFrame.Angles(-curl * (0.4 + s.power * 0.6), 0, 0)
end

poses.trap = function(s, mv, f)
	local hit, at = s.model:GetAttribute("HitAt"), s.model:GetAttribute("HitPos")
	local sway =
		CFrame.Angles(math.sin(f.t * 0.9) * 0.1 - 0.1, math.sin(f.t * 0.6) * 0.45, math.sin(f.t * 0.7) * 0.05)
	local k = 0
	if type(hit) == "number" and typeof(at) == "Vector3" then
		local d = f.now - hit
		k = if d < -0.3 or d > 0.9
			then 0
			elseif d < 0 then 1 + d / 0.3
			elseif d < 0.25 then 1
			else 1 - (d - 0.25) / 0.65
		s.shot = if d > -0.02 and d < 0.8 then 1 else 0 -- jaws shut
		if k > 0 then
			local from = mv.base.Position
			local to = CFrame.lookAt(from, at + Vector3.new(0, 1, 0))
			local reach = math.max(0, (at - from).Magnitude - 5)
			local lunge = mv.rel:ToObjectSpace(to * CFrame.new(0, 0, -reach))
			sway = sway:Lerp(lunge, k)
		end
	end
	local grow = 1 + ((s.model:GetAttribute("Done") :: number?) or 0) / 40
	mv.k = grow
	return sway
end

poses.jawUp = function(s, mv, f)
	mv.k = ease(mv.k, if s.shot > 0 then 0 else 0.26 + math.sin(f.t * 1.7) * 0.06 + s.power * 0.12, 16, f.dt)
	return CFrame.Angles(mv.k, 0, 0)
end

poses.jawDown = function(s, mv, f)
	mv.k = ease(mv.k, if s.shot > 0 then 0 else 0.22 + math.sin(f.t * 1.7) * 0.05 + s.power * 0.1, 16, f.dt)
	return CFrame.Angles(-mv.k, 0, 0)
end

poses.stone = function(s, mv, f)
	local lit = (s.gem[mv.n] or 0) > f.t
	mv.k = ease(mv.k, if lit then 1 else 0, 14, f.dt)
	local p = mv.parts[1]
	if p then
		p.Material = if mv.k > 0.4 then Enum.Material.Neon else Enum.Material.Glass
	end
	return CFrame.new(0, math.sin(f.t * 1.6 + mv.n) * 0.18 + mv.k * 0.9, 0)
		* CFrame.Angles(0, f.t * (0.5 + mv.k * 6), 0)
end

poses.vaultdoor = function(_, mv, f)
	mv.k = ease(mv.k, if f.state == "won" then 1 else 0, 1.3, f.dt)
	return CFrame.Angles(0, math.rad(-112) * mv.k, 0)
end

poses.wheel = function(s, mv, f)
	mv.k += (if f.state == "won" then 4 else s.power * 0.3) * f.dt
	return CFrame.Angles(0, 0, mv.k)
end

------------------------------ the kraken

poses.tentacle = function(_, mv, f)
	local dead = mv.model:GetAttribute("Dead") == true
	local want = if f.state == "on" and not dead then 1 else 0
	mv.k = ease(mv.k, want, if want == 1 then 2.4 else 1.8, f.dt)
	local seen = mv.k > 0.02
	show(mv, seen)
	return CFrame.new(0, -17 * (1 - mv.k), 0)
end

poses.joint = function(s, mv, f)
	local t = mv.parent :: Mover
	show(mv, t.k > 0.02)
	-- every joint bends a little more than the one below it; a slam throws the whole arm over
	local slam = t.model:GetAttribute("SlamAt")
	local bend, dir = 0.07 + 0.06 * math.sin(f.t * 1.4 + t.n * 1.9 - mv.n * 0.55), t.n * 1.3 + f.t * 0.25
	local to = t.model:GetAttribute("SlamTo")
	if type(slam) == "number" and typeof(to) == "Vector3" then
		local d = f.now - slam
		local k = if d < -1.1 or d > 1
			then 0
			elseif d < -0.18 then -(d + 1.1) / 0.92 * 0.45
			elseif d < 0 then -0.45 + (d + 0.18) / 0.18 * 1.45
			elseif d < 0.35 then 1
			else 1 - (d - 0.35) / 0.65
		if k ~= 0 then
			local flat = to - t.base.Position
			dir = math.atan2(flat.X, flat.Z)
			bend = if k > 0 then k * (if mv.n < 3 then 0.46 else 0.12) else k * 0.16
		end
	end
	local before: Mover? = nil
	for _, x in s.movers do
		if x.parent == t and x.n == mv.n - 1 then
			before = x
		end
	end
	local world = if before then before.cf * CFrame.new(0, 1.9, 0) else t.cf
	local axis = world.Rotation:Inverse() * Vector3.new(math.cos(dir), 0, -math.sin(dir))
	return mv.rel:ToObjectSpace(t.cf:ToObjectSpace(world * CFrame.fromAxisAngle(axis, bend)))
end

poses.kraken = function(s, mv, f)
	local want = if f.state == "on"
		then 0.55 + (((s.model:GetAttribute("Done") :: number?) or 0) / 5) * 0.45
		else 0
	mv.k = ease(mv.k, want, 1.5, f.dt)
	local d = mv.base:PointToObjectSpace(f.eye)
	return CFrame.new(0, mv.k * 4.4 - 1.4 + math.sin(f.t) * 0.2, 0)
		* CFrame.Angles(0, math.atan2(-d.X, -d.Z), 0)
end

poses.bell = function(s, mv, f)
	mv.k = math.max(0, mv.k - f.dt * 0.35)
	if s.power > 0.02 and s.power < 0.3 and f.state == "on" then
		mv.k = 1
	end
	return CFrame.Angles(math.sin(f.t * 7) * 0.7 * mv.k, 0, 0)
end

------------------------------ the mirrors: every figure copies the others, but one gets something wrong

local function odd(s: Site, mv: Mover): number
	return if s.model:GetAttribute("Odd") == mv.n then (s.model:GetAttribute("Twist") :: number?) or 0 else 0
end

poses.figure = function(s, mv, f)
	mv.k = ease(mv.k, if odd(s, mv) == 4 then math.pi else 0, 7, f.dt)
	return CFrame.new(math.sin(f.t * 1.1) * 0.35, 0, 0) * CFrame.Angles(0, mv.k, 0)
end

poses.armR = function(s, mv, f)
	mv.k = ease(mv.k, if odd(s, mv) == 1 then 2.7 else 0.1, 6, f.dt)
	return CFrame.Angles(0, 0, mv.k + math.sin(f.t * 1.1) * 0.08)
end

poses.armL = function(_, _, f)
	return CFrame.Angles(0, 0, -0.1 + math.sin(f.t * 1.1) * 0.08)
end

poses.skull = function(s, mv, f)
	local o = odd(s, mv)
	mv.k = ease(mv.k, if o == 2 then 0.75 else 0, 6, f.dt)
	for _, p in mv.parts do
		if p.Name == "Look" then
			p.Color = if o == 3 then Color3.fromRGB(255, 40, 30) else Color3.fromRGB(222, 218, 208)
		end
	end
	return CFrame.Angles(0, 0, mv.k)
end

------------------------------------------------------------------ one frame of one site

local moveParts: { BasePart } = {}
local moveTo: { CFrame } = {}

local function animate(s: Site, f: Frame_)
	local on = f.state == "on"
	s.power = ease(s.power, if on or f.state == "won" then 1 else 0, 1.6, f.dt)
	s.won = ease(s.won, if f.state == "won" then 1 else 0, 2, f.dt)
	s.next = f.dt
	s.spin += f.dt * (0.9 * s.power + (if f.state == "idle" then 0.05 else 0))
	for _, mv in s.movers do
		local pose = poses[mv.anim]
		local parent = if mv.parent then mv.parent.cf else ID
		mv.cf = parent * mv.rel * (if pose then pose(s, mv, f) else ID)
		if not mv.hidden then
			for i, p in mv.parts do
				table.insert(moveParts, p)
				table.insert(moveTo, mv.cf * mv.rels[i])
			end
		end
	end
	-- lamps
	local goal = (s.model:GetAttribute("Goal") :: number?) or 1
	local done = (s.model:GetAttribute("Done") :: number?) or 0
	local n = #s.slots
	for i, p in s.slots do
		local lit = f.state ~= "idle" and f.state ~= "rest" and done / goal >= i / n - 0.001
		p.Material = if lit then Enum.Material.Neon else Enum.Material.Glass
		p.Color = if lit then Color3.fromRGB(110, 230, 100) else Color3.fromRGB(70, 30, 26)
	end
	for i, p in s.bulbs do
		local lit = s.power > 0.3 and (math.floor(f.t * 5) + i) % 3 ~= 0
		p.Material = if lit then Enum.Material.Neon else Enum.Material.Glass
		p.Color = if lit then Color3.fromRGB(255, 214, 120) else Color3.fromRGB(90, 74, 50)
	end
end

------------------------------------------------------------------ sounds that go on

local LOOPS: { [string]: { any } } = {
	-- seconds between two plays, sound group, sound, volume, pitch while it runs
	hammer = { 2.2, "horror", "groan", 0.35, 1.2 },
	eyetree = { 5, "horror", "growl", 0.6, 0.6 },
	mammoth = { 7, "horror", "groan", 0.4, 0.7 },
	hook = { 6, "footsteps", "water", 0.8, 0.7 },
	walker = { 3, "world", "lightBuzz", 0.4, 0.8 },
	railgun = { 6, "horror", "groan", 0.3, 1 },
	worm = { 0.46, "footsteps", "metal", 1, 0.45 },
	ghosttrain = { 1.1, "footsteps", "metal", 0.8, 0.6 },
	geode = { 2.6, "world", "lightBuzz", 0.4, 1.8 },
	plant = { 5, "horror", "growl", 0.5, 1.5 },
	organ = { 7, "world", "windGust", 0.7, 0.9 },
	tesla = { 1.4, "world", "lightBuzz", 0.8, 0.8 },
	vault = { 0.7, "vehicles", "winch", 0.6, 1.7 },
	kraken = { 3, "footsteps", "water", 1, 0.5 },
	mirrors = { 6, "horror", "whispers", 0.6, 0.9 },
}

local function hum(s: Site, f: Frame_, far: number)
	if f.t < s.noteAt then
		return
	end
	local at = s.at.Position + Vector3.new(0, 4, 0)
	if s.name == "carousel" then
		-- asleep: a few notes now and then, so you find it
		s.note = s.note % #WALTZ + 1
		local on = f.state == "on"
		tone(at, WALTZ[s.note] + (if on then 0 else -5), if on then 0.6 else 0.3)
		s.noteAt = f.t + (if on then 0.27 elseif s.note % 6 == 0 then 6 else 0.55)
		return
	end
	local l = LOOPS[s.name]
	if not l then
		s.noteAt = f.t + 5
		return
	end
	local on = f.state == "on"
	s.noteAt = f.t + l[1] * (if on then 1 else 6) + math.random() * 0.1
	if on or far < 90 then
		local id = sound[l[2]][l[3]]
		if type(id) == "table" then
			id = id[math.random(#id)]
		end
		audio.play(id, at, l[4] * (if on then 1 else 0.5), l[5] * (0.95 + math.random() * 0.1), "world")
	end
end

------------------------------------------------------------------ effects sent by the server

local effects: { [string]: (Site, any, any) -> () } = {}

effects.start = function(s)
	local at = s.at.Position
	audio.play(sound.horror.stinger, at, 0.7, nil, "world")
	if s.name == "kraken" or s.name == "mammoth" or s.name == "eyetree" then
		audio.play(sound.horror.roar, at, 0.8, 0.8, "world")
	elseif s.name == "ghosttrain" then
		audio.play(sound.horror.seal, at, 0.8, 1.3, "world")
	end
	Title.show(Loc.t("surprise." .. s.name), Loc.t("surprise.do." .. s.name), Theme.Color.Amber, 3)
end

effects.won = function(s)
	local at = s.at.Position + Vector3.new(0, 6, 0)
	audio.play(sound.ui.levelup, nil, 0.9)
	sparks(at, 60, Color3.fromRGB(255, 210, 110))
	for i = 0, 3 do
		task.delay(
			i * 0.25,
			sparks,
			at + Vector3.new(math.random(-8, 8), math.random(2, 9), math.random(-8, 8)),
			30,
			Color3.fromHSV(math.random(), 0.6, 1)
		)
	end
	if s.name == "vault" then
		audio.play(sound.world.doorOpen, at, 1, 0.5, "world")
	elseif s.name == "well" then
		audio.play(sound.horror.whispers[2], at, 1, 1, "world")
	end
	Title.show(Loc.t("surprise.beaten"), Loc.t("surprise." .. s.name), Theme.Color.Green, 3)
end

effects.lost = function(s)
	audio.play(sound.horror.hit, s.at.Position, 0.5, 0.8, "world")
end

effects.hit = function(s, at: Vector3, n: number)
	if s.name == "hammer" then
		audio.play(sound.vehicles.crash, at, 1, 0.55, "explosion")
		audio.play(sound.horror.collapse, at, 0.6, 1.5, "world")
		dust(at, 34, 2.4)
	elseif s.name == "tesla" then
		local coil = s.model:FindFirstChild("Coil") :: BasePart?
		local from = if coil then coil.Position else s.at.Position + Vector3.new(0, 25, 0)
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2 + math.random() * 0.4
			local r = 6 + math.random() * 14
			bolt(from, s.at.Position + Vector3.new(math.cos(a) * r, 0.5, math.sin(a) * r), 0.35)
		end
		audio.play(sound.gunfire.sniper, from, 0.9, 1.6, "explosion")
		audio.play(sound.world.lightBuzz, from, 1, 1.4, "explosion")
	elseif s.name == "plant" then
		audio.play(sound.zombies.Walker.attack, at, 1, 0.5, "zombie")
		if n > 0 then
			vfx.blood(at)
		end
	end
end

effects.broken = function(s, n: number)
	for _, mv in s.movers do
		if mv.n == n and mv.model.Name == "Target" then
			local at = mv.cf.Position
			if s.name == "mammoth" then
				shards(at, Color3.fromRGB(180, 220, 238), Enum.Material.Ice, 16, 2.4)
				audio.play(sound.horror.rocks, at, 0.9, 1.6, "world")
			elseif s.name == "geode" then
				local core = mv.parts[1]
				shards(
					at + Vector3.new(0, 2, 0),
					core and core.Color or Color3.new(1, 0, 1),
					Enum.Material.Neon,
					12,
					1
				)
				tone(at, n * 3, 1)
				audio.play(sound.world.doorBreak, at, 0.7, 1.9, "world")
			elseif s.name == "eyetree" then
				vfx.blood(at)
				audio.play(sound.horror.scream, at, 0.6, 1.4, "world")
			else
				audio.play(sound.horror.roar, at, 0.8, 1.5, "world")
				dust(at + Vector3.new(0, 2, 0), 20, 2, Color3.fromRGB(90, 130, 140))
			end
		end
	end
end

effects.warn = function(s, at: Vector3, seconds: number)
	local r = if s.def.strike then s.def.strike.radius else s.def.slam.radius
	warning(at, r, seconds)
	if s.def.strike then
		dust(at + Vector3.new(0, 0.6, 0), 14, 1.6)
		audio.play(sound.horror.rocks, at, 0.7, 1.3, "world")
	end
end

effects.rise = function(_, at: Vector3)
	dust(at + Vector3.new(0, 1, 0), 60, 3.4)
	audio.play(sound.horror.collapse, at, 0.9, 1.2, "explosion")
	audio.play(sound.horror.roar, at, 1, 0.75, "zombie")
end

effects.slam = function(_, at: Vector3)
	dust(at + Vector3.new(0, 0.6, 0), 30, 2.4, Color3.fromRGB(110, 140, 146))
	audio.play(sound.vehicles.crash, at, 0.9, 0.6, "explosion")
end

effects.stomp = function(_, at: Vector3)
	dust(at + Vector3.new(0, 0.6, 0), 12, 2, Color3.fromRGB(220, 228, 236))
	audio.play(sound.vehicles.crash, at, 0.6, 0.8, "world")
end

effects.piece = function(_, at: Vector3)
	audio.play(sound.ui.levelup, at, 0.6, 1.4, "world")
	sparks(at + Vector3.new(0, 2, 0), 24, Color3.fromRGB(255, 190, 90))
end

effects.gun = function(s, at: Vector3, flight: number)
	s.shot = 1
	for _, mv in s.movers do
		if mv.anim == "barrel" then
			local muzzle = mv.cf * CFrame.new(0, 0, -24.5)
			vfx.muzzleFlash(muzzle, 6)
			dust(muzzle.Position, 40, 3, Color3.fromRGB(120, 116, 110))
			audio.play(sound.vehicles.cannon, muzzle.Position, 1, 0.6, "explosion")
			local p = ghost(Vector3.new(1.3, 1.3, 3), muzzle)
			p.Color, p.Material = Color3.fromRGB(70, 74, 60), Enum.Material.Metal
			local t0 = os.clock()
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				local k = (os.clock() - t0) / flight
				if k >= 1 then
					conn:Disconnect()
					p:Destroy()
					return
				end
				local pos = muzzle.Position:Lerp(at, k) + Vector3.new(0, math.sin(k * math.pi) * 26, 0)
				p.CFrame = CFrame.lookAt(pos, pos + (pos - p.Position) + Vector3.new(0, 0.001, 0))
			end)
		end
	end
end

effects.walkershot = function(s, at: Vector3, n: number)
	for _, mv in s.movers do
		if mv.anim == "gun" and mv.n == n then
			local from = mv.cf * CFrame.new(0, 0, -2.4)
			local tip = CFrame.lookAt(from.Position, at)
			vfx.muzzleFlash(tip, 1.6)
			vfx.tracer(tip.Position, at)
			audio.play(sound.vehicles.mg, tip.Position, 0.5, 0.9, "gun")
		end
	end
end

effects.cast = function(s)
	audio.play(sound.vehicles.winch, s.at.Position, 0.8, 1.2, "world")
	audio.play(sound.footsteps.water, s.at.Position, 1, 0.8, "world")
end

effects.bite = function(s)
	audio.play(sound.ui.headshot, nil, 1, 1.2)
	dust(s.at * Vector3.new(0, 1, 2), 18, 1.4, Color3.fromRGB(150, 190, 200))
end

effects.catch = function(s, n: number)
	audio.play(sound.footsteps.water, s.at.Position, 1, 0.5, "world")
	dust(s.at * Vector3.new(0, 1, 2), 30, 2, Color3.fromRGB(150, 190, 200))
	if n == 3 then
		audio.play(sound.horror.scream, s.at.Position, 0.8, 0.8, "world")
	end
end

effects.coin = function(s)
	local at = s.at * Vector3.new(0, 4.4, -3)
	tone(at, 19, 0.7)
	local p = ghost(Vector3.new(0.08, 0.5, 0.5), CFrame.new(at))
	p.Shape, p.Color, p.Material = Enum.PartType.Cylinder, Color3.fromRGB(240, 190, 70), Enum.Material.Metal
	TweenService:Create(p, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = CFrame.new(s.at * Vector3.new(0, 0, 0)) * CFrame.Angles(9, 4, 0),
	}):Play()
	task.delay(0.9, function()
		p:Destroy()
		audio.play(sound.footsteps.water, s.at.Position, 0.8, 1.4, "world")
	end)
end

effects.wish = function(s, id: string)
	local at = s.at * Vector3.new(0, 3.4, 0)
	if id == "horde" or id == "laugh" then
		audio.play(sound.horror.whispers[math.random(#sound.horror.whispers)], at, 1, nil, "world")
		dust(at, 40, 2.4, Color3.fromRGB(40, 60, 46))
	else
		audio.play(sound.ui.levelup, at, 0.7, 1.2, "world")
		sparks(at, 40, Color3.fromRGB(255, 214, 110))
	end
end

local function ring(s: Site, n: number)
	s.gem[n] = os.clock() + 0.45
	local at = s.at.Position + Vector3.new(0, 9, 0)
	tone(at, STONES[n], 1)
	tone(at, STONES[n] - 12, 0.6)
end

effects.tune = function(s, notes: { number }, gap: number)
	for i, n in notes do
		task.delay((i - 1) * gap, ring, s, n)
	end
end

effects.note = ring

effects.right = function(s, n: number?)
	audio.play(sound.ui.levelup, s.at.Position, 0.6, 1.3, "world")
	if n then
		local a = (n - 1) / 6 * math.pi * 2
		local at = s.at * Vector3.new(math.sin(a) * 10, 5, math.cos(a) * 10)
		shards(at, Color3.fromRGB(170, 170, 210), Enum.Material.Glass, 14, 0.9)
		audio.play(sound.world.doorBreak, at, 0.8, 1.7, "world")
	end
end

effects.wrong = function(s)
	audio.play(sound.horror.hit, s.at.Position, 0.9, 0.9, "world")
end

------------------------------------------------------------------ the panel and the marks

local function makePanel()
	local hud = me:WaitForChild("PlayerGui"):WaitForChild("HUD")
	panel = C.frame(hud, {
		Name = "SurprisePanel",
		Position = UDim2.fromOffset(16, 36),
		Size = UDim2.fromOffset(310, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Color.Black,
		BackgroundTransparency = 0.4,
		Visible = false,
	})
	Theme.applyScale(panel)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 7), UDim.new(0, 9)
	pad.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding, list.SortOrder = UDim.new(0, 4), Enum.SortOrder.LayoutOrder
	list.Parent = panel
	local function text(order: number, size: number, color: Color3, bold: boolean): TextLabel
		return C.label(panel, "", {
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order,
			TextSize = Theme.size(size),
			Font = Theme.font(bold),
			TextColor3 = color,
			TextWrapped = true,
			TextXAlignment = Loc.alignStart(),
		})
	end
	pTitle = text(1, 16, Theme.Color.Amber, true)
	pDo = text(2, 14, Theme.Color.Text, false)
	local back = C.frame(panel, {
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 6),
		BackgroundColor3 = Theme.Color.Steel,
		BackgroundTransparency = 0.5,
	})
	pFill = C.frame(
		back,
		{ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Color.Amber, BackgroundTransparency = 0 }
	)
	pTime = text(4, 13, Theme.Color.Text, true)
end

local function refresh(eye: Vector3)
	local best: Site?, bd = nil, cfg.fx.panel
	for _, s in sites do
		if s.model:GetAttribute("State") == "on" then
			local at = s.model:GetAttribute("WAt")
			local d = (eye - (if typeof(at) == "Vector3" then at else s.at.Position)).Magnitude
			if s.def.far then
				d -= s.def.far[2] -- the search goes far around
			end
			if d < bd then
				best, bd = s, d
			end
		end
	end
	panel.Visible = best ~= nil and (Workspace.CurrentCamera :: Camera):GetAttribute("Cinematic") ~= true
	if me:GetAttribute("SurpriseOn") ~= panel.Visible then
		me:SetAttribute("SurpriseOn", panel.Visible) -- MissionGuideController hides its card
	end
	if not best then
		return
	end
	local card = panel.Parent and panel.Parent:FindFirstChild("MissionCard")
	if card and card:IsA("GuiObject") then
		panel.Position, panel.Size = card.Position, card.Size
	end
	local s = best :: Site
	local m = s.model
	pTitle.Text = string.upper(Loc.t("surprise." .. s.name))
	local key = "surprise.do." .. s.name
	if s.name == "hook" then
		key = if m:GetAttribute("Bite")
			then "surprise.do.hook.pull"
			elseif m:GetAttribute("Cast") then "surprise.do.hook.wait"
			elseif m:GetAttribute("Catch") == 3 then "surprise.do.hook.beast"
			else key
	elseif s.def.kind == "gather" and m:GetAttribute("Ready") then
		key = if m:GetAttribute("Aim")
				or m:GetAttribute("Launch")
				or m:GetAttribute("WAt")
			then "surprise.do.watch"
			else "surprise.do.ready"
	elseif s.name == "organ" and m:GetAttribute("Ready") then
		key = "surprise.do.organ.play"
	elseif s.name == "mammoth" and m:GetAttribute("WAt") then
		key = "surprise.do.watch"
	end
	pDo.Text = Loc.t(key)
	pDo.TextColor3 = if m:GetAttribute("Bite") then Theme.Color.Red else Theme.Color.Text
	local goal = math.max(1, (m:GetAttribute("Goal") :: number?) or 1)
	local done = (m:GetAttribute("Done") :: number?) or 0
	pFill.Size = UDim2.fromScale(math.clamp(done / goal, 0, 1), 1)
	local ends = m:GetAttribute("Ends")
	local count = if goal <= 20
		then string.format("%d / %d", math.floor(done), goal)
		else string.format("%d%%", math.floor(done / goal * 100))
	if type(ends) == "number" then
		local left = math.max(0, math.ceil(ends - clock()))
		pTime.Text = string.format("%s   ·   %d:%02d", count, left // 60, left % 60)
	else
		pTime.Text = count
	end
end

-- the missing pieces: a mark you see through walls, with the distance
local function markPieces(eye: Vector3)
	for _, m in CollectionService:GetTagged("SurprisePiece") do
		if m:IsA("Model") and m.PrimaryPart and not pieceMarks[m] then
			local bb = Instance.new("BillboardGui")
			bb.Name, bb.AlwaysOnTop, bb.Size = "PieceMark", true, UDim2.fromOffset(150, 34)
			bb.StudsOffsetWorldSpace, bb.MaxDistance = Vector3.new(0, 5.4, 0), 260
			bb.Adornee = m.PrimaryPart
			local t = Instance.new("TextLabel")
			t.Name, t.Size, t.BackgroundTransparency = "Text", UDim2.fromScale(1, 1), 1
			t.Font, t.TextSize = Theme.font(true), 15
			t.TextColor3, t.TextStrokeTransparency = Theme.Color.Amber, 0.3
			t.Parent = bb
			bb.Parent = me:WaitForChild("PlayerGui")
			pieceMarks[m] = bb
		end
	end
	for m, bb in pieceMarks do
		if not m.Parent then
			bb:Destroy()
			pieceMarks[m] = nil
		else
			local t = bb:FindFirstChild("Text") :: TextLabel
			t.Text = "◆ "
				.. Loc.t("surprise.away", { n = math.floor((m:GetPivot().Position - eye).Magnitude) })
		end
	end
end

------------------------------------------------------------------

function SC:Start()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "SurpriseFx"
	fxFolder.Parent = Workspace
	task.spawn(makePanel)
	Net.on("SurpriseFx", function(id: string, what: string, a: any, b: any)
		local s, f = byId[id], effects[what]
		local cam = Workspace.CurrentCamera
		if s and f and cam and (cam.CFrame.Position - s.at.Position).Magnitude < cfg.fx.range * 1.5 then
			f(s, a, b)
		end
	end)
	CollectionService:GetInstanceRemovedSignal("Surprise"):Connect(unhook)

	local slow = 0
	RunService.Heartbeat:Connect(Profile.wrap("C/Surprises", function(dt: number)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local eye = cam.CFrame.Position
		slow += dt
		if slow > 0.2 then
			slow = 0
			-- models stream in and out: look again instead of trusting one signal
			for _, m in CollectionService:GetTagged("Surprise") do
				local s = sites[m :: Model]
				if
					s
					and s.movers[1]
					and not (s.movers[1].model:IsDescendantOf(Workspace) and (m :: Model).PrimaryPart)
				then
					unhook(m)
				elseif not s then
					hook(m)
				end
			end
			if panel then
				refresh(eye)
			end
			markPieces(eye)
		end
		table.clear(moveParts)
		table.clear(moveTo)
		local f: Frame_ = { t = os.clock(), now = clock(), dt = math.min(dt, 0.1), eye = eye, state = "" }
		for m, s in sites do
			local d = (eye - s.at.Position).Magnitude
			f.state = (m:GetAttribute("State") :: any) or "idle"
			if d > cfg.fx.range and not (f.state == "on" and d < cfg.fx.range * 2) then
				continue
			end
			hum(s, f, d)
			animate(s, f)
		end
		if #moveParts > 0 then
			Workspace:BulkMoveTo(moveParts, moveTo, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end))
end

return SC
