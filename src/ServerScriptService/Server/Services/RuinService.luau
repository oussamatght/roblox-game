--!strict
-- Phase E51: life in the wrecked places of Config/Ruins.
--   nests   : the infected of a village rise in waves when somebody comes; killing them all clears it for a while
--   camps   : a gang (HumanService) holds the place; it comes back later
--   havens  : survivors stand guard; the prompt at the fire asks two of them to come along
-- First visits and clears pay everybody near. Objective kinds of the mission purge_<world>: recruit, purge, rout.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Ruins)
local Frontiers = require(Shared.Logic.Frontiers)
local Humans = require(Shared.Logic.Humans)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local OpenGround = require(script.Parent.Parent.Lib.OpenGround)

local log = Logger.new("Ruin")
local RS = {}
RS.Deps = {
	"ZombieService",
	"HumanService",
	"MissionService",
	"EconomyService",
	"ProgressionService",
	"DataService",
	"WorldService",
}
RS.Cleared = Signal.new() -- (siteId, players)

type Site = {
	def: any,
	kind: any,
	at: Vector3,
	awake: boolean,
	spawned: number,
	slain: number,
	mobs: { any },
	people: { any },
	nextWave: number,
	readyAt: number,
	lonely: number,
}
local zs, humans, missions, economy, progression, data: any
local sites: { [string]: Site } = {}
local conns: { any } = {}
local running = false
local rng = Random.new()

function RS:Init(all)
	zs, humans, missions = all.ZombieService, all.HumanService, all.MissionService
	economy, progression, data = all.EconomyService, all.ProgressionService, all.DataService
end

local function cfg(): any
	return Config.get("Ruins")
end

function RS.site(id: string): Site?
	return sites[id]
end

-- every place: the old ones and (E67) the villages and camps of the frontiers
local function defs(): { any }
	local out = table.clone(cfg().sites)
	for _, d in Frontiers.ruins(Config.get("Frontiers")) do
		table.insert(out, d)
	end
	return out
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function near(at: Vector3, r: number): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if root and (root.Position - at).Magnitude <= r then
			table.insert(out, p)
		end
	end
	return out
end

local function nearest(at: Vector3): number
	local best = math.huge
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if root then
			best = math.min(best, (root.Position - at).Magnitude)
		end
	end
	return best
end

local function pay(p: Player, r: any, world: number)
	local extra = cfg().reward.perWorld * (world - 1)
	economy.add(p, "credits", r.credits + extra, "ruin")
	progression.addXp(p, r.xp + extra, "ruin")
end

-- first visit: saved in the profile
local function discover(s: Site)
	for _, p in near(s.at, cfg().nest.inside) do
		local prof = data.get(p)
		if prof then
			prof.story.ruins = prof.story.ruins or {}
			if not prof.story.ruins[s.def.id] then
				prof.story.ruins[s.def.id] = true
				local n = 0
				for _ in prof.story.ruins do
					n += 1
				end
				pay(p, cfg().reward.found, s.def.world)
				Net.fire(p, "Notify", "ruin.found", { name = "ruin." .. s.def.kind, n = n, total = #defs() })
			end
		end
	end
end

local function cleared(s: Site, event: string)
	s.awake, s.readyAt = false, os.clock() + cfg().nest.rest
	local paid = near(s.at, cfg().reward.range)
	for _, p in paid do
		pay(p, cfg().reward.clear, s.def.world)
		Net.fire(
			p,
			"Notify",
			if event == "rout" then "ruin.routed" else "ruin.cleared",
			{ name = "ruin." .. s.def.kind }
		)
		local run = missions.runOf(p)
		if run then
			missions.feed(run, { kind = event, id = s.def.id })
		end
	end
	RS.Cleared:Fire(s.def.id, paid)
	log:info("%s %s", s.def.id, event)
end

local function ground(at: Vector3): Vector3
	return OpenGround.near(at, 6)
end

------------------------------------------------------------------------------------------------- nests
local KINDS = { "Walker", "Walker", "Runner", "Walker", "Crawler", "Runner", "Bloater" }
local function nest(s: Site, d: number, now: number)
	local n = cfg().nest
	if not s.awake then
		if d < n.wake and now >= s.readyAt then
			s.awake, s.spawned, s.slain, s.lonely, s.nextWave = true, 0, 0, 0, now
			table.clear(s.mobs)
			for _, p in near(s.at, n.wake) do
				Net.fire(p, "Notify", "ruin.nest", { name = "ruin." .. s.def.kind, n = s.kind.crowd })
			end
		end
		return
	end
	local alive = 0
	for i = #s.mobs, 1, -1 do
		local z = s.mobs[i]
		if z.state == "Dead" then
			table.remove(s.mobs, i)
		elseif not z.model.Parent then
			-- fell out of the world or was taken away: it may rise again
			table.remove(s.mobs, i)
			s.spawned -= 1
		else
			alive += 1
		end
	end
	if s.slain >= s.kind.crowd then
		cleared(s, "purge")
		return
	end
	s.lonely = if d > n.sleepRange then s.lonely + 1 else 0
	if s.lonely > n.sleepAfter then
		s.awake = false
		for _, z in s.mobs do
			if z.state ~= "Dead" then
				zs.despawn(z)
			end
		end
		table.clear(s.mobs)
		return
	end
	if now >= s.nextWave and d < n.sleepRange then
		s.nextWave = now + n.every
		-- s.spawned counts everything that ever rose; killed ones stay counted
		for _ = 1, Logic.nestWave(cfg(), s.kind.crowd, s.spawned, alive) do
			local a, r = rng:NextNumber(0, 6.28), rng:NextNumber(8, n.spread)
			local at = ground(s.at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			local z = zs.spawn(KINDS[rng:NextInteger(1, #KINDS)], at + Vector3.new(0, 1, 0), {
				world = s.def.world,
				hpMult = n.hpMult,
			})
			if z then
				z.extra.nest = s.def.id
				s.spawned += 1
				table.insert(s.mobs, z)
			end
		end
	end
end

------------------------------------------------------------------------------------------------- people
local function living(s: Site): number
	local n = 0
	for i = #s.people, 1, -1 do
		local u = s.people[i]
		if u.state == "Dead" or not u.model.Parent or u.owner then
			table.remove(s.people, i)
		else
			n += 1
		end
	end
	return n
end

local function dismiss(s: Site)
	for _, u in s.people do
		if u.state ~= "Dead" and not u.owner then
			humans.remove(u)
		end
	end
	table.clear(s.people)
	s.awake = false
end

local function man(s: Site, team: { string })
	s.awake, s.lonely = true, 0
	local squad = humans.newSquad()
	for i, t in team do
		local a = i / #team * 6.28
		local at = ground(
			s.at
				+ Vector3.new(
					math.cos(a) * Config.get("Humans").camp.spread,
					0,
					math.sin(a) * Config.get("Humans").camp.spread
				)
		)
		table.insert(s.people, humans.spawn(t, at, { world = s.def.world, squad = squad }))
	end
end

local function camp(s: Site, d: number, now: number, gang: boolean)
	local c = Config.get("Humans").camp
	if not s.awake then
		if d < c.wake and now >= s.readyAt then
			man(
				s,
				if gang then Humans.gang(Config.get("Humans"), s.def.world) else Config.get("Humans").friends
			)
			for _, p in near(s.at, c.wake) do
				Net.fire(p, "Notify", if gang then "ruin.gang" else "ruin.friends")
			end
		end
		return
	end
	local n = living(s)
	if gang and n == 0 then
		cleared(s, "rout")
		s.readyAt = now + c.rest
		return
	end
	s.lonely = if d > c.sleepRange then s.lonely + 1 else 0
	if s.lonely > c.sleepAfter then
		dismiss(s)
	end
end

-- the prompt at a haven's fire
local function join(s: Site, p: Player)
	local c = Config.get("Humans").company
	local mine = #humans.companions(p)
	local all = 0
	for _, u in humans.units() do
		if u.owner then
			all += 1
		end
	end
	local want = math.min(c.max - mine, c.total - all)
	if want <= 0 then
		Net.fire(p, "Notify", if mine >= c.max then "human.enough" else "human.none")
	else
		for i = 1, want do
			local a = i * 2.4
			local at = ground(s.at + Vector3.new(math.cos(a) * 6, 0, math.sin(a) * 6))
			humans.spawn("Survivor", at, { world = s.def.world, owner = p, seconds = c.seconds })
		end
		Net.fire(p, "Notify", "human.joined", { n = want, min = math.floor(c.seconds / 60) })
	end
	local run = missions.runOf(p)
	if run and #humans.companions(p) > 0 then
		missions.feed(run, { kind = "recruit", id = s.def.id })
	end
end

local function prompt(s: Site)
	local part = Instance.new("Part")
	part.Name, part.Size, part.Transparency = "HavenCall", Vector3.new(3, 3, 3), 1
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CFrame = CFrame.new(s.at + Vector3.new(0, 2.5, 6))
	part:SetAttribute("LocKey", "human.call")
	part:SetAttribute("ActionKey", "human.call.do")
	local pp = Instance.new("ProximityPrompt")
	pp.ObjectText, pp.ActionText, pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight =
		"", "", 0.6, 11, false
	pp.Parent = part
	CollectionService:AddTag(part, "Interactable")
	part.Parent = Workspace:FindFirstChild("World") or Workspace
	table.insert(
		conns,
		pp.Triggered:Connect(function(p)
			join(s, p)
		end)
	)
end

-- TEST panel: where a world's place of that kind is ("nest", "raiders", "haven")
function RS.spot(world: number, kind: string?): Vector3?
	local def = Logic.find(cfg(), world, if kind == "raiders" or kind == "haven" then kind else nil)
	return def and sites[def.id].at
end

function RS:Start()
	local places = Logic.places(cfg(), Config.get("Zones"))
	for id, at in Frontiers.places(Config.get("Frontiers")) do
		places[id] = at
	end
	for _, def in defs() do
		local s: Site = {
			def = def,
			kind = cfg().kinds[def.kind],
			at = places[def.id],
			awake = false,
			spawned = 0,
			slain = 0,
			mobs = {},
			people = {},
			nextWave = 0,
			readyAt = 0,
			lonely = 0,
		}
		sites[def.id] = s
		if s.kind.friends then
			prompt(s)
		end
	end
	table.insert(
		conns,
		zs.Died:Connect(function(z: any)
			local s = z.extra.nest and sites[z.extra.nest]
			if s and s.awake then
				s.slain += 1
			end
		end)
	)
	-- a mission step that needs a place which is still resting: it fills up again
	local function refill(_run: any, o: any)
		local s = sites[o.poi]
		if s and not s.awake then
			s.readyAt = 0
		end
	end
	missions.addKind("purge", { enter = refill })
	missions.addKind("rout", { enter = refill })
	missions.addKind("recruit", {
		tick = function(run: any, o: any, _dt: number, players: { Player })
			for _, p in players do
				if #humans.companions(p) > 0 then
					missions.feed(run, { kind = "recruit", id = o.poi })
					return
				end
			end
		end,
	})
	running = true
	task.spawn(function()
		while running do
			local now = os.clock()
			for _, s in sites do
				local d = nearest(s.at)
				local ok, err = pcall(function()
					if d < cfg().nest.inside then
						discover(s)
					end
					if s.kind.gang then
						camp(s, d, now, true)
					elseif s.kind.friends then
						camp(s, d, now, false)
					elseif s.kind.crowd > 0 then
						nest(s, d, now)
					end
				end)
				if not ok then
					log:error("%s: %s", s.def.id, tostring(err))
				end
			end
			task.wait(1)
		end
	end)
	log:info("%d wrecked places", #defs())
end

function RS:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	table.clear(sites)
end

return RS
