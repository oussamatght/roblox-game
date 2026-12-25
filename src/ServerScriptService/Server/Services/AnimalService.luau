--!strict
-- Phase E71: the wild animal of every frontier (Config/Animals). It walks and grazes on its meadow, runs from anybody
-- who comes near too fast, and takes food from a calm player. Fed often enough it belongs to that player for good
-- (profile.story.animals); others still find it there and can tame their own. Its owner just climbs on.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Animals)
local Frontiers = require(Shared.Logic.Frontiers)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local Factory = require(ServerStorage.ModelFactory.Animals)

local log = Logger.new("Animal")
local AS = {}
AS.Deps = { "DataService", "EconomyService", "ProgressionService", "MountService", "WorldService" }
AS.Tamed = Signal.new() -- (player, kind)

type Wild = {
	kind: string,
	world: number,
	home: Vector3,
	model: Model,
	root: BasePart,
	at: Vector3,
	yaw: number,
	goal: Vector3?,
	waitUntil: number,
	fleeUntil: number,
	trust: { [Player]: { n: number, at: number } },
}
local data, economy, progression, mounts: any
local wild: { [string]: Wild } = {}
local seen: { [Player]: Vector3 } = {}
local speeds: { [Player]: number } = {}
local toldAt: { [Player]: number } = {}
local conns: { RBXScriptConnection } = {}
local running = false
local rng = Random.new()
local FLAT = Vector3.new(1, 0, 1)

function AS:Init(all)
	data, economy, progression, mounts =
		all.DataService, all.EconomyService, all.ProgressionService, all.MountService
end

local function cfg(): any
	return Config.get("Animals")
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude
local function floorAt(at: Vector3): Vector3
	local hit = Workspace:Raycast(Vector3.new(at.X, 60, at.Z), Vector3.new(0, -80, 0), ground)
	return Vector3.new(at.X, if hit then hit.Position.Y else 0, at.Z)
end

local function place(w: Wild)
	w.root.CFrame = CFrame.new(w.at + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, w.yaw, 0)
end

-- a new spot on the meadow, away from `from` when given
local function wander(w: Wild, from: Vector3?, dist: number?)
	local r = cfg().meadow.radius
	local at
	if from then
		local dir = (w.at - from) * FLAT
		dir = if dir.Magnitude > 0.5 then dir.Unit else Vector3.zAxis
		at = w.at + dir * (dist or r)
		if ((at - w.home) * FLAT).Magnitude > r then
			-- the fence of its habits: turn along the edge instead
			local side = Vector3.new(-dir.Z, 0, dir.X)
			at = w.home + ((w.at + side * (dist or r) - w.home) * FLAT).Unit * r * 0.8
		end
	else
		local a = rng:NextNumber(0, 6.28)
		at = w.home + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(4, r)
	end
	w.goal = at
	w.root:SetAttribute("Graze", nil)
end

local function tame(p: Player, w: Wild)
	local prof, c = data.get(p), cfg()
	if not prof or Logic.owns(c, prof.story, w.kind) then
		return
	end
	prof.story.animals = prof.story.animals or {}
	prof.story.animals[w.kind] = true -- before paying: never paid twice
	prof.story.mount = w.kind
	local pay = Logic.pay(c, w.world)
	economy.add(p, "credits", pay.credits, "animal")
	economy.add(p, "tokens", pay.tokens, "animal")
	progression.addXp(p, pay.xp, "animal")
	local n = Logic.count(c, prof.story)
	Net.fire(p, "Notify", "animal.tamed", { name = "animal." .. w.kind, credits = pay.credits, n = n })
	Net.fireAll("EcoFx", "burst", w.at + Vector3.new(0, 6, 0), 9, Color3.fromRGB(255, 140, 170))
	if n == #c.order then
		economy.add(p, "credits", c.reward.every.credits, "animal_all")
		economy.add(p, "tokens", c.reward.every.tokens, "animal_all")
		Net.fire(p, "Notify", "animal.all", { credits = c.reward.every.credits })
	end
	data.saveSoon(p)
	AS.Tamed:Fire(p, w.kind)
	log:info("%s tamed the %s", p.Name, w.kind)
	mounts.call(p, w.kind)
end

-- the prompt: feed it, or climb on when it is already yours
function AS.feed(p: Player, id: string): boolean
	local w, root, prof, c = wild[id], rootOf(p), data.get(p), cfg()
	if not w or not root or not prof or p:GetAttribute("Downed") or p:GetAttribute("Mount") then
		return false
	end
	if ((root.Position - w.at) * FLAT).Magnitude > c.tame.range + c.kinds[w.kind].length / 2 + 4 then
		return false
	end
	if Logic.owns(c, prof.story, w.kind) then
		return mounts.call(p, w.kind)
	end
	local now = os.clock()
	if now < w.fleeUntil then
		return false
	end
	local t = w.trust[p] or { n = 0, at = now }
	w.trust[p] = t
	t.n, t.at = t.n + 1, now
	Net.fireAll("AdventureFx", "feed", w.at)
	if t.n >= c.tame.feeds then
		w.trust[p] = nil
		tame(p, w)
		return true
	end
	Net.fire(p, "Notify", "animal.trust", { name = "animal." .. w.kind, n = t.n, total = c.tame.feeds })
	wander(w, root.Position, c.tame.back)
	return true
end

function AS.wild(id: string): Wild?
	return wild[id]
end

local function turn(w: Wild, to: number, k: number)
	local d = (to - w.yaw + math.pi) % (math.pi * 2) - math.pi
	w.yaw += d * k
end

local function step(w: Wild, dt: number, now: number)
	local c = cfg()
	local near, closest = math.huge, nil :: Player?
	for p in seen do
		local r = rootOf(p)
		if r then
			local d = ((r.Position - w.at) * FLAT).Magnitude
			if d < near then
				near, closest = d, p
			end
			local t = w.trust[p]
			if now >= w.fleeUntil and Logic.scares(c, d, speeds[p] or 0) and not p:GetAttribute("Mount") then
				w.fleeUntil = now + c.wild.flee
				wander(w, r.Position)
				if t then
					t.n = math.max(0, t.n - 1)
				end
				if now - (toldAt[p] or 0) > 6 then
					toldAt[p] = now
					Net.fire(p, "Notify", "animal.scared", { name = "animal." .. w.kind })
				end
			end
		end
	end
	if near > c.wild.active then
		return
	end
	for p, t in w.trust do
		if now - t.at > c.tame.forget then
			t.n, t.at = t.n - 1, now
		end
		if t.n <= 0 or not p.Parent then
			w.trust[p] = nil
		end
	end
	local goal = w.goal
	if goal then
		local to = (goal - w.at) * FLAT
		local speed = if now < w.fleeUntil then c.wild.run else c.wild.walk
		local go = math.min(to.Magnitude, speed * dt)
		if to.Magnitude < 0.6 then
			w.goal = nil
			w.waitUntil = now + rng:NextNumber(c.wild.rest[1], c.wild.rest[2])
			w.root:SetAttribute("Graze", rng:NextNumber() < 0.75 or nil)
		else
			turn(w, math.atan2(-to.X, -to.Z), math.min(1, c.gait.turn * dt))
			w.at = floorAt(w.at + to.Unit * go)
			place(w)
		end
	elseif closest and w.trust[closest] and near < 30 then
		-- it knows you: it looks at you and waits
		w.root:SetAttribute("Graze", nil)
		local r = rootOf(closest)
		if r then
			local to = r.Position - w.at
			turn(w, math.atan2(-to.X, -to.Z), math.min(1, 3 * dt))
			place(w)
		end
	elseif now >= w.waitUntil then
		wander(w)
	end
end

function AS:Start()
	local world = Workspace:FindFirstChild("World")
	local folder = world and world:FindFirstChild("Frontiers")
	if not folder then
		return
	end
	local c = cfg()
	local pack = Instance.new("Folder")
	pack.Name = "WildAnimals"
	pack.Parent = Workspace
	ground.FilterDescendantsInstances = { pack }
	for _, site in Config.get("Frontiers").sites do
		local kind = Logic.ofWorld(c, site.world)
		if not kind then
			continue
		end
		local x, z = Frontiers.toWorld(site, c.meadow.spot[1], c.meadow.spot[2])
		local m = Factory.build(kind, true)
		local home = floorAt(Vector3.new(x, 0, z))
		local w: Wild = {
			kind = kind,
			world = site.world,
			home = home,
			model = m,
			root = m.PrimaryPart :: BasePart,
			at = home,
			yaw = rng:NextNumber(0, 6.28),
			goal = nil,
			waitUntil = 0,
			fleeUntil = 0,
			trust = {},
		}
		place(w)
		m.Parent = pack
		wild[site.id] = w
		local call = Instance.new("Part")
		call.Name, call.Size, call.Transparency = "Call", Vector3.new(2, 2, 2), 1
		call.CanCollide, call.CanTouch, call.CanQuery, call.Massless = false, false, false, true
		call.CFrame = w.root.CFrame * CFrame.new(0, 3, -c.kinds[kind].length * 0.2)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = w.root, call, call
		call:SetAttribute("LocKey", "animal." .. kind)
		call:SetAttribute("ActionKey", "animal.do")
		local pp = Instance.new("ProximityPrompt")
		pp.ObjectText, pp.ActionText = "", ""
		pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight =
			c.tame.hold, c.tame.range + c.kinds[kind].length / 3, false
		pp.Parent = call
		call.Parent = m
		CollectionService:AddTag(call, "Interactable")
		table.insert(
			conns,
			pp.Triggered:Connect(function(p: Player)
				AS.feed(p, site.id)
			end)
		)
	end
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			seen[p], speeds[p], toldAt[p] = nil, nil, nil
			for _, w in wild do
				w.trust[p] = nil
			end
		end)
	)
	running = true
	task.spawn(function()
		while running do
			local dt = task.wait(c.wild.step)
			local now = os.clock()
			for _, p in Players:GetPlayers() do
				local r = rootOf(p)
				if r then
					local v = ((r.Position - (seen[p] or r.Position)) * FLAT).Magnitude / dt
					-- a teleport is not a run
					speeds[p] = if v > 120 then 0 else (speeds[p] or 0) * 0.4 + v * 0.6
					seen[p] = r.Position
				else
					seen[p] = nil
				end
			end
			for id, w in wild do
				local ok, err = pcall(step, w, dt, now)
				if not ok then
					log:error("%s: %s", id, tostring(err))
				end
			end
		end
	end)
	log:info("wild animals ready")
end

function AS:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	for _, w in wild do
		w.model:Destroy()
	end
	table.clear(wild)
end

return AS
