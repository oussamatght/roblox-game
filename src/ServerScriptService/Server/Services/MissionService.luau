--!strict
-- Missions: availability, start/abandon, objective tracking (Logic/Mission), squad-shared progress, waves, pickups,
-- rewards, reputation and story progression. One active mission per squad; the starter is the run's owner.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Mission = require(Shared.Logic.Mission)
local Rules = require(Shared.Logic.MissionRules)
local Pois = require(Shared.Logic.Pois)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Mission")
local Missions = {}
Missions.Deps = {
	"DataService",
	"EconomyService",
	"ProgressionService",
	"SquadService",
	"ZombieService",
	"ZoneService",
	"InteractService",
	"BossService",
	"SpawnDirectorService",
	"VehicleService",
	"CombatService",
}
Missions.Started = Signal.new() -- (missionId, players)
-- E39: the Studio mission test bot (ServerStorage/DevTools/MissionBot) speeds up timed objectives with this; always 1
-- in a real game (nothing else sets it)
Missions.testTimeScale = 1
Missions.Completed = Signal.new() -- (missionId, players)
Missions.Failed = Signal.new() -- (missionId, players)

local data, economy, progression, squad, zs, zones, interact, boss, director, vehicles, combat: any
type Convoy = { v: any, path: { Vector3 }, idx: number }
type Escort = {
	model: Model,
	hum: Humanoid,
	root: BasePart,
	hp: number,
	max: number,
	def: any,
	to: Vector3,
	lastPos: Vector3,
	lastMove: number,
	nextLure: number,
	hurt: boolean,
	riding: Player?,
}
type Run = {
	state: any,
	def: any,
	owner: Player,
	items: { Instance },
	nextWave: number,
	startedAt: number,
	nests: { any },
	convoy: Convoy?,
	escort: Escort?,
	limit: number,
	wipedSince: number?,
}
local NEST_HP = 1400
local NEST_SMALL_ARMS = 0.12 -- nests barely notice bullets: bring explosives or a vehicle
local NEST_SPAWN_EVERY = 10
local CONVOY_SPEED = 14
local CONVOY_ESCORT_RADIUS = 90
local CONVOY_BLOCK_RADIUS = 9
local CONVOY_ZOMBIE_DPS = 10
local runs: { [Player]: Run } = {} -- keyed by owner
local lastFailed: { [Player]: { id: string, at: number } } = {} -- for Retry on the mission board
local rng = Random.new()

function Missions:Init(all)
	data, economy, progression, squad =
		all.DataService, all.EconomyService, all.ProgressionService, all.SquadService
	zs, zones, interact, boss, director =
		all.ZombieService, all.ZoneService, all.InteractService, all.BossService, all.SpawnDirectorService
	vehicles, combat = all.VehicleService, all.CombatService
end

local function defs(): any
	return Config.get("Missions")
end

local function rules(): any
	return Config.get("MissionRules")
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- The run a player participates in (their own or their squad leader's / any squadmate's).
function Missions.runOf(player: Player): Run?
	for _, p in squad.members(player) do
		if runs[p] then
			return runs[p]
		end
	end
	return nil
end

-- Phase E23: extra start conditions from other services (WorldProgressionService: the mission's world is unlocked)
local gates: { (Player, string) -> (boolean, string?) } = {}
function Missions.addGate(fn: (Player, string) -> (boolean, string?))
	table.insert(gates, fn)
end

function Missions.availability(player: Player, id: string): (boolean, string?)
	local m = defs()[id]
	local p = data.get(player)
	if not m or not p then
		return false, "unknown"
	end
	for _, gate in gates do
		local ok, why = gate(player, id)
		if not ok then
			return false, why
		end
	end
	if p.level < m.level then
		return false, "level"
	end
	if m.requires and not p.story.missions[m.requires] then
		return false, "locked"
	end
	local ok, reason = Rules.replay(m, p.story.missions[id] == true, p.story.replay[id], os.time())
	if not ok then
		return false, reason
	end
	local f = lastFailed[player]
	if f and f.id == id and os.clock() - f.at < rules().retryDelay then
		return false, "retry"
	end
	return true, nil
end

local function snapshot(run: Run?): any
	if not run then
		return nil
	end
	local o = Mission.current(run.state)
	local e = run.escort
	local target = o and o.poi and Pois.get(o.poi) or nil
	if e then
		target = e.to
	end
	return {
		endsAt = run.limit > 0 and (Workspace:GetServerTimeNow() + run.limit - (os.clock() - run.startedAt))
			or nil,
		escortHp = e and e.hp / e.max or nil,
		escortKey = e and e.def.nameKey or nil,
		id = run.state.id,
		nameKey = run.def.nameKey,
		status = run.state.status,
		index = run.state.index,
		total = #run.def.objectives,
		kind = o and o.kind,
		objId = o and o.id,
		n = o and o.n,
		count = run.state.count,
		fraction = Mission.fraction(run.state),
		poi = o and (o.to or o.poi) and Pois.locKey(o.to or o.poi),
		boss = o and o.boss,
		target = target,
	}
end

local function push(run: Run)
	local snap = snapshot(run)
	for _, p in squad.members(run.owner) do
		Net.fire(p, "MissionState", snap)
	end
end

local function clearItems(run: Run)
	for _, i in run.items do
		i:Destroy()
	end
	table.clear(run.items)
	for _, e in run.nests do
		combat.unregister(e)
	end
	table.clear(run.nests)
	run.escort = nil
	local c = run.convoy
	if c then
		run.convoy = nil
		if c.v and not c.v.dead then
			c.v.dead = true
			task.delay(8, function()
				c.v.model:Destroy()
			end)
		end
	end
end

local feed: (Run, any) -> ()

local function spawnWave(centre: Vector3, size: number)
	local roster = { "Walker", "Walker", "Runner", "Walker", "Crawler", "Runner", "Brute", "Toxic" }
	for i = 1, size do
		local a = rng:NextNumber(0, math.pi * 2)
		-- underground halls are small: spawn inside them instead of on the surface ring
		local under = centre.Y < -1
		local pos = centre
			+ Vector3.new(math.cos(a), 0, math.sin(a)) * (under and rng:NextNumber(18, 40) or rng:NextNumber(
				45,
				70
			))
			+ Vector3.new(0, 3, 0)
		local z = zs.spawn(roster[rng:NextInteger(1, math.min(#roster, 3 + i))], pos)
		if z then
			z.noisePos, z.noiseT = centre, os.clock()
		end
	end
end

local function ground(p: Vector3): Vector3
	local hit = Workspace:Raycast(
		p + Vector3.new(0, p.Y < -1 and 6 or 80, 0),
		Vector3.new(0, -200, 0),
		combat.rayParams({
			Workspace:FindFirstChild("Zombies") :: Instance,
			Workspace:FindFirstChild("Vehicles") :: Instance,
		})
	)
	return hit and hit.Position or p
end

local function spawnNests(run: Run, centre: Vector3, n: number)
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		local pos = ground(centre + Vector3.new(math.cos(a) * 26, 0, math.sin(a) * 26))
		local m = Instance.new("Model")
		m.Name = "InfectedNest"
		local body = Instance.new("Part")
		body.Name, body.Anchored, body.Shape = "Root", true, Enum.PartType.Ball
		body.Size, body.Color, body.Material =
			Vector3.new(7, 5, 7), Color3.fromRGB(70, 40, 50), Enum.Material.Slate
		body.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0))
		body.Parent = m
		local glow = Instance.new("Part")
		glow.Name, glow.Anchored, glow.CanCollide, glow.Shape = "Vein", true, false, Enum.PartType.Ball
		glow.Size, glow.Color, glow.Material =
			Vector3.new(3, 3, 3), Color3.fromRGB(90, 200, 220), Enum.Material.Neon
		glow.CFrame = body.CFrame * CFrame.new(0, 2, 0)
		glow.Parent = m
		m.PrimaryPart = body
		m:SetAttribute("Health", 1)
		m.Parent = Workspace
		table.insert(run.items, m)
		local hp = NEST_HP
		local dead = false
		local entity: any
		entity = combat.register({
			model = m,
			root = body,
			kind = "nest",
			radius = 3.5,
			height = 5,
			headY = 99,
			armor = 0,
			alive = function()
				return not dead
			end,
			takeDamage = function(amount: number, info: any)
				local heavy = info and (info.explosive or info.weapon == "crush")
				hp -= amount * (heavy and 1 or NEST_SMALL_ARMS)
				m:SetAttribute("Health", math.max(0, hp) / NEST_HP)
				if hp <= 0 and not dead then
					dead = true
					combat.unregister(entity)
					local idx = table.find(run.nests, entity)
					if idx then
						table.remove(run.nests, idx)
					end
					m:Destroy()
					feed(run, { kind = "destroy" })
					return true
				end
				return false
			end,
		})
		entity.nextSpawn = os.clock() + NEST_SPAWN_EVERY
		table.insert(run.nests, entity)
	end
end

-- Rooftop survivors for winch rescues: one per apartment block roof (falls back around the POI).
local ROOFTOPS = { "Apartments1", "Apartments2", "Apartments3", "Office", "Hospital" }
local function spawnSurvivors(run: Run, o: any)
	local Npc = require(game:GetService("ServerStorage").ModelFactory.Npc)
	for i = 1, (o.n or 1) do
		local at = Pois.get(ROOFTOPS[(i - 1) % #ROOFTOPS + 1]) or Pois.get(o.poi or "") or Vector3.zero
		local hit = Workspace:Raycast(at + Vector3.new(0, 300, 0), Vector3.new(0, -400, 0))
		local top = hit and hit.Position or at
		local m = Npc.build(Workspace, CFrame.new(top), "Survivor" .. i, Color3.fromRGB(150, 138, 100))
		m:SetAttribute("MissionOwner", run.owner.UserId)
		m:AddTag("WinchTarget")
		-- flare so pilots can find them
		local flare = Instance.new("PointLight")
		flare.Color, flare.Range, flare.Brightness = Color3.fromRGB(190, 38, 38), 24, 3
		flare.Parent = m.PrimaryPart
		table.insert(run.items, m)
	end
end

local function startConvoy(run: Run, o: any)
	local from = Pois.get(o.poi) :: Vector3
	local to = Pois.get(o.to) :: Vector3
	local zb = Config.get("Zones").B
	-- leave the city on its southern edge, then head straight for the fort
	local exit = Vector3.new(from.X, 0, zb.center[2] - zb.size[2] / 2 - 15)
	local path = { ground(exit), ground((exit + to) / 2), ground(to) }
	local v = vehicles.spawn(
		"MULE",
		CFrame.lookAt(ground(from) + Vector3.new(0, 5, 0), path[1] + Vector3.new(0, 5, 0)),
		nil
	)
	if not v then
		return
	end
	v.chassis.Anchored = true
	v.model:SetAttribute("Convoy", true)
	local prompt = v.chassis:FindFirstChild("EnterPrompt")
	if prompt then
		prompt:Destroy()
	end
	for _, seat in v.seats do
		seat.Disabled = true
	end
	run.convoy = { v = v, path = path, idx = 1 }
end

local function convoyTick(run: Run, dt: number, players: { Player })
	local c = run.convoy
	if not c then
		return
	end
	local v = c.v
	if v.dead then
		run.convoy = nil
		Mission.fail(run.state, "convoy")
		return
	end
	local pos = v.chassis.Position
	-- infected clawing at the truck
	local blocked = false
	for _, e in combat.nearby(pos, CONVOY_BLOCK_RADIUS) do
		if e.kind == "zombie" then
			vehicles.damage(v, CONVOY_ZOMBIE_DPS * dt, "zombie")
			blocked = true
		end
	end
	local escorted = false
	for _, p in players do
		local root = rootOf(p)
		if root and (root.Position - pos).Magnitude <= CONVOY_ESCORT_RADIUS then
			escorted = true
		end
	end
	if not escorted or blocked then
		return
	end
	local target = c.path[c.idx]
	local flat = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
	if flat.Magnitude < 6 then
		c.idx += 1
		if c.idx > #c.path then
			feed(run, { kind = "arrive" })
		end
		return
	end
	local step = math.min(flat.Magnitude, CONVOY_SPEED * dt)
	local nextPos = ground(pos + flat.Unit * step) + Vector3.new(0, v.cfg.size[2] * 0.5 + v.cfg.ride, 0)
	v.model:PivotTo(CFrame.lookAt(nextPos, nextPos + flat.Unit))
	if math.random() < 0.08 then
		spawnWave(pos + flat.Unit * 60, 3)
	end
end

-- Escort NPC lines go out on the radio channel: speaker "radio.<lines>", text "esc.<lines>.<moment>".
local function escortLine(run: Run, moment: string)
	local e = run.escort
	if not e then
		return
	end
	for _, p in squad.members(run.owner) do
		Net.fire(p, "Radio", "radio." .. e.def.lines, "esc." .. e.def.lines .. "." .. moment)
	end
end

local function alive(p: Player): (BasePart?, Humanoid?)
	local ch = p.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local root = rootOf(p)
	if not hum or not root or hum.Health <= 0 then
		return nil, nil
	end
	return root, hum
end

-- Phase E8: a survivor who walks with the squad. Spawns beside the run's owner (they just found them).
local function spawnEscort(run: Run, o: any)
	local nd = rules().npcs[o.npc or "survivor"]
	local to = Pois.get(o.to or "command")
	if not nd or not to then
		log:warn("escort: bad npc or destination", o.npc, o.to)
		return
	end
	local ownerRoot = rootOf(run.owner)
	local at = ownerRoot and ownerRoot.Position or Pois.get(o.poi or "") or to
	local Npc = require(game:GetService("ServerStorage").ModelFactory.Npc)
	local Palette = require(game:GetService("ServerStorage").ModelFactory.Palette)
	local pos = ground(at + Vector3.new(4, 0, 4))
	local m, hum =
		Npc.walker(Workspace, CFrame.new(pos), "Escort", Palette.Color[nd.color] or Palette.Color.Khaki)
	hum.WalkSpeed = nd.speed
	m:SetAttribute("Escort", o.npc or "survivor")
	m:SetAttribute("Health", 1)
	m:SetAttribute("MissionOwner", run.owner.UserId)
	table.insert(run.items, m)
	local root = m.PrimaryPart :: BasePart
	run.escort = {
		model = m,
		hum = hum,
		root = root,
		hp = nd.hp,
		max = nd.hp,
		def = nd,
		to = to,
		lastPos = root.Position,
		lastMove = os.clock(),
		nextLure = 0,
		hurt = false,
		riding = nil,
	}
	escortLine(run, "start")
end

local function flat(v: Vector3): number
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

local function escortTick(run: Run, dt: number, players: { Player })
	local e = run.escort
	if not e then
		return
	end
	local cfg = rules().escort
	local now = os.clock()
	-- riding in a squad member's vehicle: hidden, travels with them, gets out when they do
	if e.riding then
		local r, hum = alive(e.riding)
		if r and hum and hum.SeatPart and e.riding.Parent then
			if flat(r.Position - e.to) <= cfg.arriveRadius then
				e.model:PivotTo(
					CFrame.new(ground(r.Position + Vector3.new(4, 0, 4)) + Vector3.new(0, 0.1, 0))
				)
				e.model.Parent = Workspace
				escortLine(run, "arrive")
				feed(run, { kind = "escorted" })
			end
			return
		end
		local back = r and r.Position or e.root.Position
		e.model:PivotTo(CFrame.new(ground(back + Vector3.new(4, 0, 4)) + Vector3.new(0, 0.1, 0)))
		e.model.Parent = Workspace
		e.riding, e.lastMove = nil, now
	end
	local pos = e.root.Position
	local leader, leaderRoot, best = nil :: Player?, nil :: BasePart?, math.huge
	for _, p in players do
		local r = alive(p)
		if r and not p:GetAttribute("Downed") and (r.Position - pos).Magnitude < best then
			leader, leaderRoot, best = p, r, (r.Position - pos).Magnitude
		end
	end
	if leader and leaderRoot then
		local _, lhum = alive(leader)
		if lhum and lhum.SeatPart and best < cfg.catchUp then
			e.riding = leader
			e.model.Parent = nil
			escortLine(run, "ride")
			return
		end
		if best > cfg.catchUp or (now - e.lastMove > cfg.stuckTime and best > cfg.followDistance) then
			e.model:PivotTo(
				CFrame.new(
					ground(leaderRoot.Position - leaderRoot.CFrame.LookVector * 5) + Vector3.new(0, 0.1, 0)
				)
			)
			e.lastPos, e.lastMove = e.root.Position, now
		elseif best > cfg.followDistance then
			e.hum:MoveTo(leaderRoot.Position)
		else
			e.hum:MoveTo(pos)
		end
	end
	if (pos - e.lastPos).Magnitude > 1 or best <= cfg.followDistance then
		e.lastPos, e.lastMove = pos, now
	end
	-- infected nearby tear at the survivor; idle ones are drawn in
	local hurt = 0
	for _, ent in combat.nearby(pos, cfg.zombieRange) do
		if ent.kind == "zombie" then
			hurt += cfg.zombieDps * dt
		end
	end
	if hurt > 0 then
		e.hp -= hurt
		e.model:SetAttribute("Health", math.max(0, e.hp) / e.max)
		if not e.hurt and e.hp / e.max < cfg.hurtLine then
			e.hurt = true
			escortLine(run, "hurt")
		end
		if e.hp <= 0 then
			Mission.fail(run.state, "escort")
			return
		end
	end
	if now >= e.nextLure then
		e.nextLure = now + cfg.lureEvery
		for _, z in zs.all() do
			if
				(z.state == "Idle" or z.state == "Wander")
				and (z.root.Position - pos).Magnitude < cfg.lure
			then
				z.noisePos, z.noiseT = pos, now
			end
		end
	end
	if flat(pos - e.to) <= cfg.arriveRadius then
		escortLine(run, "arrive")
		feed(run, { kind = "escorted" })
	end
end

-- E39 fix (mission test bot: Logging Camp / Signal Source pickups were inside walls, a workbench, a dumpster or
-- the hills): a spot a player can reach. A free spot is dropped onto the floor below it (indoor floors work); a
-- blocked one moves to the nearest free spot beside it.
local function solidAt(pos: Vector3): boolean
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = {
		Workspace:FindFirstChild("Zombies") :: Instance,
		Workspace:FindFirstChild("Vehicles") :: Instance,
	}
	for _, hit in Workspace:GetPartBoundsInBox(CFrame.new(pos), Vector3.new(1.6, 1, 1.6), op) do
		if hit.CanCollide and hit.Transparency < 1 then
			return true
		end
	end
	-- terrain: the surface straight above must not be higher than the spot
	local tp = RaycastParams.new()
	tp.FilterType = Enum.RaycastFilterType.Include
	tp.FilterDescendantsInstances = { Workspace.Terrain }
	local top = Workspace:Raycast(pos + Vector3.new(0, 40, 0), Vector3.new(0, -40, 0), tp)
	return top ~= nil and top.Position.Y > pos.Y + 0.3
end

local function reachable(pos: Vector3): Vector3
	local params = combat.rayParams({
		Workspace:FindFirstChild("Zombies") :: Instance,
		Workspace:FindFirstChild("Vehicles") :: Instance,
	})
	-- the spot itself, then rings around it (3, 6, 9 studs): the first free one is dropped onto the floor below it
	for ring = 0, 3 do
		local steps = if ring == 0 then 1 else 8
		for k = 1, steps do
			local ang = (k / steps) * math.pi * 2
			local at = pos + Vector3.new(math.cos(ang) * ring * 3, 0, math.sin(ang) * ring * 3)
			if not solidAt(at) then
				local floor = Workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -14, 0), params)
				if floor and not solidAt(floor.Position + Vector3.new(0, 1.2, 0)) then
					return floor.Position + Vector3.new(0, 1.2, 0)
				end
			end
		end
	end
	local top = Workspace:Raycast(pos + Vector3.new(0, 220, 0), Vector3.new(0, -440, 0), params)
	return (if top then top.Position else pos) + Vector3.new(0, 1.2, 0)
end

-- Objective setup when an objective becomes current (pickups, boss arena, waves).
local function enter(run: Run)
	clearItems(run)
	local o = Mission.current(run.state)
	if not o then
		return
	end
	run.nextWave = os.clock() + 3
	if o.kind == "collect" then
		local centre = Pois.get(o.poi or "")
			or (rootOf(run.owner) and (rootOf(run.owner) :: BasePart).Position)
			or Vector3.zero
		for i = 1, (o.n or 1) do
			local a = (i / (o.n or 1)) * math.pi * 2
			local p = Instance.new("Part")
			p.Name = "MissionItem"
			p.Size = Vector3.new(2, 1.4, 1.4)
			p.Anchored, p.CanCollide = true, false
			p.Color, p.Material = Color3.fromRGB(196, 160, 60), Enum.Material.Metal
			p.CFrame = CFrame.new(reachable(centre + Vector3.new(math.cos(a) * 14, 2.2, math.sin(a) * 14)))
			p:SetAttribute("InteractId", "MissionItem")
			p:SetAttribute("ItemId", o.id or "crate")
			p:SetAttribute("Owner", run.owner.UserId)
			local pp = Instance.new("ProximityPrompt")
			pp.ActionText, pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight =
				"", 0.6, 9, false
			pp.Parent = p
			p.Parent = Workspace
			p:AddTag("Interactable")
			p:SetAttribute("LocKey", "collect.prompt")
			table.insert(run.items, p)
		end
	elseif o.kind == "destroy" then
		spawnNests(run, Pois.get(o.poi or "") or Vector3.zero, o.n or 1)
	elseif o.kind == "rescue" then
		spawnSurvivors(run, o)
	elseif o.kind == "convoy" then
		startConvoy(run, o)
	elseif o.kind == "escort" then
		spawnEscort(run, o)
	end
end

local function finish(run: Run, ok: boolean, reason: string?)
	runs[run.owner] = nil
	clearItems(run)
	director.setMissionStage(0)
	local id = run.state.id
	local players = squad.members(run.owner)
	local took = math.floor(os.clock() - run.startedAt)
	for _, p in players do
		Net.fire(p, "MissionState", nil)
	end
	if not ok then
		for _, p in players do
			lastFailed[p] = { id = id, at = os.clock() }
			Net.fire(p, "MissionResult", {
				id = id,
				nameKey = run.def.nameKey,
				ok = false,
				reason = reason or "abandon",
				time = took,
				canRetry = p == run.owner,
			})
		end
		log:info("mission failed", id, reason)
		Missions.Failed:Fire(id, players)
		return
	end
	local cfg = rules()
	for _, p in players do
		local prof = data.get(p)
		if prof then
			lastFailed[p] = nil
			local repeated = prof.story.missions[id] == true
			local r = Rules.rewards(run.def, cfg, repeated)
			economy.add(p, "credits", r.credits, "mission:" .. id)
			if r.tokens > 0 then
				economy.add(p, "tokens", r.tokens, "mission:" .. id)
			end
			progression.addXp(p, r.xp, "mission")
			prof.stats.missions += 1
			prof.story.missions[id] = true
			if not run.def.main then
				prof.story.replay[id] = os.time() + cfg.replay.cooldown
			end
			if r.unlock then
				prof.unlocks[r.unlock] = true
			end
			for faction, n in r.rep do
				prof.reputation[faction] = (prof.reputation[faction] or 0) + n
			end
			-- chapter = highest chapter among main missions that are now unlocked
			for _, m in defs() do
				if m.main and (not m.requires or prof.story.missions[m.requires]) then
					prof.story.chapter = math.max(prof.story.chapter, m.chapter)
				end
			end
			Net.fire(p, "MissionResult", {
				id = id,
				nameKey = run.def.nameKey,
				ok = true,
				time = took,
				repeated = repeated,
				credits = r.credits,
				xp = r.xp,
				tokens = r.tokens,
			})
		end
	end
	log:info("mission complete", id, #players)
	for _, p in players do
		data.saveSoon(p) -- E39: a finished mission is written within seconds, not at the next autosave
	end
	Missions.Completed:Fire(id, players)
end

feed = function(run: Run, e: any)
	if Mission.event(run.state, e) then
		if run.state.status == "complete" then
			finish(run, true)
			return
		end
		enter(run)
	end
	push(run)
end

-- Called by other services (Story deliveries, boss kills...) to push an event to a player's run.
function Missions.event(player: Player, e: any)
	local run = Missions.runOf(player)
	if run then
		feed(run, e)
	end
end

function Missions.start(player: Player, id: string, force: boolean?): (boolean, string?)
	local ok, reason = Missions.availability(player, id)
	if force and defs()[id] then
		ok, reason = true, nil
	end
	if not ok then
		return false, reason
	end
	if Missions.runOf(player) then
		return false, "busy"
	end
	local def = defs()[id]
	local run: Run = {
		state = Mission.new(id, def.objectives),
		def = def,
		owner = player,
		items = {},
		nextWave = 0,
		startedAt = os.clock(),
		nests = {},
		convoy = nil,
		escort = nil,
		limit = Rules.timeLimit(def, rules()),
		wipedSince = nil,
	}
	runs[player] = run
	enter(run)
	push(run)
	Missions.Started:Fire(id, squad.members(player))
	return true, nil
end

-- Phase E8 briefing: everything the board shows before Accept (objectives, rewards, rules, story line).
function Missions.brief(player: Player, id: string): any
	local m = defs()[id]
	local prof = data.get(player)
	if not m or not prof then
		return nil
	end
	local cfg = rules()
	local ok, reason = Missions.availability(player, id)
	local repeated = prof.story.missions[id] == true
	local objectives = {}
	for _, o in m.objectives do
		table.insert(objectives, {
			kind = o.kind,
			n = o.n,
			objId = o.id,
			boss = o.boss,
			seconds = o.seconds,
			poi = (o.to or o.poi) and Pois.locKey(o.to or o.poi) or nil,
			npc = o.npc and cfg.npcs[o.npc] and cfg.npcs[o.npc].nameKey or nil,
		})
	end
	local line = Config.get("Story").radio[id]
	return {
		id = id,
		nameKey = m.nameKey,
		descKey = m.descKey,
		type = m.type,
		level = m.level,
		chapter = m.chapter,
		main = m.main,
		objectives = objectives,
		rewards = Rules.rewards(m, cfg, repeated and not m.main),
		repeated = repeated,
		timeLimit = Rules.timeLimit(m, cfg),
		fails = Rules.failConditions(m, cfg),
		canStart = ok,
		reason = reason,
		replayIn = (reason == "cooldown") and math.max(0, (prof.story.replay[id] or 0) - os.time()) or nil,
		speaker = line and line.start and ("radio." .. line.start[1]) or nil,
		briefKey = line and line.start and line.start[2] or nil,
	}
end

function Missions.abandon(player: Player)
	local run = runs[player]
	if run then
		finish(run, false, "abandon")
	end
end

-- Admin/testing: complete the current objective of the player's run.
function Missions.skip(player: Player): boolean
	local run = Missions.runOf(player)
	if not run then
		return false
	end
	run.state.index += 1
	run.state.count, run.state.timer = 0, 0
	if run.state.index > #run.def.objectives then
		run.state.status = "complete"
		finish(run, true)
	else
		enter(run)
		push(run)
	end
	return true
end

-- The owner left: another squad member inherits the run; with nobody left it fails.
local function ownerLeft(run: Run)
	local old = run.owner
	for _, p in squad.members(old) do
		if p ~= old and p.Parent and not runs[p] then
			runs[old] = nil
			run.owner = p
			runs[p] = run
			for _, i in run.items do
				if i:GetAttribute("MissionOwner") then
					i:SetAttribute("MissionOwner", p.UserId)
				end
			end
			push(run)
			return
		end
	end
	finish(run, false, "left")
end

-- Phase E8: failure checks shared by every mission (time limit, squad wipe, lost escort/convoy).
local function failCheck(run: Run, players: { Player }): string?
	if run.state.status == "failed" then
		return run.state.reason or "abandon"
	end
	if run.limit > 0 and os.clock() - run.startedAt >= run.limit then
		return "time"
	end
	local cfg = rules()
	if cfg.wipeFails then
		local states = {}
		for _, p in players do
			local r = alive(p)
			table.insert(states, { dead = r == nil, downed = p:GetAttribute("Downed") == true })
		end
		if Rules.wiped(states) then
			run.wipedSince = run.wipedSince or os.clock()
			if os.clock() - (run.wipedSince :: number) >= cfg.wipeGrace then
				return "wipe"
			end
		else
			run.wipedSince = nil
		end
	end
	return nil
end

local function tick(dt: number)
	local balance = Config.get("Balance")
	for owner, run in runs do
		if not owner.Parent then
			ownerLeft(run)
			continue
		end
		local o = Mission.current(run.state)
		if not o then
			continue
		end
		local players = squad.members(owner)
		local why = failCheck(run, players)
		if why then
			finish(run, false, why)
			continue
		end
		local centre = o.poi and Pois.get(o.poi)
		local inside = false
		local atFort = false
		for _, p in players do
			local root = rootOf(p)
			if root then
				if
					centre
					and Pois.inside(
						centre,
						root.Position,
						balance.missionAreaRadius * (o.kind == "reach" and 1.6 or 1)
					)
				then
					inside = true
				end
				if zones.playerInSafeZone(p) then
					atFort = true
				end
			end
		end
		if o.kind == "reach" and inside then
			feed(run, { kind = "reach", poi = o.poi })
		elseif o.kind == "restore" or o.kind == "defend" then
			director.setMissionStage(2)
			feed(run, { kind = "tick", dt = dt, inside = inside })
			if inside and centre and os.clock() >= run.nextWave then
				local waves = o.waves or 4
				run.nextWave = os.clock() + (o.seconds or 60) / waves
				spawnWave(centre, balance.missionWaveSize)
			end
		elseif o.kind == "deliver" and atFort then
			feed(run, { kind = "deliver" })
		elseif o.kind == "convoy" then
			convoyTick(run, dt, players)
			if run.state.status == "failed" then
				finish(run, false, run.state.reason)
			end
		elseif o.kind == "escort" then
			escortTick(run, dt, players)
			if run.state.status == "failed" then
				finish(run, false, run.state.reason)
			elseif run.escort then
				push(run)
			end
		elseif o.kind == "destroy" then
			for _, nest in run.nests do
				if os.clock() >= nest.nextSpawn and zs.activeCount() < balance.maxActiveZombies then
					nest.nextSpawn = os.clock() + NEST_SPAWN_EVERY
					spawnWave(nest.root.Position, 2)
				end
			end
		end
	end
end

function Missions:Start()
	Net.on("MissionList", function(player)
		local p = data.get(player)
		if not p then
			return nil
		end
		local run = Missions.runOf(player)
		local list = {}
		for id, m in defs() do
			local ok, reason = Missions.availability(player, id)
			if ok or reason == "level" or reason == "cooldown" or reason == "retry" then
				table.insert(list, {
					id = id,
					nameKey = m.nameKey,
					descKey = m.descKey,
					credits = m.credits,
					level = m.level,
					main = m.main,
					chapter = m.chapter,
					canStart = ok,
					reason = reason,
					active = run ~= nil and run.state.id == id,
				})
			end
		end
		table.sort(list, function(a, b)
			if a.main ~= b.main then
				return a.main
			end
			return a.level < b.level
		end)
		local f = lastFailed[player]
		local retry = nil
		if f and not run and defs()[f.id] then
			retry = {
				id = f.id,
				nameKey = defs()[f.id].nameKey,
				wait = math.max(0, rules().retryDelay - (os.clock() - f.at)),
			}
		end
		return { available = list, chapter = p.story.chapter, retry = retry }
	end)
	Net.on("MissionBrief", function(player, id: string)
		return Missions.brief(player, id)
	end)
	Net.on("MissionStart", function(player, id: string)
		return Missions.start(player, id)
	end)
	Net.on("MissionAbandon", function(player)
		local run = Missions.runOf(player)
		if run and run.owner == player then
			Missions.abandon(player)
			return true
		end
		return false
	end)
	zs.Died:Connect(function(z, info)
		local killer = info and info.player
		if typeof(killer) ~= "Instance" or not (killer :: Instance):IsA("Player") then
			return
		end
		local run = Missions.runOf(killer :: Player)
		if run then
			feed(run, { kind = "kill", zombie = z.cfg.kin or z.type, zone = zones.zoneAt(z.root.Position) })
		end
	end)
	interact.Interacted:Connect(function(player: Player, id: string, part: BasePart)
		local run = Missions.runOf(player)
		if not run then
			return
		end
		if id == "MissionItem" then
			if table.find(run.items, part) then
				local i = table.find(run.items, part) :: number
				table.remove(run.items, i)
				part:Destroy()
				feed(run, { kind = "collect", id = part:GetAttribute("ItemId") })
			end
		elseif id then
			feed(run, { kind = "interact", id = id })
		end
	end)
	boss.Defeated:Connect(function(bossId: string, participants: { Player })
		local seen: { [any]: boolean } = {}
		for _, p in participants do
			local run = Missions.runOf(p)
			if run and not seen[run] then
				seen[run] = true
				feed(run, { kind = "boss", id = bossId })
			end
		end
	end)
	vehicles.Winched:Connect(function(operator: Player, target: Instance)
		local run = Missions.runOf(operator)
		if run and table.find(run.items, target) then
			table.remove(run.items, table.find(run.items, target) :: number)
			feed(run, { kind = "rescue" })
		end
	end)
	squad.Changed:Connect(function()
		for _, run in runs do
			push(run)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastFailed[p] = nil
		if runs[p] then
			ownerLeft(runs[p])
		end
	end)
	local acc = 0
	game:GetService("RunService").Heartbeat:Connect(Profile.wrap("S/Mission", function(dt)
		acc += dt
		if acc >= 0.5 then
			tick(acc * Missions.testTimeScale)
			acc = 0
		end
	end))
end

return Missions
