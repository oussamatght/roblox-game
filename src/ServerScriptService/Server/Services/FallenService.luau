--!strict
-- Phase E58: bodies on the ground around the wrecked places (Config/Wounds.fallen). Most are what they look like and
-- can be searched. Some only pretend: they get up when somebody comes too close, sooner if they run, later if they
-- crouch, and they grab whoever puts a hand in their pockets. A shot settles it. Server only; how a pretender lies,
-- twitches and gets up is animated by ZombieAnimController (attribute "Playing").
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Wounds = require(Shared.Logic.Wounds)
local Ruins = require(Shared.Logic.Ruins)
local LootLogic = require(Shared.Logic.Loot)
local Ecosystem = require(Shared.Logic.Ecosystem)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)
local Factory = require(ServerStorage.ModelFactory.Zombies)
local OpenGround = require(script.Parent.Parent.Lib.OpenGround)

local log = Logger.new("Fallen")
local FS = {}
FS.Deps = { "ZombieService", "VitalsService", "LootService", "WorldService" }

type Body = {
	site: string,
	at: Vector3,
	z: any?, -- a pretender
	model: Model?, -- a real corpse
	pad: BasePart?,
	gone: boolean,
}
local zs, vitals, loot: any
local bodies: { Body } = {}
local ready: { [string]: number } = {}
local rng = Random.new()
local folder: Folder
local running = false

function FS:Init(all)
	zs, vitals, loot = all.ZombieService, all.VitalsService, all.LootService
	local f = Instance.new("Folder")
	f.Name = "Fallen"
	f.Parent = Workspace
	folder = f
end

local function cfg(): any
	return Config.get("Wounds")
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function drop(b: Body)
	if b.gone then
		return
	end
	b.gone = true
	if b.pad then
		b.pad:Destroy()
	end
	if b.model then
		b.model:Destroy()
	end
	local i = table.find(bodies, b)
	if i then
		table.remove(bodies, i)
	end
end

-- it gets up: `prey` is hunted right away
local function rise(b: Body, prey: Player?)
	local z = b.z
	if b.gone or not z then
		return
	end
	z.extra.feign = nil
	b.z = nil
	drop(b)
	if z.state == "Dead" or not z.root.Parent then
		return
	end
	local f = cfg().fallen
	z.model:SetAttribute("Playing", nil)
	z.model:SetAttribute("Telegraph", "rise")
	z.busyUntil = os.clock() + f.rise
	local root = prey and rootOf(prey)
	if root then
		z.target, z.targetPos, z.lastSeenT = prey, root.Position, os.clock() + f.rise
		local flat = Vector3.new(root.Position.X - z.root.Position.X, 0, root.Position.Z - z.root.Position.Z)
		if flat.Magnitude > 0.5 then
			z.root.CFrame = CFrame.lookAt(z.root.Position, z.root.Position + flat)
		end
	end
	z.root.Anchored = false
	z.root.CanCollide = true
	local torso = z.model:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		torso.CanCollide = true
	end
	zs.setState(z, "Alert")
	task.delay(f.rise, function()
		if z.state ~= "Dead" then
			z.model:SetAttribute("Telegraph", nil)
			z.entity.lying = z.extra.wounds ~= nil and z.extra.wounds.stage == "crawl"
		end
	end)
end

-- E59: on a red night they notice you from further away
local function wakeful(): number
	return if Workspace:GetAttribute("BloodMoon") then Config.get("BloodMoon").bodies.range else 1
end

-- one look around of a pretender (called by the AI instead of thinking)
local function pretend(b: Body, near: { [Player]: number })
	return function(z: any, now: number)
		z.root.Anchored = true
		z.nextTick = now + 0.15
		if z.hp < z.maxHp then
			rise(b, z.target)
			return
		end
		for _, p in Players:GetPlayers() do
			local root = rootOf(p)
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			local close = false
			if root and hum and hum.Health > 0 then
				local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
				close = Wounds.notices(
					cfg(),
					(root.Position - z.root.Position).Magnitude / wakeful(),
					v.Magnitude,
					p:GetAttribute("Crouched") == true
				)
			end
			if not close then
				near[p] = nil
			elseif not near[p] then
				near[p] = now
			elseif now - near[p] >= cfg().fallen.patience then
				rise(b, p)
				return
			end
		end
	end
end

local function search(b: Body, p: Player)
	local root = rootOf(p)
	if b.gone or not root or (root.Position - b.at).Magnitude > 14 then
		return
	end
	if b.z then
		vitals.damage(p, cfg().fallen.grab, b.at, "zombie")
		Net.fire(p, "Notify", "body.grab")
		rise(b, p)
		return
	end
	local n = cfg().fallen.loot
	local tables = Config.get("LootTables")
	local got = {}
	for _, d in
		LootLogic.roll(tables.base, nil, rng:NextInteger(n[1], n[2]), function()
			return rng:NextNumber()
		end)
	do
		table.insert(got, loot.give(p, d))
	end
	Net.fire(p, "LootOpened", b.model, got)
	local pp = b.pad and b.pad:FindFirstChildOfClass("ProximityPrompt")
	if pp then
		pp:Destroy()
	end
	task.delay(cfg().fallen.stay, drop, b)
end

local function pad(at: Vector3): (BasePart, ProximityPrompt)
	local part = Instance.new("Part")
	part.Name, part.Size, part.Transparency = "BodySearch", Vector3.new(2, 1, 2), 1
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CFrame = CFrame.new(at + Vector3.new(0, 1, 0))
	part:SetAttribute("LocKey", "body.name")
	part:SetAttribute("ActionKey", "body.search")
	local pp = Instance.new("ProximityPrompt")
	pp.ObjectText, pp.ActionText, pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight =
		"", "", cfg().fallen.hold, 8, false
	pp.Parent = part
	CollectionService:AddTag(part, "Interactable")
	part.Parent = folder
	return part, pp
end

-- an infected flat on the ground, that will get up
local function layDown(z: any)
	z.model:SetAttribute("Playing", true)
	z.root.Anchored, z.root.CanCollide = true, false
	local torso = z.model:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		torso.CanCollide = false
	end
	z.entity.lying = true
end

-- E59: a dead infected gets up where it lies (red nights); opts = Zs.spawn options
function FS.raise(z: any, opts: { [string]: any }): boolean
	local turn = select(2, z.root.CFrame:ToEulerAnglesYXZ())
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { Workspace:FindFirstChild("Zombies") :: Instance, folder }
	local hit = Workspace:Raycast(z.root.Position + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), params)
	if not hit or not zs.recycle(z) then
		return false
	end
	opts.exact = true
	local up = zs.spawn(z.type, hit.Position, opts)
	if not up then
		return false
	end
	up.root.CFrame = CFrame.new(up.root.Position) * CFrame.Angles(0, turn, 0)
	up.extra.risen = true
	layDown(up)
	local b: Body = { site = "risen", at = hit.Position, z = up, model = nil, pad = nil, gone = false }
	table.insert(bodies, b)
	local at = os.clock() + 0.5
	up.extra.feign = function(_: any, now: number)
		up.nextTick = now + 0.1
		if now < at then
			return
		end
		local prey: Player?, near = nil, math.huge
		for _, p in Players:GetPlayers() do
			local root = rootOf(p)
			local d = if root then (root.Position - up.root.Position).Magnitude else math.huge
			if d < near then
				prey, near = p, d
			end
		end
		rise(b, prey)
	end
	return true
end

-- puts one body at `at`; world = whose infected lie here
function FS.place(site: string, at: Vector3, world: number?, alive: boolean): boolean
	local kinds = cfg().fallen.kinds
	local kind = kinds[rng:NextInteger(1, #kinds)]
	local zombies = Config.get("Zombies")
	local z: any, model: Model? = nil, nil
	if alive then
		z = zs.spawn(kind, at, { world = world })
		if not z then
			return false
		end
		z.root.CFrame *= CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		layDown(z)
	else
		local id = if world
			then Ecosystem.localType(Config.get("Ecosystems"), zombies, kind, world, rng:NextNumber()) or kind
			else kind
		local m = Factory.build(id, zombies[id], nil, rng)
		CollectionService:RemoveTag(m, "Zombie") -- nothing aims at it or counts it
		CollectionService:AddTag(m, "Walker") -- only posed
		m:SetAttribute("State", "Dead")
		m:SetAttribute("Health", 0)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			end
		end
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then
			hum:Destroy() -- a corpse does not think
		end
		local root = m.PrimaryPart :: BasePart
		root.Anchored = true
		m:PivotTo(
			CFrame.new(at + Vector3.new(0, 3 * zombies[id].scale, 0))
				* CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		)
		m.Parent = folder
		model = m
	end
	local part, pp = pad(at)
	local b: Body = { site = site, at = at, z = z, model = model, pad = part, gone = false }
	if z then
		z.extra.feign = pretend(b, {})
	end
	pp.Triggered:Connect(function(p)
		search(b, p)
	end)
	table.insert(bodies, b)
	return true
end

function FS.count(site: string?): (number, number)
	local all, alive = 0, 0
	for _, b in bodies do
		if not site or b.site == site then
			all += 1
			alive += if b.z then 1 else 0
		end
	end
	return all, alive
end

-- TEST: four bodies in front of a player, two of them pretend
function FS.test(p: Player): number
	local root = rootOf(p)
	if not root then
		return 0
	end
	local n = 0
	for i = 1, 4 do
		local at = OpenGround.near((root.CFrame * CFrame.new((i - 2.5) * 9, 0, -22)).Position, 4)
		n += if FS.place("test", at, zs.worldAt(at), i % 2 == 0) then 1 else 0
	end
	return n
end

-- TEST: the closest body that only pretends (or that is really dead)
function FS.closest(p: Player, alive: boolean): Vector3?
	local root = rootOf(p)
	local best, bestD = nil, math.huge
	for _, b in bodies do
		if (b.z ~= nil) == alive and root and (b.at - root.Position).Magnitude < bestD then
			best, bestD = b.at, (b.at - root.Position).Magnitude
		end
	end
	return best
end

local function stock(def: any, at: Vector3)
	local f = cfg().fallen
	for _ = 1, rng:NextInteger(f.count[1], f.count[2]) do
		if #bodies >= f.total then
			return
		end
		local a, r = rng:NextNumber(0, 6.28), rng:NextNumber(f.ring[1], f.ring[2])
		local spot = OpenGround.near(at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), 6)
		local alive = if Workspace:GetAttribute("BloodMoon")
			then Config.get("BloodMoon").bodies.alive
			else f.alive
		FS.place(def.id, spot, def.world, rng:NextNumber() < alive)
	end
end

local function distance(at: Vector3): number
	local best = math.huge
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if root then
			best = math.min(best, (root.Position - at).Magnitude)
		end
	end
	return best
end

function FS:Start()
	local places = Ruins.places(Config.get("Ruins"), Config.get("Zones"))
	running = true
	task.spawn(function()
		while running do
			local f = cfg().fallen
			local now = os.clock()
			for i = #bodies, 1, -1 do
				local b = bodies[i]
				if b.z and (b.z.state == "Dead" or not b.z.model.Parent) then
					b.z = nil
					drop(b) -- shot where it lay, or taken away
				elseif distance(b.at) > f.clear then
					if b.z then
						zs.despawn(b.z)
					end
					drop(b)
				end
			end
			for _, def in Config.get("Ruins").sites do
				if now >= (ready[def.id] or 0) and not Config.get("Ruins").kinds[def.kind].friends then
					local at = places[def.id]
					if distance(at) < f.wake then
						ready[def.id] = now + f.rest
						if FS.count(def.id) == 0 then
							local ok, err = pcall(stock, def, at)
							if not ok then
								log:error("%s: %s", def.id, tostring(err))
							end
						end
					end
				end
			end
			task.wait(2)
		end
	end)
	log:info("bodies lie at the wrecked places")
end

function FS:Destroy()
	running = false
	for i = #bodies, 1, -1 do
		drop(bodies[i])
	end
end

return FS
