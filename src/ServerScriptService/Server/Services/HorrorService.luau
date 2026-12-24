--!strict
-- Phase E48: the horror place of every world (Config/Horror, built by WorldChunks/Underworld + Horror, entered through
-- UnderworldService's gates). This service runs what happens inside:
--   * going down starts the place's mission when the squad has none (steps: relics, kills, seals, boss, escape, hold)
--   * fiends keep coming back around the players inside; shades burn in a lamp beam; still ones freeze while watched;
--     hazard places strike marked circles
--   * killing the boss wakes the place: fiends run after the squad, and after the countdown it collapses (damage)
--     until everyone is out. Each player who leaves alive is paid a bonus once per run.
-- Clients only send prompt holds (checked here: range, squad, alive). Music, whispers and shadows are client-side.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Horror = require(Shared.Logic.Horror)
local Pois = require(Shared.Logic.Pois)
local U = require(Shared.Logic.Underworld)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)
local Eco = require(script.Parent.Parent.Lib.EcoAbilities)

local log = Logger.new("Horror")
local HS = {}
HS.Deps = {
	"ZombieService",
	"MissionService",
	"UnderworldService",
	"VitalsService",
	"CombatService",
	"EconomyService",
	"SquadService",
	"ZombieAIService",
	"StanceService",
}

type Site = {
	region: any,
	def: any,
	inside: { Player },
	fiends: { any },
	nextHaunt: number,
	nextHazard: number,
	chase: number, -- os.clock() until which the place hunts (0 = calm)
}

local TICK = 0.4
local zs, missions, under, vitals, combat, economy, squad, stance: any
local sites: { [string]: Site } = {}
local conns: { RBXScriptConnection } = {}
local running = false
local rng = Random.new()

function HS:Init(all)
	zs, missions, under, vitals =
		all.ZombieService, all.MissionService, all.UnderworldService, all.VitalsService
	combat, economy, squad, stance =
		all.CombatService, all.EconomyService, all.SquadService, all.StanceService
end

local function cfg(): any
	return Config.get("Horror")
end

local function alive(p: Player): BasePart?
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if hum and hum.Health > 0 then root else nil
end

local function siteOf(run: any): Site?
	return run.def.horror and sites[Horror.siteId(run.def.horror)] or nil
end

local function tell(s: Site, ...: any)
	for _, p in s.inside do
		Net.fire(p, "HorrorFx", ...)
	end
end

local function rayParams(): RaycastParams
	return combat.rayParams({ Workspace:FindFirstChild("Zombies") :: Instance })
end

-- a clear floor spot in a room, `frac` 0..1 around it (deterministic order, random start), off its walls
local function roomSpot(s: Site, part: string, i: number, n: number): Vector3
	local room = U.room(s.region, s.region.id .. part)
	local r = U.rect(s.region, room)
	local c = U.roomPos(s.region, room)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = { Workspace:FindFirstChild("Zombies") :: Instance }
	for try = 0, 24 do
		local a = (i / n) * math.pi * 2 + 0.6 + try * 0.27
		local k = 0.68 + (try % 3) * 0.08
		local at = Vector3.new(
			c.X + math.cos(a) * (r.x1 - r.x0) / 2 * k,
			c.Y,
			c.Z + math.sin(a) * (r.z1 - r.z0) / 2 * k
		)
		local free = true
		for _, hit in
			Workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.new(0, 3.2, 0)), Vector3.new(5, 5, 5), op)
		do
			if hit.CanCollide then
				free = false
				break
			end
		end
		if free then
			return at
		end
	end
	return c + Vector3.new(6, 0, 6)
end
HS.roomSpot = roomSpot

-- fiends ---------------------------------------------------------------------------------------------------------
local function fiendType(s: Site): string
	local roll = rng:NextNumber()
	if s.def.twist == "shades" and roll < 0.5 then
		return "NightShade"
	elseif s.def.twist == "statues" and roll < 0.5 then
		return "StillOne"
	end
	return "HellImp"
end

local function spawnFiend(s: Site, at: Vector3, prey: Vector3?): any?
	local g = 1 + cfg().haunt.hpPerWorld * (s.def.world - 1)
	local z =
		zs.spawn(fiendType(s), at + Vector3.new(0, 1, 0), { exact = true, world = s.def.world, hpMult = g })
	if z then
		table.insert(s.fiends, z)
		if prey then
			z.noisePos, z.noiseT = prey, os.clock()
		end
	end
	return z
end

local function living(s: Site): number
	for i = #s.fiends, 1, -1 do
		local z = s.fiends[i]
		if z.state == "Dead" or not z.model.Parent then
			table.remove(s.fiends, i)
		end
	end
	return #s.fiends
end

-- a spot on the floor of a room between `near` and `far` studs from the player, behind them when there is one
local function lurk(s: Site, root: BasePart, near: number, far: number): Vector3?
	local best: Vector3? = nil
	for _ = 1, 14 do
		local room = s.region.rooms[rng:NextInteger(2, #s.region.rooms)]
		if room.part ~= "Vault" then
			local r = U.rect(s.region, room)
			local at = Vector3.new(
				rng:NextNumber(r.x0 + 8, r.x1 - 8),
				-s.region.depth + 1,
				rng:NextNumber(r.z0 + 8, r.z1 - 8)
			)
			local to = at - root.Position
			if to.Magnitude >= near and to.Magnitude <= far then
				local up = Workspace:Raycast(at + Vector3.new(0, 5, 0), Vector3.new(0, -8, 0), rayParams())
				if up and up.Position.Y < at.Y + 1.5 then
					best = up.Position
					if root.CFrame.LookVector:Dot(to.Unit) < 0.2 then
						return best
					end
				end
			end
		end
	end
	return best
end

local function ambush(s: Site, p: Player, n: number)
	local root = alive(p)
	if not root then
		return
	end
	for _ = 1, n do
		if living(s) < cfg().haunt.max then
			local at = lurk(s, root, 18, 70)
			if at then
				spawnFiend(s, at, root.Position)
			end
		end
	end
end

-- objective: relics (find n hidden things) and seals (hold to break n) ----------------------------------------------
local function relicModel(at: Vector3, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Material = "HorrorRelic", Enum.PartType.Ball, Enum.Material.Neon
	p.Size, p.Color = Vector3.new(1.3, 1.3, 1.3), color
	p.CFrame = CFrame.new(at + Vector3.new(0, 2.6, 0))
	local base = Instance.new("Part")
	base.Name, base.Material, base.Color = "Plinth", Enum.Material.Basalt, Color3.fromRGB(40, 38, 40)
	base.Size, base.CFrame = Vector3.new(2, 1.8, 2), CFrame.new(at + Vector3.new(0, 0.9, 0))
	base.Anchored, base.CanQuery = true, false
	base.Parent = p
	return p
end

local function sealModel(at: Vector3, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name, p.Material = "HorrorSeal", Enum.Material.Basalt
	p.Size, p.Color = Vector3.new(3, 10, 3), Color3.fromRGB(30, 28, 32)
	p.CFrame = CFrame.new(at + Vector3.new(0, 5, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
	for i = 0, 3 do
		local rune = Instance.new("Part")
		rune.Name, rune.Material, rune.Color = "Rune", Enum.Material.Neon, color
		rune.Size = Vector3.new(0.2 + (i % 2) * 1.4, 1.1, 3.15)
		rune.CFrame = p.CFrame * CFrame.new(0, -3 + i * 2.1, 0) * CFrame.Angles(0, (i % 2) * math.pi / 2, 0)
		rune.Anchored, rune.CanCollide, rune.CanQuery = true, false, false
		rune.Parent = p
	end
	return p
end

local function placeItems(run: any, o: any, kind: string)
	local s = siteOf(run)
	if not s then
		return
	end
	local look = require(game:GetService("ServerStorage").WorldChunks.Horror).LOOK[s.def.theme]
	local part = if kind == "relics" then "Side" else "Hall"
	local n = o.n or 1
	for i = 1, n do
		local at = roomSpot(s, part, i, n)
		local item = if kind == "relics" then relicModel(at, look.light) else sealModel(at, look.glow)
		item.Anchored, item.CanCollide = true, kind == "seals"
		item:SetAttribute("LocKey", if kind == "relics" then "hr.relic" else "hr.seal")
		item:SetAttribute("ActionKey", if kind == "relics" then "hr.take" else "hr.break")
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness = if kind == "relics" then look.light else look.glow, 16, 1.6
		l.Parent = item
		local pp = Instance.new("ProximityPrompt")
		pp.HoldDuration = if kind == "relics" then 0.8 else 2.5
		pp.MaxActivationDistance, pp.RequiresLineOfSight = 10, false
		pp.Parent = item
		item.Parent = Workspace
		table.insert(run.items, item)
		local used = false
		pp.Triggered:Connect(function(p: Player)
			local root = alive(p)
			if used or not root or p:GetAttribute("Downed") or missions.runOf(p) ~= run then
				return
			end
			if (root.Position - item.Position).Magnitude > 16 then
				return
			end
			used = true
			local idx = table.find(run.items, item)
			if idx then
				table.remove(run.items, idx)
			end
			local at2 = item.Position
			item:Destroy()
			tell(s, if kind == "relics" then "relic" else "seal", at2)
			if kind == "seals" then
				tell(s, "dark", 4)
			end
			ambush(s, p, if kind == "relics" then cfg().haunt.onRelic else cfg().haunt.onSeal)
			missions.feed(run, { kind = kind })
		end)
	end
end

-- the guide points at the item nearest to the run's owner
local function nearestItem(run: any, _o: any): Vector3?
	local root = alive(run.owner)
	local best, bestD = nil, math.huge
	for _, i in run.items do
		if i:IsA("BasePart") then
			local d = if root then (i.Position - root.Position).Magnitude else 0
			if d < bestD then
				best, bestD = i.Position, d
			end
		end
	end
	return best
end

-- objective: slay -------------------------------------------------------------------------------------------------
local function dismissBoss(run: any)
	local z = run.horrorBoss
	run.horrorBoss = nil
	if z then
		if z.state ~= "Dead" then
			zs.despawn(z)
		end
		for _, p in Players:GetPlayers() do
			if p:GetAttribute("HorrorBoss") == run.def.horror then
				p:SetAttribute("HorrorBoss", nil)
				Net.fire(p, "BossState", "defeated", z.type)
			end
		end
	end
end

local function slayTick(run: any, o: any, _dt: number, _players: { Player })
	local s = siteOf(run)
	if not s then
		return
	end
	local den = U.roomPos(s.region, U.room(s.region, s.region.id .. "Den"))
	local z = run.horrorBoss
	if not z then
		for _, p in s.inside do
			local root = alive(p)
			if root and missions.runOf(p) == run and (root.Position - den).Magnitude < cfg().boss.wake then
				z = zs.spawn(o.boss, den + Vector3.new(0, 2, 0), {
					exact = true,
					world = s.def.world,
					hpMult = 1 + 0.55 * (zs.teamNear(den) - 1),
				})
				break
			end
		end
		if not z then
			return
		end
		run.horrorBoss = z
		z.extra.horrorRun = run
		z.model:SetAttribute("Boss", o.boss)
		tell(s, "boss", s.region.id, den)
		log:info("%s wakes in %s", o.boss, s.region.id)
	elseif z.state ~= "Dead" and z.model.Parent == nil then
		run.horrorBoss = nil -- removed by something else: it wakes again
		return
	end
	-- everyone who comes in during the fight gets the health bar
	for _, p in s.inside do
		if p:GetAttribute("HorrorBoss") ~= s.def.world then
			p:SetAttribute("HorrorBoss", s.def.world)
			Net.fire(p, "BossState", "spawn", o.boss)
		end
	end
	missions.push(run)
end

-- objective: escape -----------------------------------------------------------------------------------------------
local function escapeEnter(run: any, o: any)
	local s = siteOf(run)
	if not s then
		return
	end
	run.runners = {}
	for _, p in squad.members(run.owner) do
		if table.find(s.inside, p) and alive(p) then
			run.runners[p] = true
		end
	end
	run.collapseAt = os.clock() + (o.seconds or 60)
	run.nextChaser = os.clock() + 1.5
	s.chase = run.collapseAt + 600
	tell(s, "escape", s.region.id, o.seconds or 60)
end

local function escapeTick(run: any, _o: any, dt: number, players: { Player })
	local s = siteOf(run)
	if not s or not run.runners then
		return
	end
	local now = os.clock()
	local e = cfg().escape
	local left = 0
	for p in run.runners do
		local root = alive(p)
		if not p.Parent or not root then
			run.runners[p] = nil -- fell in there: no bonus
		elseif root.Position.Y > -60 then
			run.runners[p] = nil
			local bonus = e.bonus + e.bonusPerWorld * (s.def.world - 1)
			run.escaped = run.escaped or {}
			if not run.escaped[p.UserId] then
				run.escaped[p.UserId] = true
				economy.add(p, "credits", bonus, "horror_escape")
				Net.fire(p, "Notify", "hr.escaped", { credits = bonus })
				Net.fire(p, "HorrorFx", "out", s.region.id)
			end
		else
			left += 1
			if now >= run.collapseAt then
				vitals.damage(p, e.collapseDps * dt, root.Position + Vector3.new(0, 8, 0), "collapse")
			end
		end
	end
	if now >= run.collapseAt and not run.collapsed then
		run.collapsed = true
		tell(s, "collapse")
	end
	if left == 0 then
		-- squadmates who came down later do not hold the mission up
		s.chase = 0
		missions.feed(run, { kind = "escape" })
		return
	end
	if now >= run.nextChaser then
		run.nextChaser = now + e.every
		for _, p in players do
			local root = run.runners[p] and alive(p)
			if root and living(s) < e.max then
				local at = lurk(s, root, e.behind, e.far)
				if at then
					spawnFiend(s, at, root.Position)
				end
			end
		end
	end
end

-- whoever goes in without a mission gets the place's own one
local function begin(p: Player, s: Site)
	if not missions.runOf(p) then
		local ok, why = missions.start(p, Horror.missionId(s.def.world))
		if not ok and why == "level" then
			-- the gate opened for this player (the world is unlocked): the level advice does not leave them without a guide
			ok, why = missions.start(p, Horror.missionId(s.def.world), true)
		end
		if not ok then
			log:info("%s: mission not started (%s)", s.region.id, tostring(why))
		end
	end
end

-- the place itself ------------------------------------------------------------------------------------------------
local function watchDir(p: Player, root: BasePart): (Vector3, Vector3)
	local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
	return (head or root).Position, root.CFrame.LookVector
end

local function rulesTick(s: Site, now: number)
	local c = cfg()
	for _, z in s.fiends do
		local rule = z.cfg.horror
		if z.state ~= "Dead" and (rule == "shade" or rule == "statue") then
			for _, p in s.inside do
				local root = alive(p)
				if root and (rule == "statue" or p:GetAttribute("FlashlightOn")) then
					local from, dir = watchDir(p, root)
					local w = if rule == "shade" then c.lamp else c.gaze
					local at = z.root.Position
					-- flat: the server does not know how far up or down the player looks
					local flatAt = Vector3.new(at.X, from.Y, at.Z)
					if Horror.watches(from, dir, flatAt, w.range, w.angle) then
						local hit = Workspace:Raycast(from, at - from, rayParams())
						if hit == nil or hit.Instance:IsDescendantOf(p.Character :: Model) then
							zs.stun(z, w.stun)
							z.model:SetAttribute("Lit", rule == "shade" or nil)
							if rule == "shade" and z.entity then
								combat.damage(
									z.entity,
									z.maxHp * c.lamp.burn * TICK,
									{ player = p, weapon = "lamp", pos = from }
								)
							end
							break
						end
					end
				end
				z.model:SetAttribute("Lit", nil)
			end
		end
	end
	if s.def.twist == "hazard" and now >= s.nextHazard and #s.inside > 0 then
		local h = c.hazard
		s.nextHazard = now + h.every
		local p = s.inside[rng:NextInteger(1, #s.inside)]
		local root = alive(p)
		local region, room = nil, nil
		if root then
			region, room = U.regionAt(root.Position)
		end
		if root and region and room and room.part ~= "Entry" and room.part ~= "Vault" then
			for _ = 1, h.count do
				local at = Vector3.new(
					root.Position.X + rng:NextNumber(-h.spread, h.spread),
					-s.region.depth + 0.2,
					root.Position.Z + rng:NextNumber(-h.spread, h.spread)
				)
				Eco.warn(at, h.radius, h.warn)
				task.delay(h.warn, function()
					for _, q in s.inside do
						local r = alive(q)
						if
							r
							and (Vector3.new(r.Position.X, at.Y, r.Position.Z) - at).Magnitude <= h.radius
						then
							vitals.damage(q, h.damage, at, "hazard")
						end
					end
				end)
			end
		end
	end
end

local function step()
	local now = os.clock()
	for _, s in sites do
		table.clear(s.inside)
	end
	for _, p in Players:GetPlayers() do
		local root = alive(p)
		local id: string? = nil
		if root and root.Position.Y < -300 then
			local region = U.regionAt(root.Position)
			if region and region.horror then
				id = region.id
				table.insert(sites[region.id].inside, p)
			end
		end
		if p:GetAttribute("HorrorSite") ~= id then
			p:SetAttribute("HorrorSite", id)
			if id then
				stance.setFlashlight(p, true) -- E50: nobody arrives in the dark
				begin(p, sites[id])
			end
			if not id and p:GetAttribute("HorrorBoss") then
				local site = cfg().sites[p:GetAttribute("HorrorBoss")]
				p:SetAttribute("HorrorBoss", nil)
				Net.fire(p, "BossState", "defeated", site.boss)
			end
		end
	end
	local h = cfg().haunt
	for _, s in sites do
		if #s.inside == 0 then
			if #s.fiends > 0 then
				for _, z in s.fiends do
					if z.state ~= "Dead" then
						zs.despawn(z)
					end
				end
				table.clear(s.fiends)
			end
			s.chase = 0
			continue
		end
		if now >= s.nextHaunt then
			s.nextHaunt = now + h.every
			local p = s.inside[rng:NextInteger(1, #s.inside)]
			local root = alive(p)
			local _, room = nil, nil
			if root then
				_, room = U.regionAt(root.Position)
			end
			-- the entry room stays quiet: a breath before going in
			if
				root
				and room
				and room.part ~= "Entry"
				and living(s) < math.min(h.max, h.base + h.perPlayer * #s.inside)
			then
				local at = lurk(s, root, h.near, h.far)
				if at then
					spawnFiend(s, at, root.Position)
				end
			end
		end
		living(s)
		rulesTick(s, now)
	end
end

function HS:Start()
	for _, region in U.all() do
		if region.horror then
			sites[region.id] = {
				region = region,
				def = region.horror,
				inside = {},
				fiends = {},
				nextHaunt = 0,
				nextHazard = 0,
				chase = 0,
			}
		end
	end
	missions.addKind("relics", {
		enter = function(run, o)
			placeItems(run, o, "relics")
		end,
		place = nearestItem,
	})
	missions.addKind("seals", {
		enter = function(run, o)
			placeItems(run, o, "seals")
		end,
		place = nearestItem,
	})
	missions.addKind("slay", {
		tick = slayTick,
		leave = dismissBoss,
		place = function(run)
			local z = run.horrorBoss
			return if z and z.root and z.root.Parent then z.root.Position else nil
		end,
	})
	missions.addKind("escape", {
		enter = escapeEnter,
		tick = escapeTick,
		leave = function(run)
			local s = siteOf(run)
			if s then
				s.chase = 0
			end
			run.runners, run.collapsed = nil, nil
		end,
	})
	table.insert(
		conns,
		zs.Died:Connect(function(z: any)
			local run = z.extra and z.extra.horrorRun
			if run and run.horrorBoss == z then
				local s = siteOf(run)
				if s then
					tell(s, "slain", z.root.Position)
				end
				missions.feed(run, { kind = "slay", id = z.type })
			end
		end)
	)
	table.insert(
		conns,
		under.Travelled:Connect(function(p: Player, regionId: string, down: boolean)
			local s = sites[regionId]
			if not s or not down then
				return
			end
			Net.fire(p, "HorrorFx", "enter", regionId)
			task.delay(2.5, function()
				if p.Parent then
					Net.fire(p, "Radio", "hr.voice", "hr." .. regionId .. ".say", s.def.voice or "devil")
				end
			end)
		end)
	)
	running = true
	task.spawn(function()
		while running do
			task.wait(TICK)
			local ok, err = pcall(step)
			if not ok then
				log:warn("step: %s", tostring(err))
			end
		end
	end)
	log:info("%d horror places", #cfg().sites)
end

-- Studio admin / tests: arrival spot of a room, and who is inside
function HS.spot(world: number, part: string): Vector3?
	local s = sites[Horror.siteId(world)]
	if part == "Gate" then
		return Pois.get(Horror.siteId(world) .. "Gate")
	end
	local room = s and U.room(s.region, s.region.id .. part)
	return if s and room then U.roomPos(s.region, room) else nil
end

function HS.state(world: number): any
	local s = sites[Horror.siteId(world)]
	return s and { inside = #s.inside, fiends = living(s), chase = s.chase > os.clock() }
end

function HS:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
end

return HS
