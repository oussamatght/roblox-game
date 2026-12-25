--!strict
-- In-engine films: camera keyframes from Config.Story.cutscenes (zone-relative, card, specimen showcase, or anchored on
-- a point), letterbox, subtitles, hold-to-skip (any key / button / tap, 1s). Hands the camera back to CameraController.
-- Phase E24 "real films": black fades between shots, a film grade + depth of field, a music cue, camera shake, effects
-- (explosion, fire, smoke, sparks, flare, flash, lightning) and actors (the world's infected, soldiers, survivors)
-- walking through the shot. Actors and effects exist only on this client, inside one folder that is removed after
-- each shot; they use built-in instances and procedural rigs (Shared/Models/Resident), no asset ids.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)
local Voice = require(Shared.UI.Voice)
local Resident = require(Shared.Models.Resident)
local MangaPage = require(Shared.UI.MangaPage)

local CS = {}
CS.Deps = { "CameraController", "UIController", "MainMenuController", "InputController" }
local camera, ui, menu, input: any
local playing = false

function CS:Init(all)
	camera, ui, menu, input =
		all.CameraController, all.UIController, all.MainMenuController, all.InputController
end

function CS.isPlaying(): boolean
	return playing
end

local function v3(t: { number }, origin: Vector3): Vector3
	return origin + Vector3.new(t[1], t[2], t[3])
end

local function rgb(t: { number }?, default: Color3): Color3
	return if t then Color3.fromRGB(t[1], t[2], t[3]) else default
end

type Fx = { kind: string, pos: Vector3, delay: number, color: Color3? }
type ActorSpec = { kind: string, n: number, from: Vector3, to: Vector3 }
type Shot = {
	card: boolean,
	from: Vector3,
	to: Vector3,
	look: Vector3,
	t: number,
	line: string,
	title: string?,
	caption: string?,
	voice: string?, -- loc key of the spoken line (Config/Voices)
	page: string?, -- E54: a manga page (Config/Manga) instead of a camera shot
	shake: number,
	fx: { Fx },
	actors: { ActorSpec },
	fall: boolean,
	clamp: boolean?, -- E30a: anchored shot: keep the camera on the subject's side of walls
}

-- the player's own keys for the how-to-play cards (AZERTY players see Z Q S D, M, ...)
local function keyArgs(): { [string]: any }
	local function k(action: string): string
		return input.pretty(input.keyFor(action))
	end
	return {
		move = k("MoveForward") .. " " .. k("MoveLeft") .. " " .. k("MoveBack") .. " " .. k("MoveRight"),
		sprint = k("Sprint"),
		reload = k("Reload"),
		interact = k("Interact"),
		ability = k("Ability"),
		map = k("Map"),
		missions = k("Missions"),
		flashlight = k("Flashlight"),
		medkit = k("Medkit"),
	}
end

-- E16: what a scene is about when it is not tied to a zone (boss reveals): where, who, how big. E24: which world.
type Ctx = { anchor: Vector3?, subject: string?, scale: number, world: number?, standIn: boolean? }

local function subjectName(subject: string?): string
	local z = subject and Config.get("Zombies")[subject]
	return if z then string.upper(Loc.t(z.nameKey)) else ""
end

local function zoneOfWorld(world: number): string?
	for id, z in Config.get("Zones") do
		if z.world == world then
			return id
		end
	end
	return nil
end

-- Config shots -> absolute camera moves and cards. "showcase" expands into one shot per specimen.
local function expand(def: any, ctx: Ctx, depth: number?): { Shot }
	local zones = Config.get("Zones")
	local out: { Shot } = {}
	local args = keyArgs()
	local world = def.world or ctx.world
	if world then
		args.n = world
		local ecoWorlds = Config.get("Ecosystems").worlds
		args.name = Loc.t(ecoWorlds[world].nameKey)
		args.next = world + 1
		args.nextName = if ecoWorlds[world + 1] then Loc.t(ecoWorlds[world + 1].nameKey) else ""
	end
	if ctx.subject then
		local z = Config.get("Zombies")[ctx.subject]
		args.boss = if z then Loc.t(z.nameKey) else ""
	end
	local function extras(shot: any, origin: Vector3, k: number): ({ Fx }, { ActorSpec })
		local fx: { Fx } = {}
		for _, f in shot.fx or {} do
			table.insert(fx, {
				kind = f.kind,
				pos = origin + Vector3.new(f.at[1] * k, f.at[2] * k, f.at[3] * k),
				delay = f.delay or 0,
				color = if f.color then rgb(f.color, Color3.new(1, 1, 1)) else nil,
			})
		end
		local actors: { ActorSpec } = {}
		for _, a in shot.actors or {} do
			table.insert(actors, {
				kind = a.kind,
				n = a.n,
				from = origin + Vector3.new(a.from[1] * k, a.from[2] * k, a.from[3] * k),
				to = origin + Vector3.new(a.to[1] * k, a.to[2] * k, a.to[3] * k),
			})
		end
		return fx, actors
	end
	for _, shot in def.shots do
		if shot.page then
			table.insert(out, {
				card = true, -- no camera, no set
				page = shot.page,
				from = Vector3.zero,
				to = Vector3.zero,
				look = Vector3.zero,
				t = shot.t,
				line = "",
				shake = 0,
				fx = {},
				actors = {},
				fall = false,
			})
		elseif shot.card then
			table.insert(out, {
				card = true,
				from = Vector3.zero,
				to = Vector3.zero,
				look = Vector3.zero,
				t = shot.t,
				line = Loc.t(shot.body, args),
				title = Loc.t(shot.card, args),
				voice = shot.body,
				shake = 0,
				fx = {},
				actors = {},
				fall = false,
			})
		elseif shot.arrival then
			-- E24: splice in the world's hand-made arrival shots
			local zid = world and zoneOfWorld(world)
			local sub = zid and Config.get("Story").cutscenes["arrive_" .. zid]
			if sub and (depth or 0) < 1 then
				for _, s in expand(sub, ctx, (depth or 0) + 1) do
					table.insert(out, s)
				end
			end
		elseif shot.anchor then
			-- E16 boss reveal: offsets from the boss, scaled by its size; "@subject" = the boss.
			-- E24: also the player's spot for world films (scale 1)
			local o = ctx.anchor or Vector3.zero
			local k = ctx.scale
			local function at(t: { number }): Vector3
				return o + Vector3.new(t[1] * k, t[2] * k, t[3] * k)
			end
			local line = if shot.line == "@subject" then "cs.boss." .. tostring(ctx.subject) else shot.line
			local title = if shot.title == "@subject"
				then subjectName(ctx.subject)
				elseif shot.title then string.upper(Loc.t(shot.title, args))
				else nil
			local fx, actors = extras(shot, o, k)
			table.insert(out, {
				card = false,
				from = at(shot.from),
				to = at(shot.to),
				look = at(shot.look),
				t = shot.t,
				line = if line then Loc.t(line, args) else "",
				voice = line,
				title = title,
				caption = Loc.t(shot.caption or "cs.boss.caption", args),
				shake = shot.shake or 0,
				fx = fx,
				actors = actors,
				fall = shot.fall == true,
				clamp = shot.free ~= true, -- free: a chapter's camera in the open, looking at a wall on purpose
			})
		elseif shot.showcase then
			local sc = Config.get("Story").showcase
			local zcfg = Config.get("Zombies")
			local o = Vector3.new(sc.origin[1], sc.origin[2], sc.origin[3])
			for i, id in sc.types do
				local zc = zcfg[id]
				if zc then
					local spot = o + Vector3.new((i - 1) * sc.spacing, 0, 0)
					local boss = zc.tier == "boss" or zc.tier == "miniboss"
					local cam = if boss then sc.bossCam else sc.cam
					local lookY = if boss then sc.bossLookY else sc.lookY
					local from = spot + Vector3.new(cam[1], cam[2], cam[3])
					table.insert(out, {
						card = false,
						from = from,
						to = spot + Vector3.new(-cam[1], cam[2] * 0.85, cam[3] * 0.8),
						look = spot + Vector3.new(0, lookY, 0),
						t = shot.t,
						line = Loc.t(zc.nameKey .. ".d"),
						title = string.upper(Loc.t(zc.nameKey)),
						caption = Loc.t("cs.intro.hall"),
						shake = 0,
						fx = {},
						actors = {},
						fall = false,
					})
				end
			end
		else
			local zid = shot.zone or def.zone
			local z = zones[zid]
			local origin = Vector3.new(z.center[1], z.altitude or 0, z.center[2]) -- E26: sky regions
			local fx, actors = extras(shot, origin, 1)
			table.insert(out, {
				card = false,
				from = v3(shot.from, origin),
				to = v3(shot.to, origin),
				look = v3(shot.look, origin),
				t = shot.t,
				line = Loc.t(shot.line, args),
				voice = shot.line,
				title = if shot.title then string.upper(Loc.t(shot.title)) else nil, -- E16 world arrivals
				caption = if shot.zone
					then (if (z.world or 0) == 0
						then Loc.t("zone.hub")
						else Loc.t("zone.world", { n = z.world })) .. " · " .. Loc.t(z.nameKey)
					else nil,
				shake = shot.shake or 0,
				fx = fx,
				actors = actors,
				fall = false,
			})
		end
	end
	return out
end

local function streamAround(pos: Vector3)
	task.spawn(function()
		pcall(function()
			Players.LocalPlayer:RequestStreamAroundAsync(pos, 2)
		end)
	end)
end

-- ===== E24 set: effects and actors (client only) =====
local set: Folder? = nil

local function rayParams(): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	if set then
		table.insert(skip, set)
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(skip, pl.Character)
		end
	end
	local zf = Workspace:FindFirstChild("Zombies")
	if zf then
		table.insert(skip, zf)
	end
	p.FilterDescendantsInstances = skip
	return p
end

local function ground(pos: Vector3): Vector3
	-- E30a: a short ray first, so effects of a scene indoors (easter eggs) land on the floor, not on the roof
	local params = rayParams()
	local near = Workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params)
	if near then
		return near.Position
	end
	local hit = Workspace:Raycast(pos + Vector3.new(0, 60, 0), Vector3.new(0, -200, 0), params)
	return if hit then hit.Position else pos
end

-- E30a: an anchored camera point pulled in front of the first wall between the subject and the camera (eggs hide
-- inside buildings; boss scenes happen beside them)
local function clampCam(look: Vector3, cam: Vector3): Vector3
	local dir = cam - look
	if dir.Magnitude < 0.5 then
		return cam
	end
	local hit = Workspace:Raycast(look, dir, rayParams())
	if hit then
		return look + dir.Unit * math.max(hit.Distance - 1.2, 1.5)
	end
	return cam
end

local function holder(parent: Instance, pos: Vector3, size: number?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.one * (size or 1)
	p.Position = pos
	p.Parent = parent
	return p
end

local shakeKick = 0 -- extra shake from explosions, decays

local function lightning(parent: Instance, base: Vector3)
	local top = base + Vector3.new(0, 160, 0)
	local pts = { top }
	for i = 1, 6 do
		local y = 160 - i * 160 / 7
		table.insert(pts, base + Vector3.new(math.random(-14, 14), y, math.random(-14, 14)))
	end
	table.insert(pts, base)
	local bolts: { BasePart } = {}
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local seg = Instance.new("Part")
		seg.Anchored, seg.CanCollide, seg.CanQuery, seg.CanTouch, seg.CastShadow =
			true, false, false, false, false
		seg.Material, seg.Color = Enum.Material.Neon, Color3.fromRGB(215, 230, 255)
		seg.Size = Vector3.new(0.7, 0.7, (b - a).Magnitude)
		seg.CFrame = CFrame.lookAt((a + b) / 2, b)
		seg.Parent = parent
		table.insert(bolts, seg)
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(200, 220, 255), 60, 10
	glow.Parent = bolts[#bolts]
	shakeKick = math.max(shakeKick, 0.5)
	task.delay(0.22, function()
		for _, s in bolts do
			s:Destroy()
		end
	end)
end

local function playFx(f: Fx)
	local parent = set
	if not parent or not parent.Parent then
		return
	end
	local pos = if f.kind == "flare"
			or f.kind == "flash"
			or f.kind == "sparks"
			or f.kind == "relic"
		then f.pos
		else ground(f.pos)
	if f.kind == "explosion" then
		local e = Instance.new("Explosion")
		e.Position = pos + Vector3.new(0, 2, 0)
		e.BlastPressure, e.BlastRadius, e.DestroyJointRadiusPercent = 0, 10, 0
		e.ExplosionType = Enum.ExplosionType.NoCraters
		e.Parent = parent
		local h = holder(parent, pos + Vector3.new(0, 3, 0))
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 160, 80), 50, 8
		light.Parent = h
		local fire = Instance.new("Fire")
		fire.Size, fire.Heat = 12, 18
		fire.Parent = h
		task.delay(0.35, function()
			light.Brightness = 2
		end)
		shakeKick = math.max(shakeKick, 1.2)
	elseif f.kind == "fire" then
		local h = holder(parent, pos + Vector3.new(0, 1, 0), 3)
		local fire = Instance.new("Fire")
		fire.Size, fire.Heat = 9, 14
		fire.Parent = h
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 150, 70), 30, 3
		light.Parent = h
		local smoke = Instance.new("Smoke")
		smoke.Color, smoke.Opacity, smoke.RiseVelocity, smoke.Size = Color3.fromRGB(40, 38, 36), 0.25, 6, 6
		smoke.Parent = h
	elseif f.kind == "smoke" then
		local h = holder(parent, pos + Vector3.new(0, 1, 0), 4)
		local smoke = Instance.new("Smoke")
		smoke.Color = f.color or Color3.fromRGB(90, 88, 85)
		smoke.Opacity, smoke.RiseVelocity, smoke.Size = 0.3, 3, 14
		smoke.Parent = h
	elseif f.kind == "sparks" then
		local h = holder(parent, pos)
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = f.color or Color3.fromRGB(255, 200, 110)
		sp.Parent = h
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 200, 120), 16, 2
		light.Parent = h
	elseif f.kind == "flare" then
		local h = holder(parent, pos, 1.6)
		h.Transparency, h.Material, h.Shape = 0, Enum.Material.Neon, Enum.PartType.Ball
		h.Color = f.color or Color3.fromRGB(255, 80, 60)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = h.Color, 60, 4
		light.Parent = h
		local smoke = Instance.new("Smoke")
		smoke.Color, smoke.Opacity, smoke.RiseVelocity, smoke.Size = h.Color, 0.15, 2, 4
		smoke.Parent = h
	elseif f.kind == "flash" then
		local h = holder(parent, pos)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = f.color or Color3.new(1, 1, 1), 60, 0
		light.Parent = h
		task.spawn(function()
			for _ = 1, 3 do
				light.Brightness = 9
				task.wait(0.08)
				light.Brightness = 0
				task.wait(0.14)
			end
			light.Brightness = 1.5
		end)
	elseif f.kind == "ring" then
		-- E30a: a shock ring that sweeps out along the ground and fades
		local color = f.color or Color3.fromRGB(255, 255, 255)
		local ring = holder(parent, pos + Vector3.new(0, 0.3, 0))
		ring.Shape, ring.Material, ring.Color, ring.Transparency =
			Enum.PartType.Cylinder, Enum.Material.Neon, color, 0.15
		ring.Size = Vector3.new(0.25, 2, 2)
		ring.CFrame = CFrame.new(ring.Position) * CFrame.Angles(0, 0, math.pi / 2)
		local info = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(ring, info, { Size = Vector3.new(0.25, 42, 42), Transparency = 1 }):Play()
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = color, 30, 4
		light.Parent = ring
		TweenService:Create(light, info, { Brightness = 0 }):Play()
	elseif f.kind == "beam" then
		-- E30a: a pillar of light that rises into the sky from the spot
		local color = f.color or Color3.fromRGB(190, 110, 255)
		local beam = holder(parent, pos)
		beam.Shape, beam.Material, beam.Color, beam.Transparency =
			Enum.PartType.Cylinder, Enum.Material.Neon, color, 0.45
		beam.Size = Vector3.new(0.2, 1.3, 1.3)
		local base = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
		beam.CFrame = base
		local info = TweenInfo.new(1.4, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		TweenService:Create(beam, info, {
			Size = Vector3.new(200, 1.3, 1.3),
			CFrame = base * CFrame.new(100, 0, 0),
		}):Play()
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = color, 40, 5
		light.Parent = holder(parent, pos + Vector3.new(0, 3, 0))
	elseif f.kind == "relic" then
		-- E30a: the found object, glowing, turning and bobbing in the shot (easter egg films)
		local color = f.color or Color3.fromRGB(255, 205, 80)
		local relic = Instance.new("Model")
		relic.Name = "Relic"
		local function piece(size: Vector3, offset: CFrame, mat: Enum.Material, shape: Enum.PartType?): Part
			local q = Instance.new("Part")
			q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch, q.CastShadow = true, false, false, false, false
			q.Size, q.Material, q.Color = size, mat, color
			if shape then
				q.Shape = shape
			end
			q.CFrame = CFrame.new(pos) * offset
			q.Parent = relic
			return q
		end
		local core = piece(Vector3.one * 0.9, CFrame.identity, Enum.Material.Neon, Enum.PartType.Ball)
		piece(
			Vector3.new(0.3, 2.2, 2.2),
			CFrame.Angles(0, 0, math.pi / 2),
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		for i = 1, 5 do
			local a = i * math.pi * 2 / 5
			piece(
				Vector3.new(0.22, 0.9, 0.22),
				CFrame.new(math.cos(a) * 1, 0.45, math.sin(a) * 1),
				Enum.Material.Neon
			)
		end
		relic.PrimaryPart = core
		relic.Parent = parent
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = color, 18, 3
		light.Parent = core
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = color
		sp.Parent = core
		task.spawn(function()
			local t0 = os.clock()
			while relic.Parent and parent.Parent do
				local t = os.clock() - t0
				relic:PivotTo(
					CFrame.new(pos + Vector3.new(0, math.sin(t * 2) * 0.35, 0))
						* CFrame.Angles(0.25, t * 1.6, 0)
				)
				task.wait()
			end
		end)
	elseif f.kind == "lightning" then
		lightning(parent, pos)
		task.delay(0.6, function()
			if parent.Parent then
				lightning(parent, pos + Vector3.new(6, 0, -4))
			end
		end)
	end
end

type Actor = {
	rig: Resident.Rig?,
	from: Vector3,
	to: Vector3,
	speed: number,
	phase: number,
	kind: string,
	body: Model?, -- H8: a copy of a player's own character
	high: number?, -- from its feet to its pivot
}

local function infectedLook(world: number?): any
	local eco = world and Config.get("Ecosystems").worlds[world]
	local tint = rgb(eco and eco.tint, Color3.fromRGB(150, 160, 140))
	local skin = tint:Lerp(Color3.fromRGB(120, 140, 110), 0.45)
	return {
		uniform = tint:Lerp(Color3.fromRGB(40, 38, 36), 0.6),
		vest = tint:Lerp(Color3.fromRGB(70, 50, 45), 0.55),
		skin = skin,
		hat = "",
	},
		rgb(eco and eco.glow, Color3.fromRGB(255, 170, 80))
end

local SOLDIER =
	{ uniform = Color3.fromRGB(86, 94, 70), vest = Color3.fromRGB(58, 64, 50), hat = "helmet", rifle = true }
local SKINS = { Color3.fromRGB(234, 192, 160), Color3.fromRGB(198, 146, 108), Color3.fromRGB(141, 95, 66) }

-- H8: in a story chapter the soldiers of a film are the people who play it: copies of their characters, with what they
-- wear and hold, walking with their own walk animation
local function team(parent: Instance, a: ActorSpec): { Actor }
	local out: { Actor } = {}
	local me = Players.LocalPlayer
	local dir = (a.to - a.from) * Vector3.new(1, 0, 1)
	local ahead = if dir.Magnitude > 0.1 then dir.Unit else Vector3.zAxis
	local side = ahead:Cross(Vector3.yAxis)
	local gap = Config.get("Story").film.actors.team
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local host = p:GetAttribute("ChapterHost")
		if not char or not host or host ~= me:GetAttribute("ChapterHost") then
			continue
		end
		local was = char.Archivable
		char.Archivable = true
		local body = char:Clone()
		char.Archivable = was
		local root = body:FindFirstChild("HumanoidRootPart")
		local hum = body:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not hum then
			body:Destroy()
			continue
		end
		local walk = body:FindFirstChild("walk", true)
		local anim = walk and walk:FindFirstChildWhichIsA("Animation")
		local id = if anim then anim.AnimationId else ""
		for _, d in body:GetDescendants() do
			if d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("Sound") or d:IsA("Light") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.CanCollide, d.CanQuery, d.CanTouch, d.LocalTransparencyModifier = false, false, false, 0
				if d ~= root and d.Transparency >= 1 and (d.Name == "Head" or d.Parent == body) then
					local real = char:FindFirstChild(d.Name)
					d.Transparency = if real and real:IsA("BasePart")
						then real.Transparency
						else d.Transparency
				end
			end
		end
		body.Name = "Actor"
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.EvaluateStateMachine = false
		root.Anchored = true
		local i = #out
		local off = side * (((i % 3) - 1) * gap * (if i == 0 then 0 else 1)) - ahead * (i * gap * 0.8)
		if i == 0 then
			off = Vector3.zero
		end
		local from, to = ground(a.from + off), ground(a.to + off)
		local high = hum.HipHeight + root.Size.Y / 2
		body:PivotTo(CFrame.lookAt(from, from + ahead) + Vector3.new(0, high, 0))
		body.Parent = parent
		if id ~= "" then
			local an = Instance.new("Animation")
			an.AnimationId = id
			local animator = (
				hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
			) :: Animator
			local ok, track = pcall(function()
				return animator:LoadAnimation(an)
			end)
			if ok then
				track.Looped = true
				track:Play(0)
			end
		end
		table.insert(out, {
			rig = nil,
			from = from,
			to = to,
			speed = 1,
			phase = 0,
			kind = a.kind,
			body = body,
			high = high,
		})
	end
	return out
end

local function spawnActors(specs: { ActorSpec }, world: number?, scale: number): { Actor }
	local out: { Actor } = {}
	local parent = set
	if not parent then
		return out
	end
	local film = Config.get("Story").film
	local rng = Random.new(#specs * 7919 + (world or 0))
	local count = 0
	for _, a in specs do
		if a.kind == "soldier" and Players.LocalPlayer:GetAttribute("Chapter") then
			local seen = team(parent, a)
			if #seen > 0 then
				table.move(seen, 1, #seen, #out + 1, out)
				count += #seen
				continue
			end
		end
		local dir = a.to - a.from
		local side = if dir.Magnitude > 0.1 then dir.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
		local spread = film.actors.spread * math.max(1, scale * 0.5)
		for i = 1, a.n do
			if count >= film.actors.max then
				break
			end
			count += 1
			local lateral = side * rng:NextNumber(-spread, spread) * (1 + i * 0.08)
			local back = (if dir.Magnitude > 0.1 then dir.Unit else Vector3.zAxis)
				* -rng:NextNumber(0, spread * 1.6)
			local from = ground(a.from + lateral + back)
			local to = ground(a.to + lateral + back * 0.4)
			local look: any
			local eyes: Color3? = nil
			if a.kind == "infected" then
				look, eyes = infectedLook(world)
			else
				look = table.clone(SOLDIER)
				if a.kind == "survivor" then
					look.uniform = Color3.fromRGB(
						rng:NextInteger(60, 140),
						rng:NextInteger(60, 120),
						rng:NextInteger(50, 110)
					)
					look.vest, look.hat, look.rifle =
						look.uniform:Lerp(Color3.new(0, 0, 0), 0.3), "cap", false
				end
				look.skin = SKINS[rng:NextInteger(1, #SKINS)]
			end
			local rig = Resident.build(parent, a.kind .. i, look)
			if eyes then
				-- glowing eyes in the world's colour
				for _, x in { -0.27, 0.27 } do
					local e = Instance.new("Part")
					e.Anchored, e.CanCollide, e.CanQuery, e.CanTouch, e.CastShadow =
						true, false, false, false, false
					e.Material, e.Color, e.Size = Enum.Material.Neon, eyes, Vector3.one * film.actors.eyes
					e.Parent = rig.model
					table.insert(rig.parts, e)
					table.insert(rig.joint, "head")
					table.insert(rig.offset, CFrame.new(x, 0.72, -0.61))
				end
			end
			table.insert(out, {
				rig = rig,
				from = from,
				to = to,
				speed = rng:NextNumber(0.8, 1.15),
				phase = rng:NextNumber(0, math.pi * 2),
				kind = a.kind,
			})
		end
	end
	return out
end

local function poseActors(actors: { Actor }, a: number, el: number)
	if #actors == 0 then
		return
	end
	local parts: { BasePart } = {}
	local cfs: { CFrame } = {}
	local stride = Config.get("Story").film.actors.stride
	for _, ac in actors do
		local p = math.clamp(a * ac.speed, 0, 1)
		local pos = ac.from:Lerp(ac.to, p)
		local dir = ac.to - ac.from
		local flat = Vector3.new(dir.X, 0, dir.Z)
		local facing = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		if ac.body then
			local at = pos + Vector3.new(0, ac.high or 3, 0)
			ac.body:PivotTo(CFrame.lookAt(at, at + facing))
			continue
		end
		local w = el * stride * ac.speed + ac.phase
		local swing = math.sin(w) * 0.6
		local rot: { [string]: CFrame }
		if ac.kind == "infected" then
			-- shamble: arms raised forward, lurching gait, head lolling
			rot = {
				root = CFrame.Angles(-0.12, 0, math.sin(w * 0.5) * 0.1),
				armL = CFrame.Angles(-1.35 + math.sin(w + 1) * 0.15, 0, 0.1),
				armR = CFrame.Angles(-1.25 + math.sin(w) * 0.15, 0, -0.1),
				legL = CFrame.Angles(swing * 0.7, 0, 0),
				legR = CFrame.Angles(-swing * 0.7, 0, 0),
				head = CFrame.Angles(0.2, 0, math.sin(w * 0.5) * 0.3),
			}
		else
			rot = {
				armL = CFrame.Angles(-swing * 0.5, 0, 0),
				armR = CFrame.Angles(-0.9, 0, 0),
				legL = CFrame.Angles(swing, 0, 0),
				legR = CFrame.Angles(-swing, 0, 0),
			}
		end
		local bob = math.abs(math.sin(w)) * 0.25
		local root = CFrame.lookAt(pos + Vector3.new(0, bob, 0), pos + Vector3.new(0, bob, 0) + facing)
		local rig = ac.rig :: Resident.Rig
		local list = Resident.solve(rig, root, rot)
		for i, part in rig.parts do
			table.insert(parts, part)
			table.insert(cfs, list[i])
		end
	end
	Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- replays: a stand-in for the boss (the real one is not there), scaled to its size, which can fall over
local function standIn(at: Vector3, subject: string?, scale: number, world: number?): Model?
	local parent = set
	if not parent then
		return nil
	end
	local look, eyes = infectedLook(world)
	local rig = Resident.build(parent, "StandIn", look)
	for _, x in { -0.27, 0.27 } do
		local e = Instance.new("Part")
		e.Anchored, e.CanCollide, e.CanQuery, e.CanTouch = true, false, false, false
		e.Material, e.Color, e.Size = Enum.Material.Neon, eyes, Vector3.one * 0.2
		e.Parent = rig.model
		table.insert(rig.parts, e)
		table.insert(rig.joint, "head")
		table.insert(rig.offset, CFrame.new(x, 0.72, -0.61))
	end
	local cam = Workspace.CurrentCamera
	local base = ground(at)
	local toward = if cam
		then Vector3.new(cam.CFrame.Position.X, base.Y, cam.CFrame.Position.Z)
		else base - Vector3.zAxis
	local list = Resident.solve(rig, CFrame.lookAt(base, toward), {
		armL = CFrame.Angles(-1.4, 0, 0.3),
		armR = CFrame.Angles(-1.4, 0, -0.3),
	})
	Workspace:BulkMoveTo(rig.parts, list, Enum.BulkMoveMode.FireCFrameChanged)
	rig.model.WorldPivot = CFrame.lookAt(base, toward) -- scale and fall around the feet
	rig.model:ScaleTo(math.max(1, scale * 1.6))
	rig.model.Name = "StandIn_" .. tostring(subject)
	return rig.model
end

-- ===== film look =====
local function grade(on: boolean)
	local f = Config.get("Story").film
	local cc = Lighting:FindFirstChild("FilmGrade")
	local dof = Lighting:FindFirstChild("FilmFocus")
	if not on then
		if cc then
			cc:Destroy()
		end
		if dof then
			dof:Destroy()
		end
		return
	end
	if not cc then
		local c = Instance.new("ColorCorrectionEffect")
		c.Name = "FilmGrade"
		c.Contrast, c.Saturation, c.Brightness = f.grade.contrast, f.grade.saturation, f.grade.brightness
		c.TintColor = rgb(f.grade.tint, Color3.new(1, 1, 1))
		c.Parent = Lighting
	end
	if not dof then
		local d = Instance.new("DepthOfFieldEffect")
		d.Name = "FilmFocus"
		d.FarIntensity, d.NearIntensity = f.focus.far, f.focus.near
		d.FocusDistance, d.InFocusRadius = f.focus.focusDistance, f.focus.inFocusRadius
		d.Parent = Lighting
	end
end

function CS.play(id: string, anchor: Vector3?, subject: string?, scale: number?, opts: any?)
	local def = Config.get("Story").cutscenes[id]
	if not def or playing then
		return
	end
	playing = true
	ui.close()
	local o = opts or {}
	local ctx: Ctx = {
		anchor = anchor,
		subject = subject,
		scale = scale or 1,
		world = o.world,
		standIn = o.standIn == true,
	}
	local shots = expand(def, ctx)
	for _, sh in shots do
		if sh.clamp then
			sh.from, sh.to = clampCam(sh.look, sh.from), clampCam(sh.look, sh.to)
		end
	end
	local film = Config.get("Story").film
	-- E15b: hide the HUD and every other screen while the film plays; restored afterwards
	local hidden: { ScreenGui } = {}
	for _, g in Players.LocalPlayer:WaitForChild("PlayerGui"):GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
	Players.LocalPlayer:SetAttribute("FilmMusic", def.music) -- MusicController plays this layer while set
	grade(true)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ResetOnSpawn = "Cutscene", true, 50, false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- E24: full-screen black used for the fades (under the letterbox and the text)
	local black = C.frame(gui, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Color.Black,
		ZIndex = 0,
	})
	C.frame(
		gui,
		{ Size = UDim2.new(1, 0, 0.11, 0), BackgroundTransparency = 0, BackgroundColor3 = Theme.Color.Black }
	)
	C.frame(gui, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0.11, 0),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Color.Black,
	})
	local sub = C.label(gui, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(0.84, 0, 0, 68),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(20),
		TextStrokeTransparency = 0.35,
		TextWrapped = true,
	})
	-- location / specimen caption (top-left, under the letterbox)
	local caption = C.label(gui, "", {
		Position = UDim2.new(0, 24, 0.11, 10),
		Size = UDim2.fromOffset(520, 22),
		TextSize = Theme.size(15),
		TextColor3 = Theme.Color.Amber,
		Font = Theme.font(true),
		TextStrokeTransparency = 0.3,
	})
	local title = C.label(gui, "", {
		Position = UDim2.new(0, 24, 0.11, 34),
		Size = UDim2.fromOffset(620, 40),
		TextSize = Theme.size(32),
		Font = Theme.font(true),
		TextStrokeTransparency = 0.2,
	})
	-- full-screen text card
	local card = C.frame(gui, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Color.Black,
		Visible = false,
	})
	local cardTitle = C.label(card, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.new(0.8, 0, 0, 56),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(40),
		TextColor3 = Theme.Color.Amber,
		Font = Theme.font(true),
	})
	local cardBody = C.label(card, "", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromScale(0.62, 0.36),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = Theme.size(22),
		TextWrapped = true,
	})
	local skipLbl = C.label(gui, Loc.t("cs.skip"), {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 14),
		Size = UDim2.fromOffset(220, 24),
		TextColor3 = Theme.Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right, -- rtl-ok: corner hint
	})
	local skipBar = C.progress(
		skipLbl,
		0,
		Theme.Color.Amber,
		{ AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1.3), Size = UDim2.new(1, 0, 0, 3) }
	)
	local holding, held = false, 0
	local c1 = UserInputService.InputBegan:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.MouseMovement then
			holding = true
		end
	end)
	local c2 = UserInputService.InputEnded:Connect(function()
		holding = false
	end)
	camera.setUiOpen(true, "film")
	camera.setOverride(true)
	local skipped = false
	local cam = Workspace.CurrentCamera
	-- E48: and the lines without a recording are spoken by the engine: have the first ones ready
	local spokenKeys = {}
	for _, s in shots do
		if s.voice then
			table.insert(spokenKeys, s.voice)
		end
	end
	local pages: { string } = {}
	for _, s in shots do
		if s.page then
			table.insert(pages, s.page)
			for _, p in Config.get("Manga").pages[s.page].panels do
				table.insert(spokenKeys, p.line)
			end
		end
	end
	MangaPage.prepare(pages)
	Voice.prepare(spokenKeys)
	-- hold any key for 1 s: fills the bar, true when it is full
	local function skipStep(dt: number): boolean
		held = holding and held + dt or 0
		local fill = skipBar:FindFirstChild("Fill") :: Frame
		fill.Size = UDim2.fromScale(math.clamp(held, 0, 1), 1)
		return held >= 1
	end
	-- load the first places before the film starts
	for i = 1, math.min(2, #shots) do
		if not shots[i].card then
			streamAround(shots[i].to)
		end
	end
	for index, shot in shots do
		if skipped then
			break
		end
		-- stream the next camera shot's area while this one plays
		for j = index + 1, #shots do
			if not shots[j].card then
				streamAround(shots[j].to)
				-- behind a title card the camera already stands where the next shot begins: the engine needs a few
				-- seconds to light a place it has not shown yet
				if (shot.card or shot.page) and cam and not shots[j].page then
					cam.CFrame = CFrame.lookAt(shots[j].from, shots[j].look)
				end
				break
			end
		end
		if shot.page then
			skipped = MangaPage.play(shot.page, skipStep, skipLbl)
			continue
		end
		card.Visible = shot.card
		if shot.card then
			cardTitle.Text, cardBody.Text = shot.title or "", shot.line
			sub.Text, caption.Text, title.Text = "", "", ""
		else
			sub.Text = shot.line
			caption.Text = shot.caption or ""
			title.Text = shot.title or ""
		end
		-- E24 set for this shot
		local folder = Instance.new("Folder")
		folder.Name = "FilmSet"
		folder.Parent = Workspace
		set = folder
		shakeKick = 0
		local actors: { Actor } = {}
		local boss: Model? = nil
		if not shot.card then
			actors = spawnActors(shot.actors, ctx.world or def.world, 1)
			for _, f in shot.fx do
				task.delay(f.delay, function()
					if set == folder then
						playFx(f)
					end
				end)
			end
			if ctx.standIn and ctx.anchor then
				boss = standIn(ctx.anchor, ctx.subject, ctx.scale, ctx.world)
			end
		end
		-- E15b: narration; a shot lasts at least as long as its spoken line
		local spoken = shot.voice and Voice.say(shot.voice) or nil
		local length = math.max(shot.t, (spoken or 0) + 0.3)
		local t0 = os.clock()
		local bossPivot = boss and boss:GetPivot()
		while os.clock() - t0 < length do
			local dt = RunService.RenderStepped:Wait()
			local el = os.clock() - t0
			if not shot.card then
				local a = math.clamp(el / length, 0, 1)
				local s = a * a * (3 - 2 * a)
				if cam then
					local cf = CFrame.lookAt(shot.from:Lerp(shot.to, s), shot.look)
					local amp = shot.shake + shakeKick
					if amp > 0 then
						local f = film.shake.frequency
						cf *= CFrame.Angles(
							math.noise(el * f, 1.3) * amp * 0.05,
							math.noise(el * f, 7.1) * amp * 0.05,
							math.noise(el * f, 3.7) * amp * 0.03
						)
					end
					cam.CFrame = cf
				end
				shakeKick = math.max(0, shakeKick - dt * film.shake.decay)
				poseActors(actors, a, el)
				if boss and bossPivot and shot.fall then
					local k = math.clamp(el / 1.2, 0, 1)
					boss:PivotTo(bossPivot * CFrame.Angles(k * k * math.rad(85), 0, 0))
				end
				-- fade in at the start of a camera shot, out at its end
				local fin = math.clamp(1 - el / film.fade, 0, 1)
				local fout = math.clamp(1 - (length - el) / film.fade, 0, 1)
				black.BackgroundTransparency = 1 - math.max(fin, fout)
			end
			if skipStep(dt) then
				skipped = true
				break
			end
		end
		set = nil
		Debris:AddItem(folder, 0)
	end
	Voice.stop()
	c1:Disconnect()
	c2:Disconnect()
	gui:Destroy()
	grade(false)
	Players.LocalPlayer:SetAttribute("FilmMusic", nil)
	for _, g in hidden do
		if g.Parent then
			g.Enabled = true
		end
	end
	camera.setOverride(false)
	camera.setUiOpen(false, "film")
	playing = false
end

function CS:Start()
	Net.on("Cutscene", function(id: string, anchor: Vector3?, subject: string?, scale: number?, opts: any?)
		task.spawn(function()
			-- Phase E12: the intro (and any cutscene) waits until the player leaves the main menu
			while menu.isOpen() do
				menu.Closed:Wait()
			end
			-- E24: a second film waits for the one playing (boss_down then victory)
			while playing do
				task.wait(0.25)
			end
			CS.play(id, anchor, subject, scale, opts)
		end)
	end)
end

return CS
