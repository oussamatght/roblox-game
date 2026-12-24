--!strict
-- Phase E63: runs the big surprise of every world (Config/Surprises, models from WorldChunks/Surprises). The server owns
-- every rule: who takes part, progress, damage both ways, prizes. Clients only hold prompts (InteractService) and shoot;
-- they read the state from attributes on the model and play it (SurpriseController):
--   State idle | on | won | rest,  Done, Goal, Ends (server time)      progress of the round
--   HitAt, HitPos     the machine strikes, the arm slams, the worm rises
--   Bite, Cast, Catch the fishing line;  Round, Odd, Twist  the mirrors;  Rise  the hand in the well
--   WAt, WYaw         where the walker or the mammoth stands;  Launch  the rocket's start
-- Prizes: the first win of each surprise is saved (profile.story.surprises); later wins pay less, after a rest.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local L = require(Shared.Logic.Surprises)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local OpenGround = require(script.Parent.Parent.Lib.OpenGround)
local Pieces = require(game:GetService("ServerStorage").ModelFactory.SurprisePieces)

local log = Logger.new("Surprise")
local SS = {}
SS.Deps = {
	"WorldService",
	"InteractService",
	"ZombieService",
	"CombatService",
	"VitalsService",
	"EconomyService",
	"ProgressionService",
	"DataService",
	"MayhemService",
	"NoiseService",
}
SS.Won = Signal.new() -- (siteId, players)

type Target = { n: number, model: Model, hp: number, max: number, open: boolean, dead: boolean, entity: any }
type Site = {
	def: any,
	model: Model,
	at: CFrame,
	state: string,
	done: number,
	endsAt: number,
	readyAt: number,
	crew: { [Player]: boolean },
	mobs: { any },
	nextWave: number,
	emptySince: number,
	targets: { Target },
	pieces: { Model },
	hinted: { [Player]: boolean },
	run: { [string]: any }, -- what the kind remembers during one round
}

local zs, combat, vitals, econ, prog, data, mayhem, noise, interact: any
local cfg: any
local sites: { [string]: Site } = {}
local conns: { any } = {}
local folder: Folder
local running = false
local rng = Random.new()

function SS:Init(all)
	zs, combat, vitals = all.ZombieService, all.CombatService, all.VitalsService
	econ, prog, data = all.EconomyService, all.ProgressionService, all.DataService
	mayhem, noise, interact = all.MayhemService, all.NoiseService, all.InteractService
	cfg = Config.get("Surprises")
end

local function roll(): number
	return rng:NextNumber()
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

------------------------------------------------------------------ people

local function alive(p: Player): BasePart?
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if hum and hum.Health > 0 then root else nil
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function near(at: Vector3, r: number): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		local root = alive(p)
		if root and (root.Position - at).Magnitude <= r then
			table.insert(out, p)
		end
	end
	return out
end

local function tell(s: Site, key: string, args: any?)
	for _, p in near(s.at.Position, cfg.range * 2) do
		Net.fire(p, "Notify", key, args)
	end
end

local function fx(s: Site, what: string, a: any?, b: any?)
	for _, p in near(s.at.Position, cfg.fx.range * 1.5) do
		Net.fire(p, "SurpriseFx", s.def.id, what, a, b)
	end
end

local function set(s: Site, name: string, value: any)
	s.model:SetAttribute(name, value)
end

local function progress(s: Site, n: number)
	s.done = n
	set(s, "Done", n)
end

local function ground(at: Vector3): Vector3
	return OpenGround.near(at, 6, { "SurpriseProps" })
end

------------------------------------------------------------------ infected

local function crowd(s: Site): number
	local n = 0
	for i = #s.mobs, 1, -1 do
		local z = s.mobs[i]
		if z.state == "Dead" or not z.model.Parent then
			table.remove(s.mobs, i)
		else
			n += 1
		end
	end
	return n
end

local function spawn(s: Site, kind: string, at: Vector3, exact: boolean?): any?
	local z = zs.spawn(kind, ground(at) + Vector3.new(0, 1, 0), { world = s.def.world, exact = exact })
	if z then
		z.noisePos, z.noiseT = s.at.Position, os.clock()
		table.insert(s.mobs, z)
	end
	return z
end

local function wave(s: Site, want: number, around: Vector3?)
	local n = L.wave(cfg, want, crowd(s))
	local centre = around or s.at.Position
	for _ = 1, n do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = if around
			then rng:NextNumber(12, 20)
			else rng:NextNumber(cfg.mobs.ring[1], cfg.mobs.ring[2])
		local roster = cfg.mobs.roster
		spawn(
			s,
			roster[rng:NextInteger(1, #roster)],
			centre + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		)
	end
end

local function infected(at: Vector3, r: number): { any }
	local out = {}
	for _, e in combat.nearby(at, r) do
		if e.kind == "zombie" then
			table.insert(out, e)
		end
	end
	return out
end

-- everything infected in the circle; returns how many fell
local function crush(s: Site, at: Vector3, r: number, damage: number): number
	local n = 0
	for _, e in infected(at, r) do
		local _, killed =
			combat.damage(e, damage, { weapon = "SURPRISE", pos = at, ignoreLos = true, surprise = s.def.id })
		n += if killed then 1 else 0
	end
	return n
end

local function bruise(at: Vector3, r: number, damage: number)
	for _, p in near(at, r) do
		vitals.damage(p, damage, at, "surprise")
	end
end

-- the closest infected to a point, so big guns shoot where it matters
local function thickest(at: Vector3, r: number): Vector3?
	local list = infected(at, r)
	local best, bestN = nil :: Vector3?, 0
	for _, e in list do
		local n = 0
		for _, o in list do
			n += if (o.root.Position - e.root.Position).Magnitude < 16 then 1 else 0
		end
		if n > bestN then
			best, bestN = e.root.Position, n
		end
	end
	return best
end

------------------------------------------------------------------ prompts

local function prompt(part: BasePart, id: string, name: string, action: string, reach: number, hold: number)
	part:SetAttribute("InteractId", id)
	part:SetAttribute("LocKey", name)
	part:SetAttribute("ActionKey", action)
	local pp = Instance.new("ProximityPrompt")
	pp.MaxActivationDistance, pp.RequiresLineOfSight, pp.KeyboardKeyCode = reach, false, Enum.KeyCode.E
	pp.HoldDuration = hold
	pp.Parent = part
	CollectionService:AddTag(part, "Interactable")
end

local function enable(s: Site)
	local kind = s.def.kind
	for _, d in s.model:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Parent then
			local on: boolean
			if d.Parent.Name == "Pad" then
				on = s.state == "on" and (kind == "tune" or kind == "odd")
			elseif s.state == "idle" then
				on = true
			elseif s.state == "on" then
				on = (kind == "trap" and not s.def.auto)
					or kind == "reel"
					or kind == "wish"
					or (kind == "gather" and s.done >= s.def.goal and not s.run.finale)
			else
				on = false
			end
			d.Enabled = on
		end
	end
end

local function state(s: Site, name: string)
	s.state = name
	set(s, "State", name)
	enable(s)
end

------------------------------------------------------------------ parts that can be shot

local function standing(s: Site): { number }
	local out = {}
	for _, t in s.targets do
		if not t.dead then
			table.insert(out, t.n)
		end
	end
	return out
end

local function targetState(t: Target, dead: boolean, open: boolean)
	t.dead, t.open = dead, open
	t.model:SetAttribute("Dead", dead)
	t.model:SetAttribute("Open", open)
	local block = t.model:FindFirstChild("Block") or t.model:FindFirstChild("Core")
	if block and block:IsA("BasePart") then
		block.CanCollide = not dead
	end
end

local win: (Site) -> ()

local function broken(s: Site, t: Target)
	targetState(t, true, false)
	progress(s, #s.targets - #standing(s))
	fx(s, "broken", t.n)
	if s.done >= #s.targets then
		if s.def.finale then
			s.run.finale = s.def.finale
			s.run.finaleT = os.clock()
			enable(s)
		else
			win(s)
		end
	else
		s.nextWave = math.min(s.nextWave, os.clock() + 1.5)
	end
end

local function arm(s: Site)
	for _, t in s.targets do
		t.max = L.hp(cfg, s.def)
		t.hp = t.max
		targetState(t, false, s.def.open == nil)
	end
end

local function register(s: Site)
	local body = s.def.body
	for _, d in s.model:GetDescendants() do
		if d:IsA("Model") and d.Name == "Target" then
			-- the hit body: an invisible core in the middle of the part
			local core = Instance.new("Part")
			core.Name = "HitBody"
			core.Size = Vector3.one
			core.Anchored, core.Transparency = true, 1
			core.CanCollide, core.CanQuery, core.CanTouch = false, false, false
			local pivot = d:GetPivot()
			local h = if s.model.Name == "eyetree" or s.model.Name == "mammoth" then 0 else body.h / 2
			core.CFrame = CFrame.new(pivot.Position + Vector3.new(0, h, 0))
			core.Parent = d
			local t: Target = {
				n = d:GetAttribute("N") :: number,
				model = d,
				hp = 1,
				max = 1,
				open = false,
				dead = false,
				entity = nil,
			}
			t.entity = combat.register({
				model = d,
				root = core,
				kind = "prop",
				radius = body.r,
				height = body.h,
				headY = 0,
				alive = function()
					return s.state == "on" and t.open and not t.dead
				end,
				takeDamage = function(amount: number, info: any)
					if t.dead or not t.open or info.weapon == "SURPRISE" then
						return false
					end
					t.hp -= amount
					d:SetAttribute("Hp", math.max(0, t.hp / t.max))
					if t.hp <= 0 then
						task.defer(broken, s, t)
						t.open = false
						return true
					end
					return false
				end,
			})
			table.insert(s.targets, t)
		end
	end
	table.sort(s.targets, function(a, b)
		return a.n < b.n
	end)
end

------------------------------------------------------------------ start, win, stop

local function clearPieces(s: Site)
	for _, m in s.pieces do
		m:Destroy()
	end
	table.clear(s.pieces)
end

local kinds: { [string]: any } = {}

local function start(s: Site, by: Player)
	local t = os.clock()
	table.clear(s.crew)
	table.clear(s.run)
	s.crew[by] = true
	s.run.by = by
	s.nextWave, s.emptySince = t + 3, 0
	local limit = s.def.limit or (s.def.seconds * 3)
	s.endsAt = t + limit
	set(s, "Goal", L.goal(s.def))
	set(s, "Ends", now() + limit)
	progress(s, 0)
	state(s, "on")
	noise.emit(s.at.Position, 140, s.model)
	fx(s, "start")
	local k = kinds[s.def.kind]
	if k.start then
		k.start(s, by)
	end
	log:info("%s %s started by %s", s.def.id, s.def.model, by.Name)
end

local function close(s: Site)
	clearPieces(s)
	for _, name in { "Bite", "Cast", "Catch", "Odd", "Twist", "Ready", "Up" } do
		set(s, name, nil)
	end
end

local function pay(p: Player, s: Site)
	local prof = data.get(p)
	if not prof then
		return
	end
	prof.story.surprises = prof.story.surprises or {}
	local found = prof.story.surprises
	local first = not found[s.def.id]
	found[s.def.id] = true
	local r = L.reward(cfg, s.def.world, first)
	econ.add(p, "credits", r.credits, "surprise")
	econ.add(p, "scrap", r.scrap, "surprise")
	prog.addXp(p, r.xp, "surprise")
	local n = 0
	for _, d in cfg.sites do
		n += if found[d.id] then 1 else 0
	end
	Net.fire(p, "Notify", "surprise.won", {
		name = "surprise." .. s.def.model,
		credits = r.credits,
		scrap = r.scrap,
		n = n,
		total = #cfg.sites,
	})
	if n >= #cfg.sites and not prof.story.surprisesAll then
		prof.story.surprisesAll = true
		econ.add(p, "credits", cfg.complete.credits, "surprise:all")
		econ.add(p, "tokens", cfg.complete.tokens, "surprise:all")
		Net.fire(
			p,
			"Notify",
			"surprise.all",
			{ credits = cfg.complete.credits, tokens = cfg.complete.tokens }
		)
	end
end

win = function(s: Site)
	if s.state ~= "on" then
		return
	end
	progress(s, (s.model:GetAttribute("Goal") :: number?) or L.goal(s.def))
	close(s)
	s.readyAt = os.clock() + cfg.rest
	local paid = {}
	for p in s.crew do
		local root = p.Parent and alive(p)
		if root and flat(root.Position, s.at.Position) <= cfg.range * 2 then
			table.insert(paid, p)
			pay(p, s)
		end
	end
	state(s, "won")
	fx(s, "won")
	mayhem.drop(nil, s.at * Vector3.new(0, 2, -s.model:GetAttribute("Front") :: number))
	SS.Won:Fire(s.def.id, paid)
	log:info("%s won, %d paid", s.def.id, #paid)
	task.delay(cfg.show, function()
		if s.state == "won" then
			state(s, "rest")
		end
	end)
end

local function lose(s: Site, why: string)
	close(s)
	tell(s, why, { name = "surprise." .. s.def.model })
	s.readyAt = os.clock() + 8
	state(s, "rest")
	fx(s, "lost")
end

local function reopen(s: Site)
	for _, z in s.mobs do
		if z.state ~= "Dead" and z.model.Parent and #near(z.root.Position, 90) == 0 then
			zs.despawn(z)
		end
	end
	table.clear(s.mobs)
	for _, t in s.targets do
		targetState(t, false, false)
		t.model:SetAttribute("Hp", 1)
	end
	for _, name in { "WAt", "WYaw", "Launch", "HitAt", "HitPos", "Rise", "Aim" } do
		set(s, name, nil)
	end
	progress(s, 0)
	state(s, "idle")
end

------------------------------------------------------------------ hold

kinds.hold = {
	tick = function(s: Site, _: number, dt: number)
		if #near(s.at.Position, cfg.radius + 3) > 0 then
			progress(s, math.min(s.def.seconds, s.done + dt))
			if s.done >= s.def.seconds then
				win(s)
			end
		end
	end,
}

------------------------------------------------------------------ trap

local function strike(s: Site, at: Vector3)
	local d = s.def
	set(s, "HitPos", at)
	set(s, "HitAt", now() + d.delay)
	s.run.readyAt = os.clock() + d.cooldown
	task.delay(d.delay, function()
		if s.state ~= "on" then
			return
		end
		local r = if d.auto then 4.5 else d.reach
		local n = crush(s, at, r, d.damage)
		-- the machine makes no difference between you and them
		if d.model == "tesla" then
			for _, p in near(s.at.Position, d.safe) do
				vitals.damage(p, d.hurt, at, "surprise")
			end
		else
			bruise(at, if d.auto then 4.5 else d.under, d.hurt)
		end
		fx(s, "hit", at, n)
		if n > 0 then
			progress(s, math.min(d.goal, s.done + n))
			if s.done >= d.goal then
				win(s)
			end
		end
	end)
end

kinds.trap = {
	start = function(s: Site)
		s.run.readyAt = os.clock() + 1.5
	end,
	use = function(s: Site)
		if os.clock() >= s.run.readyAt then
			strike(s, s.at * Vector3.new(s.def.at[1], s.def.at[2], s.def.at[3]))
		end
	end,
	tick = function(s: Site, t: number)
		if not s.def.auto or t < s.run.readyAt then
			return
		end
		-- the plant snaps at whatever comes close, infected first
		local mouth = s.at * Vector3.new(s.def.at[1], s.def.at[2], s.def.at[3])
		local best, bd = nil :: Vector3?, s.def.reach
		for _, e in infected(mouth, s.def.reach) do
			local d = (e.root.Position - mouth).Magnitude
			if d < bd then
				best, bd = e.root.Position, d
			end
		end
		if not best then
			for _, p in near(mouth, s.def.near) do
				best = (alive(p) :: BasePart).Position
			end
		end
		if best then
			strike(s, best)
		end
	end,
}

------------------------------------------------------------------ shoot

local function slam(s: Site, t: number)
	local k = s.def.slam
	if t < (s.run.slamAt or 0) then
		return
	end
	s.run.slamAt = t + k.every
	local best, from, bd = nil :: Vector3?, nil :: Target?, k.reach
	for _, p in near(s.at.Position, cfg.range) do
		local at = (alive(p) :: BasePart).Position
		for _, x in s.targets do
			local d = flat(at, x.model:GetPivot().Position)
			if not x.dead and d < bd then
				best, from, bd = at, x, d
			end
		end
	end
	if not best or not from then
		return
	end
	local base = from.model:GetPivot().Position
	local to = base + Vector3.new(best.X - base.X, 0, best.Z - base.Z).Unit * 14
	from.model:SetAttribute("SlamTo", to)
	from.model:SetAttribute("SlamAt", now() + k.warn)
	fx(s, "warn", to, k.warn)
	task.delay(k.warn, function()
		if s.state ~= "on" or from.dead then
			return
		end
		for _, p in Players:GetPlayers() do
			local root = alive(p)
			if
				root
				and math.abs(root.Position.Y - base.Y) < 8
				and L.lineDistance(root.Position, base, to) < k.radius
			then
				vitals.damage(p, k.hurt, base, "surprise")
			end
		end
		for _, e in infected(base, 18) do
			if L.lineDistance(e.root.Position, base, to) < k.radius then
				combat.damage(e, k.damage, { weapon = "SURPRISE", pos = base })
			end
		end
		fx(s, "slam", to)
	end)
end

kinds.shoot = {
	start = function(s: Site)
		arm(s)
	end,
	tick = function(s: Site, t: number, dt: number)
		if s.run.finale then
			kinds.finale[s.run.finale](s, t, dt)
			return
		end
		local o = s.def.open
		if o and t >= (s.run.openAt or 0) then
			s.run.openAt = t + o.seconds
			local chosen = {}
			for _, n in L.pick(standing(s), o.n, roll) do
				chosen[n] = true
			end
			for _, x in s.targets do
				if not x.dead then
					targetState(x, false, chosen[x.n] == true)
				end
			end
		end
		if s.def.slam then
			slam(s, t)
		end
	end,
}

------------------------------------------------------------------ gather

local function took(s: Site, m: Model, p: Player)
	local i = table.find(s.pieces, m)
	if s.state ~= "on" or not i or not alive(p) then
		return
	end
	table.remove(s.pieces, i)
	local at = m:GetPivot().Position
	m:Destroy()
	s.crew[p] = true
	progress(s, s.done + 1)
	fx(s, "piece", at)
	if s.done >= s.def.goal then
		set(s, "Ready", true)
		enable(s)
		tell(s, "surprise.ready", { name = "surprise." .. s.def.model })
	else
		tell(s, "surprise.piece", { n = s.done, total = s.def.goal })
	end
	wave(s, s.def.wave, at)
end

kinds.gather = {
	start = function(s: Site)
		local first = rng:NextNumber(0, math.pi * 2)
		for i = 1, s.def.goal do
			local a = first + i / s.def.goal * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
			local r = rng:NextNumber(s.def.far[1], s.def.far[2])
			local at = ground(s.at.Position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			local m = Pieces.build(s.def.piece)
			m:PivotTo(CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, 6), 0))
			m:SetAttribute("SurpriseId", s.def.id)
			local grip = m.PrimaryPart :: BasePart
			grip:SetAttribute("LocKey", "surprise.piece." .. s.def.piece)
			grip:SetAttribute("ActionKey", "surprise.act.take")
			local pp = Instance.new("ProximityPrompt")
			pp.MaxActivationDistance, pp.RequiresLineOfSight, pp.HoldDuration = 10, false, 0.6
			pp.KeyboardKeyCode = Enum.KeyCode.E
			pp.Parent = grip
			pp.Triggered:Connect(function(p)
				took(s, m, p)
			end)
			CollectionService:AddTag(grip, "Interactable")
			CollectionService:AddTag(m, "SurprisePiece")
			m.Parent = folder
			table.insert(s.pieces, m)
		end
	end,
	use = function(s: Site)
		if s.done >= s.def.goal and not s.run.finale then
			s.run.finale, s.run.finaleT = s.def.finale, os.clock()
			-- the time limit is for the search, not for the show
			s.endsAt = os.clock() + 200
			set(s, "Ends", nil)
			enable(s)
		end
	end,
	tick = function(s: Site, t: number, dt: number)
		if s.run.finale then
			kinds.finale[s.run.finale](s, t, dt)
		end
	end,
}

------------------------------------------------------------------ finales

local function shellAt(s: Site, at: Vector3, f: any)
	Net.fireAll("Mayhem", "boom", at, f.radius)
	crush(s, at, f.radius, f.damage)
end

-- stands on the real ground under a point of a path
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local function floorY(at: Vector3, s: Site): number
	local skip: { Instance } = { s.model, folder }
	for _, name in { "Zombies", "Vehicles", "Allies", "Debris" } do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local hit = Workspace:Raycast(Vector3.new(at.X, s.at.Y + 12, at.Z), Vector3.new(0, -30, 0), params)
	return if hit and math.abs(hit.Position.Y - s.at.Y) < 5 then hit.Position.Y else s.at.Y
end

local function place(s: Site, at: Vector3, yaw: number)
	set(s, "WAt", Vector3.new(at.X, floorY(at, s), at.Z))
	set(s, "WYaw", yaw)
end

kinds.finale = {
	-- it flies up, turns over and comes down in pieces on everything that is infected
	rocket = function(s: Site)
		local f, r = cfg.finales.rocket, s.run
		if not r.launched then
			r.launched = true
			set(s, "Launch", now() + 1.2)
			wave(s, 8)
			task.delay(f.flight, function()
				for i = 1, f.blasts do
					if s.state ~= "on" then
						return
					end
					local at = thickest(s.at.Position, f.reach)
					if not at then
						local a, d = rng:NextNumber(0, 6.28), rng:NextNumber(35, 70)
						at = s.at.Position + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
					end
					shellAt(s, at :: Vector3, f)
					task.wait(f.gap + i % 3 * 0.05)
				end
				win(s)
			end)
		end
	end,
	-- a crowd comes, four shells answer
	shells = function(s: Site, t: number)
		local f, r = cfg.finales.shells, s.run
		if not r.shots then
			r.shots, r.nextShot = 0, t + 2.5
			for i = 1, 3 do
				local a = i * 2.1 + roll()
				local at = s.at.Position + Vector3.new(math.cos(a) * 70, 0, math.sin(a) * 70)
				wave(s, f.crowd / 3, at)
			end
		elseif t >= r.nextShot then
			if r.shots >= f.shots then
				win(s)
				return
			end
			r.shots += 1
			r.nextShot = t + f.gap
			local at = thickest(s.at.Position, f.reach)
				or s.at * Vector3.new(rng:NextNumber(-20, 20), 0, -90 - r.shots * 8)
			set(s, "Aim", at)
			task.delay(0.9, function()
				if s.state == "on" then
					fx(s, "gun", at, f.flight)
					task.wait(f.flight)
					shellAt(s, at, f)
				end
			end)
		end
	end,
	-- it gets up, walks with you and shoots what comes
	walker = function(s: Site, t: number, dt: number)
		local f, r = cfg.finales.walker, s.run
		if not r.from then
			r.from, r.pos, r.yaw, r.shotAt, r.moreAt = t, s.at.Position, 0, t + 2.5, t
			r.yaw = select(2, s.at:ToEulerAnglesYXZ())
			tell(s, "surprise.awake")
		end
		if t - r.from > f.seconds then
			win(s)
			return
		end
		if t >= r.moreAt then
			r.moreAt = t + f.wave
			wave(s, f.crowd)
		end
		if t - r.from < 2.5 then
			return -- getting up
		end
		local goal, gd = nil :: Vector3?, math.huge
		for p in s.crew do
			local root = alive(p)
			local d = root and flat(root.Position, r.pos) or math.huge
			if root and d < gd then
				goal, gd = root.Position, d
			end
		end
		if goal and gd > f.near and gd < 160 then
			local dir = Vector3.new(goal.X - r.pos.X, 0, goal.Z - r.pos.Z).Unit
			r.pos += dir * math.min(gd - f.near, f.speed * dt)
			r.yaw = math.atan2(-dir.X, -dir.Z)
		end
		place(s, r.pos, r.yaw)
		if t >= r.shotAt then
			r.shotAt = t + f.every
			local best, bd = nil, f.reach
			for _, e in infected(r.pos, f.reach) do
				local d = (e.root.Position - r.pos).Magnitude
				if d < bd then
					best, bd = e, d
				end
			end
			if best then
				local at = best.root.Position
				r.gun = 3 - (r.gun or 1)
				combat.damage(best, f.damage, { weapon = "SURPRISE", pos = r.pos })
				set(s, "Aim", at)
				fx(s, "walkershot", at, r.gun)
			end
		end
	end,
	-- free after ten thousand years, and angry
	stampede = function(s: Site, t: number, dt: number)
		local f, r = cfg.finales.stampede, s.run
		if not r.from then
			r.from, r.a, r.moreAt = t, 0, t + 1
			s.endsAt = t + f.seconds + 20
			set(s, "Ends", nil)
			tell(s, "surprise.stampede")
		end
		if t - r.from > f.seconds then
			win(s)
			return
		end
		if t >= r.moreAt then
			r.moreAt = t + f.wave
			wave(s, f.crowd)
		end
		if t - r.from < 2 then
			return
		end
		-- out of the ice in a spiral, then round and round; it turns aside for whatever stands near its way
		r.a += f.speed * dt / f.ring
		local grow = math.min(1, (t - r.from - 2) / 4)
		local want = s.at * Vector3.new(math.sin(r.a) * f.ring * grow, 0, -math.cos(r.a) * f.ring * grow)
		local pos = r.pos or s.at.Position
		local prey = thickest(want, 14)
		if prey then
			want = want:Lerp(Vector3.new(prey.X, want.Y, prey.Z), 0.6)
		end
		local to = Vector3.new(want.X - pos.X, 0, want.Z - pos.Z)
		if to.Magnitude > 0.1 then
			pos += to.Unit * math.min(to.Magnitude, f.speed * 1.4 * dt)
			place(s, pos, math.atan2(-to.X, -to.Z))
		end
		r.pos = pos
		local n = crush(s, pos + Vector3.new(0, 3, 0), f.reach, f.damage)
		if n > 0 then
			fx(s, "stomp", pos)
		end
	end,
}

------------------------------------------------------------------ reel

kinds.reel = {
	use = function(s: Site)
		local r, t = s.run, os.clock()
		if r.busy and t < r.busy then
			return
		end
		if not r.biteAt then -- cast
			r.biteAt = t + rng:NextNumber(s.def.bite[1], s.def.bite[2])
			set(s, "Cast", now())
			set(s, "Catch", nil)
			fx(s, "cast")
		elseif t < r.biteAt then -- too early: it swims away
			r.biteAt, r.busy = nil, t + 1
			set(s, "Cast", nil)
			tell(s, "surprise.hook.early")
		else
			local n = s.done + 1
			r.biteAt, r.busy = nil, t + 3
			set(s, "Bite", nil)
			set(s, "Cast", nil)
			set(s, "Catch", n)
			fx(s, "catch", n)
			tell(s, "surprise.hook." .. n)
			if n == 2 then
				mayhem.drop("ammo", s.at * Vector3.new(0, 2, -12))
			elseif n == 3 then
				local at = s.at * Vector3.new(0, 0, -20)
				r.beast = spawn(s, cfg.mobs.catch, at)
				wave(s, 4)
				progress(s, 2)
				s.endsAt = math.max(s.endsAt, t + 90)
				set(s, "Ends", now() + s.endsAt - t)
				return
			end
			progress(s, n)
		end
	end,
	tick = function(s: Site, t: number)
		local r = s.run
		if r.beast then
			if r.beast.state == "Dead" or not r.beast.model.Parent then
				win(s)
			end
			r.busy = t + 5
			return
		end
		if r.biteAt then
			if t >= r.biteAt and not r.bit then
				r.bit = true
				set(s, "Bite", true)
				fx(s, "bite")
			elseif t > r.biteAt + s.def.window then
				r.biteAt, r.bit = nil, nil
				set(s, "Bite", nil)
				set(s, "Cast", nil)
				tell(s, "surprise.hook.late")
			end
		else
			r.bit = nil
		end
	end,
}

------------------------------------------------------------------ strike

kinds.strike = {
	start = function(s: Site)
		s.run.hp = L.hp(cfg, s.def)
		s.run.max = s.run.hp
		s.run.nextStrike = os.clock() + 3
		s.run.up = 0
		set(s, "Goal", s.run.max)
	end,
	tick = function(s: Site, t: number)
		local r, k = s.run, s.def.strike
		if t < r.nextStrike then
			return
		end
		r.nextStrike = t + k.every
		local prey = near(s.at.Position, cfg.range)
		if #prey == 0 then
			return
		end
		local root = alive(prey[rng:NextInteger(1, #prey)]) :: BasePart
		local at = Vector3.new(root.Position.X, floorY(root.Position, s), root.Position.Z)
		set(s, "HitPos", at)
		set(s, "HitAt", now() + k.warn)
		fx(s, "warn", at, k.warn)
		task.delay(k.warn, function()
			if s.state ~= "on" then
				return
			end
			r.up = os.clock() + k.up
			r.body.CFrame = CFrame.new(at + Vector3.new(0, s.def.body.h / 2, 0))
			bruise(at + Vector3.new(0, 3, 0), k.radius, k.hurt)
			crush(s, at, k.radius, k.damage)
			fx(s, "rise", at)
		end)
	end,
}

local function wormBody(s: Site)
	local m = Instance.new("Model")
	m.Name = "WormBody"
	local core = Instance.new("Part")
	core.Name = "HitBody"
	core.Size, core.Anchored, core.Transparency = Vector3.one, true, 1
	core.CanCollide, core.CanQuery, core.CanTouch = false, false, false
	core.CFrame = s.at * CFrame.new(0, -30, 0)
	core.Parent = m
	m.PrimaryPart = core
	m.Parent = folder
	combat.register({
		model = m,
		root = core,
		kind = "prop",
		radius = s.def.body.r,
		height = s.def.body.h,
		headY = s.def.body.h / 2 - 1.5,
		alive = function()
			return s.state == "on" and (s.run.up or 0) > os.clock()
		end,
		takeDamage = function(amount: number, info: any)
			if s.state ~= "on" or not s.run.hp or info.weapon == "SURPRISE" then
				return false
			end
			s.run.hp -= amount
			progress(s, math.clamp(s.run.max - s.run.hp, 0, s.run.max))
			if s.run.hp <= 0 then
				s.run.up = 0
				task.defer(win, s)
				return true
			end
			return false
		end,
	})
	return core
end

------------------------------------------------------------------ wish

local wishes: { [string]: (Site, any, Player) -> () } = {}
wishes.coins = function(_, o, p)
	econ.add(p, "credits", o.credits, "surprise:wish")
end
wishes.gift = function(s)
	mayhem.drop(nil, s.at * Vector3.new(0, 2, -8))
end
wishes.heal = function(s, o)
	for _, q in near(s.at.Position, 20) do
		vitals.heal(q, o.hp)
	end
end
wishes.horde = function(s, o)
	wave(s, o.n)
end
wishes.golden = function(_, _, p)
	mayhem.spawnGolden(p)
end
wishes.laugh = function(s, o)
	for i = 1, o.n do
		spawn(s, cfg.mobs.lost, s.at * Vector3.new(if i == 1 then 12 else -12, 0, -6), true)
	end
end

local function throw(s: Site, p: Player)
	local r, t = s.run, os.clock()
	if t < (r.nextCoin or 0) then
		return
	end
	r.nextCoin = t + s.def.pause
	fx(s, "coin")
	local id = L.wish(s.def.outcomes, r.last, roll())
	r.last = id
	task.delay(1.6, function()
		if s.state ~= "on" then
			return
		end
		wishes[id](s, s.def.outcomes[id], p)
		fx(s, "wish", id)
		tell(s, "surprise.wish." .. id)
		progress(s, s.done + 1)
		set(s, "Rise", s.done / s.def.goal)
		if s.done >= s.def.goal then
			task.wait(1.5)
			win(s)
		end
	end)
end

kinds.wish = { start = throw, use = throw }

------------------------------------------------------------------ tune

local function play(s: Site, wait: number)
	local r = s.run
	r.step = 0
	r.listen = os.clock() + wait + #r.notes * s.def.gap + 0.2
	set(s, "Ready", false)
	task.delay(wait, function()
		if s.state == "on" then
			fx(s, "tune", r.notes, s.def.gap)
		end
	end)
end

kinds.tune = {
	start = function(s: Site)
		s.run.notes = L.tune(s.def.first, 1, roll)
		play(s, 2)
	end,
	tick = function(s: Site, t: number)
		local r = s.run
		if t >= r.listen and s.model:GetAttribute("Ready") == false then
			set(s, "Ready", true)
			r.idleAt = t + 14
		elseif t >= r.listen and t > (r.idleAt or math.huge) then
			play(s, 0.5) -- nobody plays: it plays again
		end
	end,
	pad = function(s: Site, n: number)
		local r, t = s.run, os.clock()
		if t < r.listen then
			return
		end
		r.idleAt = t + 14
		fx(s, "note", n)
		if r.notes[r.step + 1] ~= n then
			tell(s, "surprise.wrong")
			fx(s, "wrong")
			wave(s, s.def.wrong)
			play(s, 2.2)
			return
		end
		r.step += 1
		if r.step >= #r.notes then
			progress(s, s.done + 1)
			if s.done >= s.def.goal then
				win(s)
			else
				r.notes = L.tune(s.def.first, s.done + 1, roll)
				fx(s, "right")
				play(s, 2)
			end
		end
	end,
}

------------------------------------------------------------------ odd

local function turnMirrors(s: Site)
	local r = s.run
	r.odd = L.other(6, r.odd or 0, roll())
	r.twist = L.other(s.def.twists, r.twist or 0, roll())
	r.shownAt = os.clock() + 1
	set(s, "Twist", r.twist)
	set(s, "Odd", r.odd)
end

kinds.odd = {
	start = turnMirrors,
	pad = function(s: Site, n: number)
		local r = s.run
		if os.clock() < r.shownAt then
			return
		end
		if n == r.odd then
			progress(s, s.done + 1)
			fx(s, "right", n)
			if s.done >= s.def.goal then
				win(s)
				return
			end
		else
			tell(s, "surprise.mirrors.wrong")
			fx(s, "wrong", n)
			for i = 1, s.def.wrong do
				local a = (n - 1) / 6 * math.pi * 2 + i * 0.5
				spawn(s, cfg.mobs.lost, s.at * Vector3.new(math.sin(a) * 16, 0, math.cos(a) * 16), true)
			end
		end
		turnMirrors(s)
	end,
}

------------------------------------------------------------------ prompts and the clock

local function used(p: Player, id: string)
	local siteId, pad = string.match(id, "^surprise:(%w+):?(%d*)$")
	local s = siteId and sites[siteId]
	local root = s and alive(p)
	if not s or not root or flat(root.Position, s.at.Position) > cfg.radius + 8 then
		return
	end
	local k = kinds[s.def.kind]
	if pad and pad ~= "" then
		if s.state == "on" and k.pad then
			s.crew[p] = true
			k.pad(s, tonumber(pad) :: number)
		end
	elseif s.state == "idle" then
		start(s, p)
	elseif s.state == "on" and k.use then
		s.crew[p] = true
		k.use(s, p)
	end
end

local function hint(s: Site)
	for _, p in near(s.at.Position, cfg.hint) do
		if not s.hinted[p] then
			s.hinted[p] = true
			Net.fire(p, "Notify", "surprise.near." .. s.def.model)
		end
	end
end

local function tick(s: Site, t: number, dt: number)
	if s.state == "rest" then
		if t >= s.readyAt then
			reopen(s)
		end
		return
	elseif s.state ~= "on" then
		return
	end
	for _, p in near(s.at.Position, cfg.range) do
		s.crew[p] = true
	end
	if #near(s.at.Position, cfg.leave.range) > 0 then
		s.emptySince = 0
	else
		s.emptySince += dt
		if s.emptySince > cfg.leave.seconds then
			lose(s, "surprise.left")
			return
		end
	end
	if t > s.endsAt then
		lose(s, "surprise.late")
		return
	end
	if s.def.every and not s.run.finale and t >= s.nextWave then
		s.nextWave = t + s.def.every
		wave(s, s.def.wave)
	end
	local k = kinds[s.def.kind]
	if k.tick then
		k.tick(s, t, dt)
	end
end

------------------------------------------------------------------ tests (AdminService "surprise")

function SS.siteOf(world: number): Site?
	local d = L.ofWorld(cfg, world)
	return d and sites[d.id]
end

-- where a player stands in front of it, looking at it
function SS.front(world: number): CFrame?
	local s = SS.siteOf(world)
	if not s then
		return nil
	end
	local z = s.model:GetAttribute("Front") :: number
	local at = s.at * Vector3.new(0, 3.2, -z - 6)
	return CFrame.lookAt(at, Vector3.new(s.at.X, at.Y, s.at.Z))
end

function SS.test(p: Player, what: string, world: number): string
	local s = SS.siteOf(world)
	if not s then
		return "no surprise"
	end
	if what == "start" then
		if s.state == "on" then
			return "already on"
		end
		reopen(s)
		start(s, p)
	elseif what == "win" then
		if s.state ~= "on" then
			reopen(s)
			start(s, p)
		end
		win(s)
	elseif what == "reset" then
		close(s)
		reopen(s)
	end
	return s.def.id .. " " .. s.state .. " " .. string.format("%.0f", s.done)
end

function SS:Start()
	folder = Instance.new("Folder")
	folder.Name = "SurpriseProps"
	folder.Parent = Workspace
	local byId = {}
	for _, d in cfg.sites do
		byId[d.id] = d
	end
	for _, m in CollectionService:GetTagged("Surprise") do
		local d = byId[m:GetAttribute("SurpriseId") :: any]
		if not d or not m:IsA("Model") then
			continue
		end
		local s: Site = {
			def = d,
			model = m,
			at = m:GetPivot(),
			state = "idle",
			done = 0,
			endsAt = 0,
			readyAt = 0,
			crew = {},
			mobs = {},
			nextWave = 0,
			emptySince = 0,
			targets = {},
			pieces = {},
			hinted = {},
			run = {},
		}
		sites[d.id] = s
		local front = 10
		for _, part in m:GetDescendants() do
			if part:IsA("BasePart") and part.Name == "Lever" then
				front = math.max(6, -s.at:PointToObjectSpace(part.Position).Z)
				prompt(part, "surprise:" .. d.id, "surprise." .. d.model, "surprise.act." .. d.kind, 13, 0.35)
			elseif part:IsA("BasePart") and part.Name == "Pad" then
				local n = part:GetAttribute("N") :: number
				prompt(
					part,
					"surprise:" .. d.id .. ":" .. n,
					"surprise.pad." .. d.model,
					"surprise.act.pad." .. d.model,
					9,
					0
				)
			end
		end
		set(s, "Front", front)
		if d.targets then
			register(s)
		end
		if d.kind == "strike" then
			local body = wormBody(s)
			-- run is emptied at every start; the body stays
			setmetatable(s.run, { __index = { body = body } })
		end
		enable(s)
	end
	table.insert(conns, interact.Interacted:Connect(used))
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			for _, s in sites do
				s.crew[p], s.hinted[p] = nil, nil
			end
		end)
	)
	running = true
	task.spawn(function()
		local slow = 0
		while running do
			local dt = task.wait(cfg.tick)
			local t = os.clock()
			slow += dt
			for _, s in sites do
				local ok, err = pcall(tick, s, t, dt)
				if not ok then
					log:error("%s: %s", s.def.id, tostring(err))
					lose(s, "surprise.left")
				end
				if slow > 1.5 then
					hint(s)
				end
			end
			slow = if slow > 1.5 then 0 else slow
		end
	end)
end

function SS:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	for _, s in sites do
		clearPieces(s)
	end
	table.clear(sites)
	if folder then
		folder:Destroy()
	end
end

return SS
