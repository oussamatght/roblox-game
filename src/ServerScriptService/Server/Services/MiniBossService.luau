--!strict
-- Phase E44 (Phase 4): mini-boss lairs across every world (Config/MiniBosses). A lair sleeps until a player comes
-- close, then its mini-boss and a few of the world's ordinary infected appear on open ground at the place. Killing
-- the mini-boss pays everyone near (more the first time each player clears that lair, saved in the profile); the
-- lair then rests `respawn` seconds. A lair nobody is near for a while goes back to sleep (mob removed, no reward).
-- The mini-boss is never culled by SpawnDirector (its tier is not in Balance.cull.tiers); the guards are ordinary.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local OpenGround = require(script.Parent.Parent.Lib.OpenGround)

local log = Logger.new("MiniBoss")
local MB = {}
MB.Deps = { "ZombieService", "DataService", "EconomyService", "ProgressionService", "WorldService" }
MB.Slain = Signal.new() -- (lairId, players)

type Lair = {
	def: any,
	spot: Vector3?,
	z: any?, -- the living mini-boss
	guards: { any },
	readyAt: number,
	lonely: number, -- os.clock() since nobody is near (0 = someone is)
}

local zs, data, economy, progression: any
local lairs: { [string]: Lair } = {}
local conns: { any } = {}
local running = false

function MB:Init(all)
	zs, data, economy, progression =
		all.ZombieService, all.DataService, all.EconomyService, all.ProgressionService
end

local function cfg(): any
	return Config.get("MiniBosses")
end

-- where the lair stands: open ground near its place (underground places: the cavern floor below the point)
local function findSpot(def: any): Vector3?
	local base = Pois.get(def.poi)
	if not base then
		return nil
	end
	local off = def.offset or { 0, 0 }
	local at = base + Vector3.new(off[1], 0, off[2])
	if at.Y < -60 then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { Workspace:FindFirstChild("Zombies") :: Instance }
		local hit = Workspace:Raycast(at + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), params)
		return if hit then hit.Position else at
	end
	return OpenGround.near(at, cfg().groundSearch, { "Checkpoints", "UnderworldEntrances" })
end

local function aliveRoots(): { [Player]: Vector3 }
	local out = {}
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and root and hum.Health > 0 then
			out[p] = root.Position
		end
	end
	return out
end

local function nearest(roots: { [Player]: Vector3 }, at: Vector3): number
	local best = math.huge
	for _, pos in roots do
		best = math.min(best, (pos - at).Magnitude)
	end
	return best
end

local function clearGuards(l: Lair)
	for _, g in l.guards do
		if g.hp > 0 and g.state ~= "Dead" then
			zs.despawn(g)
		end
	end
	table.clear(l.guards)
end

local function wake(l: Lair, roots: { [Player]: Vector3 })
	local spot = l.spot :: Vector3
	local z = zs.spawn(l.def.mob, spot + Vector3.new(0, 3, 0), { exact = true, world = l.def.world })
	if not z then
		return
	end
	z.extra.lair = l.def.id
	l.z, l.lonely = z, 0
	for i = 1, cfg().guards do
		local a = (i / cfg().guards) * math.pi * 2
		local g = zs.spawn(
			"Walker",
			spot + Vector3.new(math.cos(a) * 9, 3, math.sin(a) * 9),
			{ world = l.def.world }
		)
		if g then
			table.insert(l.guards, g)
		end
	end
	for p, pos in roots do
		if (pos - spot).Magnitude <= cfg().sleepRange then
			Net.fire(p, "Notify", "mb.awake", { name = "zombie." .. l.def.mob })
		end
	end
	log:info("lair %s woke (%s)", l.def.id, l.def.mob)
end

local function sleep(l: Lair)
	if l.z and l.z.state ~= "Dead" then
		zs.despawn(l.z)
	end
	l.z, l.lonely = nil, 0
	clearGuards(l)
end

-- pays everyone near the dead mini-boss; the first clear of a lair is saved per player
local function slain(l: Lair, at: Vector3)
	local c = cfg()
	local paid = {}
	for p, pos in aliveRoots() do
		if (pos - at).Magnitude <= c.rewardRange then
			local prof = data.get(p)
			if prof then
				prof.story.lairs = prof.story.lairs or {}
				local first = not prof.story.lairs[l.def.id]
				prof.story.lairs[l.def.id] = true
				local credits = c.reward.credits + (if first then c.reward.first.credits else 0)
				local xp = c.reward.xp + (if first then c.reward.first.xp else 0)
				economy.add(p, "credits", credits, "miniboss")
				progression.addXp(p, xp, "miniboss")
				Net.fire(p, "Notify", "mb.slain", { name = "zombie." .. l.def.mob, credits = credits })
				table.insert(paid, p)
			end
		end
	end
	l.z = nil
	l.readyAt = os.clock() + c.respawn
	MB.Slain:Fire(l.def.id, paid)
	log:info("lair %s cleared (%d paid)", l.def.id, #paid)
end

local function step()
	local roots = aliveRoots()
	local now = os.clock()
	local c = cfg()
	for _, l in lairs do
		if not l.spot then
			continue
		end
		local d = nearest(roots, l.spot :: Vector3)
		if l.z then
			if d > c.sleepRange then
				if l.lonely == 0 then
					l.lonely = now
				elseif now - l.lonely >= c.sleepAfter then
					sleep(l)
				end
			else
				l.lonely = 0
			end
		elseif now >= l.readyAt and d <= c.wake then
			wake(l, roots)
		end
	end
end

function MB:Start()
	for _, def in cfg().lairs do
		lairs[def.id] = { def = def, spot = nil, z = nil, guards = {}, readyAt = 0, lonely = 0 }
	end
	table.insert(
		conns,
		zs.Died:Connect(function(z: any, _info: any)
			local id = z.extra and z.extra.lair
			local l = id and lairs[id]
			if l and l.z == z then
				slain(l, z.root.Position)
			end
		end)
	)
	running = true
	task.spawn(function()
		-- spots need the built world (open ground search); found once, after the world is in place
		for _, l in lairs do
			local ok, spot = pcall(findSpot, l.def)
			l.spot = if ok then spot else nil
			if not l.spot then
				log:warn("lair %s has no spot (%s)", l.def.id, tostring(l.def.poi))
			end
		end
		while running do
			task.wait(cfg().tick)
			local ok, err = pcall(step)
			if not ok then
				log:warn("step: %s", tostring(err))
			end
		end
	end)
end

-- Studio tests / admin
function MB.spotOf(id: string): Vector3?
	local l = lairs[id]
	return l and l.spot
end

function MB.state(id: string): string
	local l = lairs[id]
	if not l then
		return "unknown"
	end
	if l.z then
		return "awake"
	end
	return if os.clock() < l.readyAt then "resting" else "asleep"
end

function MB.mobOf(id: string): any
	local l = lairs[id]
	return l and l.z
end

function MB.reset(id: string)
	local l = lairs[id]
	if l then
		sleep(l)
		l.readyAt = 0
	end
end

-- lair markers for the map (only lairs whose spot was found)
function MB.markers(): { any }
	local out = {}
	for id, l in lairs do
		if l.spot then
			table.insert(out, { id = id, mob = l.def.mob, world = l.def.world, pos = l.spot })
		end
	end
	return out
end

function MB:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	for _, l in lairs do
		sleep(l)
	end
	table.clear(lairs)
end

return MB
