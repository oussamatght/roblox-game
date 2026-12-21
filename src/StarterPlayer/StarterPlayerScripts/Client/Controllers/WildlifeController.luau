--!strict
-- Phase E10: client-only wildlife (cosmetic, ~60 parts max). Crow flocks circle in the open zones and burst away
-- when someone comes close or fires nearby; rats scurry in Greywood and Iron Valley at night and flee from you.
-- Calls/squeaks use Config/Audio.world (crow, crowFlush, rat): PLACEHOLDER (silent) until ids are set.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Net = require(Shared.Net.Client)

local WL = {}
WL.Deps = { "AudioController" }
local audio: any
local me = Players.LocalPlayer
local rng = Random.new()

type Bird = {
	body: BasePart,
	wingL: BasePart,
	wingR: BasePart,
	phase: number,
	r: number,
	speed: number,
	flushDir: Vector3,
}
type Flock = { centre: Vector3, height: number, birds: { Bird }, flushed: number? }
type Rat = { body: BasePart, tail: BasePart, pos: Vector3, target: Vector3 }
local flocks: { Flock } = {}
local rats: { Rat } = {}
local nextFlock = 0
local folder: Folder

function WL:Init(all)
	audio = all.AudioController
end

local function part(name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.Color, p.Material = size, color, Enum.Material.SmoothPlastic
	p.Parent = folder
	return p
end

local function groundAt(p: Vector3): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, me.Character :: Instance }
	local hit = Workspace:Raycast(Vector3.new(p.X, p.Y + 60, p.Z), Vector3.new(0, -160, 0), params)
	return hit and hit.Position or nil
end

local function zoneOk(list: { string }): boolean
	local z = me:GetAttribute("Zone")
	return type(z) == "string" and table.find(list, z) ~= nil and not me:GetAttribute("Indoors")
end

local function spawnFlock(cfg: any, camPos: Vector3)
	local a = rng:NextNumber(0, math.pi * 2)
	local d = rng:NextNumber(cfg.spawnMin, cfg.spawnMax)
	local g = groundAt(camPos + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d))
	if not g then
		return
	end
	local f: Flock =
		{ centre = g, height = rng:NextNumber(cfg.height[1], cfg.height[2]), birds = {}, flushed = nil }
	local black = Color3.fromRGB(22, 22, 26)
	for _ = 1, cfg.perFlock do
		table.insert(f.birds, {
			body = part("Crow", Vector3.new(0.5, 0.4, 1.1), black),
			wingL = part("Wing", Vector3.new(1.1, 0.06, 0.55), black),
			wingR = part("Wing", Vector3.new(1.1, 0.06, 0.55), black),
			phase = rng:NextNumber(0, math.pi * 2),
			r = cfg.radius * rng:NextNumber(0.6, 1.3),
			speed = rng:NextNumber(0.5, 0.8) * (rng:NextNumber() < 0.5 and -1 or 1),
			flushDir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.6, 1), rng:NextNumber(-1, 1)).Unit,
		})
	end
	table.insert(flocks, f)
end

local function removeFlock(i: number)
	for _, b in flocks[i].birds do
		b.body:Destroy()
		b.wingL:Destroy()
		b.wingR:Destroy()
	end
	table.remove(flocks, i)
end

local function flush(f: Flock)
	if f.flushed then
		return
	end
	f.flushed = os.clock()
	audio.play(Config.get("Audio").world.crowFlush, f.centre + Vector3.new(0, f.height, 0), 0.8, nil, "world")
end

local moveParts: { BasePart } = {}
local moveCFs: { CFrame } = {}

local function updateFlocks(cfg: any, camPos: Vector3, now: number)
	if zoneOk(cfg.zones) and #flocks < cfg.flocks and now >= nextFlock then
		spawnFlock(cfg, camPos)
		nextFlock = now + 2
	end
	for i = #flocks, 1, -1 do
		local f = flocks[i]
		local flat = (f.centre - camPos) * Vector3.new(1, 0, 1)
		if flat.Magnitude > cfg.despawn or (f.flushed and now - f.flushed > 7) then
			removeFlock(i)
			if f.flushed then
				nextFlock = now + cfg.respawn
			end
			continue
		end
		if not f.flushed then
			for _, p in Players:GetPlayers() do
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r and ((r.Position - f.centre) * Vector3.new(1, 0, 1)).Magnitude < cfg.flushRange then
					flush(f)
				end
			end
			if math.random() < 0.004 then
				audio.play(
					Config.get("Audio").world.crow,
					f.centre + Vector3.new(0, f.height, 0),
					0.5,
					nil,
					"world"
				)
			end
		end
		for _, b in f.birds do
			local pos: Vector3
			local fwd: Vector3
			if f.flushed then
				local t = now - f.flushed
				local a = b.phase + now * b.speed
				pos = f.centre
					+ Vector3.new(math.cos(a) * b.r, f.height, math.sin(a) * b.r)
					+ b.flushDir * (t * 30)
				fwd = b.flushDir
			else
				local a = b.phase + now * b.speed
				pos = f.centre
					+ Vector3.new(
						math.cos(a) * b.r,
						f.height + math.sin(now * 0.7 + b.phase) * 1.5,
						math.sin(a) * b.r
					)
				fwd = Vector3.new(-math.sin(a), 0, math.cos(a)) * math.sign(b.speed)
			end
			local cf = CFrame.lookAt(pos, pos + fwd)
			local flap = math.sin(now * (f.flushed and 22 or 9) + b.phase) * 0.6
			table.insert(moveParts, b.body)
			table.insert(moveCFs, cf)
			table.insert(moveParts, b.wingL)
			table.insert(
				moveCFs,
				cf * CFrame.new(-0.25, 0.1, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(-0.55, 0, 0)
			)
			table.insert(moveParts, b.wingR)
			table.insert(
				moveCFs,
				cf * CFrame.new(0.25, 0.1, 0) * CFrame.Angles(0, 0, -flap) * CFrame.new(0.55, 0, 0)
			)
		end
	end
	-- Phase E12 perf: one batched move for every bird part instead of three CFrame writes per bird
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveCFs)
	end
end

local function night(): boolean
	local h = Lighting.ClockTime
	return h < 6 or h > 18.5
end

local function ratTarget(cfg: any, camPos: Vector3, awayFrom: Vector3?): Vector3?
	local a = rng:NextNumber(0, math.pi * 2)
	local dir = Vector3.new(math.cos(a), 0, math.sin(a))
	if awayFrom then
		local away = (camPos - awayFrom) * Vector3.new(1, 0, 1)
		if away.Magnitude > 0.1 then
			dir = (away.Unit + dir * 0.4).Unit
		end
	end
	return groundAt(camPos + dir * rng:NextNumber(cfg.range[1], cfg.range[2]))
end

local function updateRats(cfg: any, camPos: Vector3, dt: number)
	local active = zoneOk(cfg.zones) and (not cfg.nightOnly or night())
	if not active then
		for _, r in rats do
			r.body:Destroy()
			r.tail:Destroy()
		end
		table.clear(rats)
		return
	end
	while #rats < cfg.count do
		local at = ratTarget(cfg, camPos, nil)
		local to = at and ratTarget(cfg, camPos, nil)
		if not at or not to then
			break
		end
		local grey = Color3.fromRGB(70, 64, 60)
		table.insert(rats, {
			body = part("Rat", Vector3.new(0.45, 0.35, 0.9), grey),
			tail = part("Tail", Vector3.new(0.08, 0.08, 0.9), Color3.fromRGB(150, 110, 110)),
			pos = at,
			target = to,
		})
	end
	local myRoot = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, r in rats do
		if myRoot and (myRoot.Position - r.pos).Magnitude < cfg.flee then
			r.target = ratTarget(cfg, r.pos, myRoot.Position) or r.target
			if math.random() < 0.3 then
				audio.play(Config.get("Audio").world.rat, r.pos, 0.4, nil, "world")
			end
		end
		local to = (r.target - r.pos) * Vector3.new(1, 0, 1)
		if to.Magnitude < 1 or (r.pos - camPos).Magnitude > cfg.range[2] * 2 then
			r.target = ratTarget(cfg, camPos, nil) or r.target
		else
			local nextPos = r.pos + to.Unit * math.min(to.Magnitude, cfg.speed * dt)
			local g = groundAt(nextPos)
			if g and math.abs(g.Y - r.pos.Y) < 3 then
				r.pos = g
			else
				r.target = ratTarget(cfg, camPos, nil) or r.target
			end
			local cf =
				CFrame.lookAt(r.pos + Vector3.new(0, 0.18, 0), r.pos + Vector3.new(0, 0.18, 0) + to.Unit)
			r.body.CFrame = cf
			r.tail.CFrame = cf
				* CFrame.new(0, -0.05, 0.85)
				* CFrame.Angles(0, math.sin(os.clock() * 14) * 0.4, 0)
		end
	end
end

function WL:Start()
	local cfg = Config.get("Immersion")
	folder = Instance.new("Folder")
	folder.Name = "Wildlife"
	folder.Parent = Workspace
	-- gunfire flushes any flock within 60 studs of the shooter
	Net.on("ShotFx", function(_userId, _weaponId, origin)
		if typeof(origin) ~= "Vector3" then
			return
		end
		for _, f in flocks do
			if ((f.centre - origin) * Vector3.new(1, 0, 1)).Magnitude < 60 then
				flush(f)
			end
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(Profile.wrap("C/Wildlife", function(dt)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local now = os.clock()
		updateFlocks(cfg.crows, cam.CFrame.Position, now)
		acc += dt
		if acc >= 0.1 then
			updateRats(cfg.rats, cam.CFrame.Position, acc)
			acc = 0
		end
	end))
end

return WL
