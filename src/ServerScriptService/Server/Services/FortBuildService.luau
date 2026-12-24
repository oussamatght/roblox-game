--!strict
-- Phase E61: building, rebuilding and developing the base (Config/FortBuild, rules in Logic/FortBuild, models in
-- Shared/Models/FortStructures). The server decides everything: a player only asks ("build a tower here").
--  * Every player keeps their own buildings in the profile (fort.plots). The Fort is shared: a plot shows the building
--    of the player who has been here longest and has one there; when they leave, the next one's appears.
--  * Paying opens a building site; hammer blows (hold the prompt, anybody may help) and engineers raise it piece by
--    piece. Damage is repaired the same way for a little scrap.
--  * Field structures fight the infected in front of the gate and draw part of every assault wave; when the gate falls
--    the yard is smashed. At zero health a structure becomes a wreck, rebuilt for a part of its price.
--  * Workspace attributes for other services and the HUD: FortWarnBonus, FortMorale, FortPower.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local L = require(Shared.Logic.FortBuild)
local Logger = require(Shared.Util.Logger)
local Net = require(Shared.Net.Server)
local Profile = require(Shared.Util.Profile)
local Structures = require(Shared.Models.FortStructures)
local CreatureArt = require(ServerStorage.ModelFactory.CreatureArt)

local log = Logger.new("FortBuild")
local FB = {}
FB.Deps = {
	"DataService",
	"EconomyService",
	"ProgressionService",
	"InventoryService",
	"AmmoService",
	"InteractService",
	"CombatService",
	"FortDefenseService",
	"WorldService",
}

type Shown = {
	id: string,
	def: any,
	cf: CFrame,
	owner: Player?,
	rec: L.Plot?,
	model: Model?,
	prompt: BasePart,
	look: string, -- what the model shows now
	waiting: { { part: BasePart, parent: Instance } }, -- pieces of a site that do not stand yet
	total: number,
	blowAt: number, -- next blow of the engineers
	fireAt: number,
	burnTo: number,
	marchers: { any }, -- infected sent at this structure
	hpSent: number,
}

local cfg: any
local data, econ, prog, inv, ammo, interact, combat, defense: any
local folder: Folder
local shown: { [string]: Shown } = {}
local joined: { Player } = {} -- in order of arrival
local lastBlow: { [Player]: number } = {}
local best: { [string]: number } = {}

function FB:Init(all)
	cfg = Config.get("FortBuild")
	data, econ, prog, inv = all.DataService, all.EconomyService, all.ProgressionService, all.InventoryService
	ammo, interact, combat, defense =
		all.AmmoService, all.InteractService, all.CombatService, all.FortDefenseService
end

local function plotsOf(p: Player): { [string]: L.Plot }?
	local prof = data.get(p)
	return prof and prof.fort.plots
end

local function toast(p: Player, key: string, args: any?)
	Net.fire(p, "Notify", key, args)
end

------------------------------------------------------------------ what stands on a plot

-- stone figures of the bosses this player has beaten, on the plinths of the hall
local function statues(m: Model, owner: Player?)
	local prof = owner and data.get(owner)
	local ids = {}
	for id in prof and prof.stats.bosses or {} do
		local z = Config.get("Zombies")[id]
		if z and CreatureArt.find(z) then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a: string, b: string)
		return Config.get("Zombies")[a].hp > Config.get("Zombies")[b].hp -- the greatest first
	end)
	local n = 0
	for _, plinth in m:GetChildren() do
		if plinth.Name == "Plinth" and plinth:IsA("BasePart") then
			n += 1
			local src = ids[n] and CreatureArt.find(Config.get("Zombies")[ids[n]])
			if not src then
				continue
			end
			local s = src:Clone()
			s.Name = "Statue"
			for _, d in s:GetDescendants() do
				if d:IsA("MeshPart") then
					d.TextureID = ""
				end
				if d:IsA("BasePart") then
					d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
					d.Color, d.Material = Color3.fromRGB(150, 146, 134), Enum.Material.Slate
				elseif not d:IsA("Model") and not d:IsA("Folder") then
					d:Destroy()
				end
			end
			local _, size = s:GetBoundingBox()
			s:ScaleTo(4.6 / math.max(size.Y, 1))
			local box, now = s:GetBoundingBox()
			local top = plinth.CFrame * CFrame.new(0, plinth.Size.Y / 2 + now.Y / 2, 0)
			s:PivotTo(top * box:ToObjectSpace(s:GetPivot()))
			s.Parent = m
		end
	end
end

local function setHp(s: Shown)
	local h = if s.rec then s.rec.h else 1
	if s.model and math.abs(h - s.hpSent) > 0.004 then
		s.hpSent = h
		s.model:SetAttribute("Hp", h)
	end
end

local function face(s: Shown)
	local rec = s.rec
	local st = L.state(rec)
	local p = s.prompt
	local pp = p:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt
	local key, hold = "fort.manage", 0
	if st == "empty" then
		key = "fort.build"
	elseif st == "wreck" then
		key = "fort.rebuild"
	elseif st == "site" then
		key, hold = "fort.hammer", cfg.work.hold
	elseif rec and rec.h < cfg.repair.below then
		key, hold = "fort.repair", cfg.work.hold
	elseif rec and L.ready(cfg, rec, os.time()) > 0 then
		key = "fort.collect"
	end
	if p:GetAttribute("ActionKey") ~= key then
		p:SetAttribute("ActionKey", key)
		pp.HoldDuration = hold
	end
	p:SetAttribute("LocKey", if rec then "fort.k." .. rec.k else "fort.plot." .. s.def.type)
end

local function pieces(s: Shown)
	local want = L.pieces((s.rec :: L.Plot).w, s.total)
	while #s.waiting > s.total - want do
		local w = table.remove(s.waiting) :: any
		if w.parent.Parent then
			w.part.Parent = w.parent
		end
	end
end

local function redraw(s: Shown)
	local rec = s.rec
	local st = L.state(rec)
	local look = if rec
		then rec.k .. rec.l .. st .. (if rec.k == "hall" and s.owner then s.owner.Name else "")
		else "empty"
	if look ~= s.look then
		s.look = look
		if s.model then
			s.model:Destroy()
		end
		table.clear(s.waiting)
		local m: Model
		if rec then
			m = Structures.build(rec.k, rec.l)
			if st == "wreck" then
				Structures.wreck(m, #s.id + rec.l * 7 + string.byte(s.id, -1))
			elseif rec.k == "hall" and st == "standing" then
				statues(m, s.owner)
			end
		else
			m = Structures.empty(s.def.type == "field")
			local board = m:FindFirstChild("Board")
			if board then
				board:SetAttribute("LocKey", "fort.plot." .. s.def.type)
				board:SetAttribute("Surface", true)
				CollectionService:AddTag(board, "ZoneLabel")
			end
		end
		m:SetAttribute("Plot", s.id)
		m:SetAttribute("State", st)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		m:PivotTo(s.cf)
		if st == "site" then
			local order = Structures.order(m)
			s.total = #order
			for i = #order, L.pieces((rec :: L.Plot).w, #order) + 1, -1 do -- last in the list = next to stand
				table.insert(s.waiting, { part = order[i], parent = order[i].Parent :: Instance })
			end
			local _, size = m:GetBoundingBox()
			for _, w in s.waiting do
				w.part.Parent = nil :: any
			end
			local sc = Structures.scaffold(size)
			for _, p in sc:GetDescendants() do
				if p:IsA("BasePart") then
					p.CFrame = s.cf * p.CFrame
				end
			end
			sc.Parent = m
		end
		CollectionService:AddTag(m, "FortStructure")
		m.Parent = folder
		s.model, s.hpSent = m, -1
	elseif st == "site" then
		pieces(s)
	end
	setHp(s)
	face(s)
	if s.model then
		s.model:SetAttribute("Owner", s.owner and s.owner.DisplayName or nil)
	end
end

-- effects the finished base has on the game
local function effects()
	local recs = {}
	for id, s in shown do
		if s.rec then
			recs[id] = s.rec
		end
	end
	best = L.best(recs)
	Workspace:SetAttribute("FortWarnBonus", L.effect(cfg, best, "kennel", "warn", 0))
	Workspace:SetAttribute("FortMorale", L.effect(cfg, best, "hall", "morale", 0))
	Workspace:SetAttribute("FortStrength", L.strength(cfg, recs))
	Workspace:SetAttribute("FortPower", L.effect(cfg, best, "power", "boost", 0))
end

-- whose building the plot shows
local function pick(s: Shown)
	local owner, rec = s.owner, nil
	if owner and owner.Parent == Players then
		local mine = plotsOf(owner)
		rec = mine and mine[s.id]
	end
	if not rec then
		owner = nil
		for _, p in joined do
			local mine = p.Parent == Players and plotsOf(p)
			if mine and mine[s.id] then
				owner, rec = p, mine[s.id]
				break
			end
		end
	end
	s.owner, s.rec = owner, rec
	redraw(s)
end

local function pickAll()
	for _, s in shown do
		pick(s)
	end
	effects()
end

-- how many of each kind stand (or are being built) in the base
local function present(): { [string]: number }
	local out: { [string]: number } = {}
	for _, s in shown do
		if s.rec then
			out[s.rec.k] = (out[s.rec.k] or 0) + 1
		end
	end
	return out
end

------------------------------------------------------------------ damage

local function release(s: Shown) -- the marchers of a fallen structure turn to the next one or to the gate
	local list = s.marchers
	s.marchers = {}
	for _, z in list do
		local g = z.extra.gateOrder
		if z.state ~= "Dead" and z.extra.siegeGoal and g then
			z.extra.siegeGoal, z.extra.siegeRadius, z.extra.siegeHit = g.goal, g.radius, g.hit
		end
	end
end

local function hurt(s: Shown, share: number)
	local rec = s.rec
	if not rec or L.state(rec) == "wreck" then
		return
	end
	rec.h = math.max(0, rec.h - share)
	if rec.h <= 0 then
		rec.w = 1
		release(s)
		Net.fireAll("FortFx", s.id, "fall")
		for _, p in Players:GetPlayers() do
			toast(p, "fort.fell", { name = "fort.k." .. rec.k })
		end
		redraw(s)
		effects()
	else
		setHp(s)
		face(s)
	end
end

------------------------------------------------------------------ what players ask

local function near(p: Player, s: Shown): boolean
	local c = p.Character
	return c ~= nil and (c:GetPivot().Position - s.cf.Position).Magnitude <= cfg.reach
end

local function pay(p: Player, c: { credits: number, scrap: number }, why: string): boolean
	if not econ.canAfford(p, "credits", c.credits) or not econ.canAfford(p, "scrap", c.scrap) then
		return false
	end
	for cur, n in c :: any do
		if n > 0 then
			econ.spend(p, cur, n, why)
		end
	end
	return true
end

local function finished(s: Shown)
	local rec = s.rec :: L.Plot
	rec.w, rec.t = 1, os.time()
	Net.fireAll("FortFx", s.id, "done")
	for _, p in Players:GetPlayers() do
		toast(p, "fort.done", { name = "fort.k." .. rec.k, n = rec.l })
	end
	if s.owner then
		data.saveSoon(s.owner)
	end
	log:info("%s level %d stands on %s", rec.k, rec.l, s.id)
	redraw(s)
	effects()
end

local function blow(s: Shown, p: Player?)
	local rec = s.rec
	if not rec then
		return
	end
	local st = L.state(rec)
	if st == "site" then
		local done = L.blow(cfg, rec)
		if p then
			prog.addXp(p, cfg.work.xp, "build")
		end
		if done then
			finished(s)
		else
			redraw(s)
		end
		Net.fireAll("FortFx", s.id, "blow")
	elseif st == "standing" and p and rec.h < cfg.repair.below then
		local cost = L.at(cfg.repair.scrap, rec.l)
		if not econ.spend(p, "scrap", cost, "fort:repair") then
			toast(p, "fort.noScrap", { n = cost })
			return
		end
		rec.h = math.min(1, rec.h + cfg.repair.share)
		setHp(s)
		face(s)
		Net.fireAll("FortFx", s.id, "blow")
	end
end

local function collect(p: Player, s: Shown): (boolean, string?)
	local rec = s.rec
	if not rec or s.owner ~= p then
		return false, "owner"
	end
	local n, t = L.ready(cfg, rec, os.time())
	if n <= 0 then
		return false, "nothing"
	end
	local y = cfg.kinds[rec.k].yields
	if y.what == "scrap" then
		econ.add(p, "scrap", n, "fort:recycler")
		toast(p, "fort.gotScrap", { n = n })
	elseif y.what == "ammo" then
		local got, seen = 0, {}
		local prof = data.get(p)
		for _, slot in { "primary", "secondary" } do
			local w = Config.get("Weapons")[prof.loadout[slot]]
			local a = w and w.ammoType and Config.get("Ammo")[w.ammoType]
			if a and not seen[w.ammoType] then
				seen[w.ammoType] = true
				got += ammo.add(p, w.ammoType, math.floor(a.maxReserve * y.share * n))
			end
		end
		if got == 0 then
			toast(p, "fort.full")
			return false, "full"
		end
		toast(p, "fort.gotAmmo", { n = got })
	else
		local got = 0
		for _ = 1, n do
			if not inv.addItem(p, y.what, 1) then
				break
			end
			got += 1
		end
		if got == 0 then
			toast(p, "fort.full")
			return false, "full"
		end
		t = if got < n then rec.t + got * L.at(y.every, rec.l) else t
		toast(p, "fort.gotFood", { n = got })
	end
	rec.t = t
	face(s)
	Net.fire(p, "FortFx", s.id, "take")
	return true
end

local acts: { [string]: (Player, Shown, string?) -> (boolean, string?) } = {}

acts.build = function(p, s, kind)
	local prof = data.get(p)
	local mine = plotsOf(p)
	if not prof or not mine or not kind then
		return false, "plot"
	elseif s.rec then
		return false, "taken"
	end
	local ok, why = L.canPlace(cfg, s.id, kind, prof.level, present())
	if not ok then
		return false, why
	elseif not pay(p, L.cost(cfg, kind, 1), "fort:" .. kind) then
		return false, "funds"
	end
	mine[s.id] = { k = kind, l = 1, h = 1, w = cfg.work.start, t = os.time() }
	pick(s)
	effects()
	Net.fireAll("FortFx", s.id, "blow")
	return true
end

acts.upgrade = function(p, s)
	local rec = s.rec
	if not rec or s.owner ~= p then
		return false, "owner"
	elseif L.state(rec) ~= "standing" or rec.l >= cfg.maxLevel then
		return false, "max"
	elseif rec.h < cfg.repair.below then
		return false, "damaged"
	elseif not pay(p, L.cost(cfg, rec.k, rec.l + 1), "fort:" .. rec.k) then
		return false, "funds"
	end
	rec.l += 1
	rec.w = cfg.work.upgradeStart
	release(s)
	redraw(s)
	effects()
	return true
end

acts.rebuild = function(p, s)
	local rec = s.rec
	if not rec or L.state(rec) ~= "wreck" then
		return false, "plot"
	elseif not pay(p, L.rebuildCost(cfg, rec), "fort:rebuild") then
		return false, "funds"
	end
	rec.h, rec.w, rec.t = 1, cfg.work.rebuildStart, os.time()
	redraw(s)
	effects()
	return true
end

acts.remove = function(p, s)
	local rec = s.rec
	local mine = plotsOf(p)
	if not rec or not mine or s.owner ~= p then
		return false, "owner"
	end
	-- an unfinished site gives back what a finished one would: the material is still there
	for cur, n in L.refund(cfg, rec) :: any do
		if n > 0 then
			econ.add(p, cur, n, "fort:refund")
		end
	end
	mine[s.id] = nil
	release(s)
	Net.fireAll("FortFx", s.id, "fall")
	pick(s)
	effects()
	return true
end

acts.collect = collect

------------------------------------------------------------------ field weapons

local function targets(s: Shown, range: number): { any }
	local out = {}
	for _, e in combat.nearby(s.cf.Position, range) do
		if e.kind == "zombie" then
			table.insert(out, e)
		end
	end
	return out
end

local function hit(e: any, amount: number, weapon: string, from: Vector3)
	combat.damage(e, amount * (1 + L.effect(cfg, best, "power", "boost", 0)), { weapon = weapon, pos = from })
end

local fight: { [string]: (Shown, any, number, number) -> () } = {}

fight.touch = function(s, a, l, now)
	s.fireAt = now + a.every
	for _, e in targets(s, a.range) do
		hit(e, L.at(a.damage, l), "FORT_SPIKES", s.cf.Position)
	end
end

fight.shot = function(s, a, l, now)
	s.fireAt = now + 0.4
	local eye = s.cf.Position + Vector3.new(0, a.y, 0)
	local best_, bd = nil, a.range
	local params = combat.rayParams({ folder, Workspace:FindFirstChild("FortDefenses") })
	local list = targets(s, a.range)
	table.sort(list, function(x, y)
		return (x.root.Position - eye).Magnitude < (y.root.Position - eye).Magnitude
	end)
	for i = 1, math.min(4, #list) do -- the four closest are looked at, no more rays than that
		local d = (list[i].root.Position - eye).Magnitude
		local block = Workspace:Raycast(eye, list[i].root.Position - eye, params)
		if d < bd and (not block or block.Instance:IsDescendantOf(list[i].model)) then
			best_, bd = list[i], d
			break
		end
	end
	if best_ then
		s.fireAt = now + L.at(a.every, l)
		Net.fireAll("FortFx", s.id, "shot", best_.root.Position)
		hit(best_, L.at(a.damage, l), "FORT_TOWER", eye)
	end
end

fight.flame = function(s, a, l, now)
	s.fireAt = now + a.every
	local front = {}
	for _, e in targets(s, a.range + 4) do
		local at = s.cf:PointToObjectSpace(e.root.Position)
		if at.Z < 1 and at.Z > -a.range and math.abs(at.X) < 9 then
			table.insert(front, e)
		end
	end
	if now >= s.burnTo then
		if #front == 0 then
			return
		end
		s.burnTo = now + a.burn
		Net.fireAll("FortFx", s.id, "flame", a.burn)
	end
	for _, e in front do
		hit(e, L.at(a.damage, l), "FORT_FLAME", s.cf.Position)
	end
	if now + a.every >= s.burnTo then
		s.fireAt = s.burnTo + a.rest
	end
end

fight.chain = function(s, a, l, now)
	if not best.power then
		s.fireAt = now + 1 -- dark without a power house
		return
	end
	s.fireAt = now + 0.4
	local list = targets(s, a.range)
	local from, line, used = s.cf.Position + Vector3.new(0, a.y, 0), {}, {}
	for i = 1, L.at(a.links, l) do
		local e, bd = nil, if i == 1 then a.range + a.y else a.jump
		for _, x in list do
			local d = (x.root.Position - from).Magnitude
			if not used[x] and x.alive() and d < bd then
				e, bd = x, d
			end
		end
		if not e then
			break
		end
		used[e] = true
		from = e.root.Position
		table.insert(line, from)
	end
	if #line > 0 then
		s.fireAt = now + a.every
		Net.fireAll("FortFx", s.id, "chain", line)
		for e in used :: any do
			hit(e, L.at(a.damage, l), "FORT_TESLA", s.cf.Position)
		end
	end
end

fight.shell = function(s, a, l, now)
	s.fireAt = now + 0.8
	local list = targets(s, a.range)
	local at, most = nil, 0
	for _, e in list do
		if (e.root.Position - s.cf.Position).Magnitude > a.min then
			local n = 0
			for _, x in list do
				n += if (x.root.Position - e.root.Position).Magnitude < a.radius then 1 else 0
			end
			if n > most then
				at, most = e.root.Position + e.root.AssemblyLinearVelocity * a.flight * 0.7, n
			end
		end
	end
	if not at then
		return
	end
	local where = at :: Vector3
	s.fireAt = now + L.at(a.every, l)
	Net.fireAll("FortFx", s.id, "shell", where, a.flight)
	task.delay(a.flight, function()
		for _, e in combat.nearby(where, a.radius) do
			if e.kind == "zombie" then
				local d = (e.root.Position - where).Magnitude
				hit(e, L.at(a.damage, l) * (1 - 0.6 * d / a.radius), "FORT_MORTAR", where)
			end
		end
	end)
end

------------------------------------------------------------------ sieges

local function march(zombies: { any })
	local rng = Random.new()
	local up = {}
	for _, s in shown do
		if s.def.type == "field" and s.rec and L.state(s.rec) == "standing" then
			table.insert(up, s)
		end
	end
	if #up == 0 then
		return
	end
	for _, z in zombies do
		if rng:NextNumber() > cfg.siege.share or not z.extra.siegeGoal then
			continue
		end
		local at, s, bd = z.root.Position, up[1], math.huge
		for _, x in up do
			local d = (x.cf.Position - at).Magnitude + rng:NextNumber(0, 40)
			if d < bd then
				s, bd = x, d
			end
		end
		z.extra.gateOrder = { goal = z.extra.siegeGoal, radius = z.extra.siegeRadius, hit = z.extra.siegeHit }
		z.extra.siegeGoal, z.extra.siegeRadius = s.cf.Position + Vector3.new(0, 2, 0), cfg.siege.radius
		z.extra.siegeHit = function(dmg: number)
			if s.rec then
				hurt(s, dmg / L.maxHp(cfg, s.rec))
			end
		end
		table.insert(s.marchers, z)
	end
end

local function breach()
	local rng = Random.new()
	for _, s in shown do
		if
			s.def.type == "yard"
			and s.rec
			and L.state(s.rec) == "standing"
			and rng:NextNumber() < cfg.breach.share
		then
			hurt(s, rng:NextNumber(cfg.breach.damage[1], cfg.breach.damage[2]))
		end
	end
end

------------------------------------------------------------------ TEST tools (AdminService "basebuild")

-- all [level] = one of each on the plots; hurt = 60% damage; wreck = everything falls; clear = all plots empty again
function FB.test(p: Player, what: string?, arg: string?): string
	local mine = plotsOf(p)
	if not mine then
		return "no profile"
	end
	if what == "all" then
		local level = math.clamp(tonumber(arg) or 1, 1, cfg.maxLevel)
		local yard = { "power", "crew", "greenhouse", "recycler", "kennel", "hall" }
		local field = { "tower", "flame", "spikes", "tesla", "mortar", "tower" }
		if arg == "foundry" then
			yard[3] = "foundry"
		end
		for i = 1, 6 do
			mine["yard" .. i] = { k = yard[i], l = level, h = 1, w = 1, t = 0 }
			mine["field" .. i] = { k = field[i], l = level, h = 1, w = 1, t = 0 }
		end
	elseif what == "clear" then
		table.clear(mine)
	elseif what == "hurt" or what == "wreck" then
		for _, s in shown do
			hurt(s, what == "wreck" and 1 or 0.6)
		end
		return "ok"
	else
		return "all [1-3] | hurt | wreck | clear | go <plot>"
	end
	pickAll()
	return "ok"
end

-- E64 free test: this structure, finished, on the first free plot of its type (or instead of the last one)
function FB.testBuild(p: Player, kind: string): string?
	local mine, def = plotsOf(p), cfg.kinds[kind]
	if not mine or not def then
		return nil
	end
	local best: string? = nil
	for i = 1, 6 do
		local id = def.type .. i
		if mine[id] and mine[id].k == kind then
			best = id
			break
		elseif not best and not mine[id] then
			best = id
		end
	end
	local id = best or (def.type .. "6")
	mine[id] = { k = kind, l = cfg.maxLevel, h = 1, w = 1, t = 0 }
	pickAll()
	return id
end

function FB.place(id: string?): CFrame?
	local s = shown[id or "yard1"]
	return s and s.prompt.CFrame
end

------------------------------------------------------------------

local function mark(id: string, def: any)
	local c = Config.get("Zones").A.center
	local at = Vector3.new(c[1] + def.x, 60, c[2] + def.z)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { folder }
	-- the plot may cross grass, lot and road edges: stand on the highest ground under it
	local y = 0
	for _, o in { { 0, 0 }, { 7, 7 }, { -7, 7 }, { 7, -7 }, { -7, -7 } } do
		local g = Workspace:Raycast(at + Vector3.new(o[1], 0, o[2]), Vector3.new(0, -90, 0), params)
		if g and g.Position.Y < 3 then
			y = math.max(y, g.Position.Y)
		end
	end
	local cf = CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, math.rad(def.yaw), 0)
	-- the board of a yard plot is at its front, of a field plot at its back (towards the gate)
	local p = Instance.new("Part")
	p.Name = "FortPlot_" .. id
	p.Size, p.Transparency, p.Anchored = Vector3.new(2, 3, 2), 1, true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CFrame = cf * CFrame.new(0, 3, if def.type == "yard" then -8.6 else 8.6)
	p:SetAttribute("InteractId", "FortPlot")
	p:SetAttribute("Plot", id)
	p:SetAttribute("LocKey", "fort.plot." .. def.type)
	p:SetAttribute("ActionKey", "fort.build")
	local pp = Instance.new("ProximityPrompt")
	pp.MaxActivationDistance, pp.RequiresLineOfSight, pp.KeyboardKeyCode = 13, false, Enum.KeyCode.E
	pp.Parent = p
	CollectionService:AddTag(p, "Interactable")
	p.Parent = folder
	shown[id] = {
		id = id,
		def = def,
		cf = cf,
		owner = nil,
		rec = nil,
		model = nil,
		prompt = p,
		look = "",
		waiting = {},
		total = 0,
		blowAt = 0,
		fireAt = 0,
		burnTo = 0,
		marchers = {},
		hpSent = -1,
	}
end

local function arrive(p: Player, prof: any)
	local fort = prof.fort
	if not fort.started then -- a new commander finds two old wrecks: the first lesson in rebuilding
		fort.started = true
		for id, def in cfg.plots do
			if def.old and not fort.plots[id] then
				fort.plots[id] = { k = def.old, l = 1, h = 0, w = 1, t = 0 }
			end
		end
	end
	for id, raw in fort.plots do
		fort.plots[id] = L.clean(cfg, id, raw)
	end
	if not table.find(joined, p) then
		table.insert(joined, p)
	end
	pickAll()
end

function FB:Start()
	folder = Instance.new("Folder")
	folder.Name = "FortBuild"
	folder.Parent = Workspace
	for id, def in cfg.plots do
		mark(id, def)
	end
	pickAll()
	data.Loaded:Connect(arrive)
	data.Unloading:Connect(function(p: Player)
		local i = table.find(joined, p)
		if i then
			table.remove(joined, i)
		end
		lastBlow[p] = nil
		task.defer(pickAll)
	end)
	defense.Wave:Connect(march)
	Workspace:GetAttributeChangedSignal("SiegeState"):Connect(function()
		if Workspace:GetAttribute("SiegeState") == "breached" then
			breach()
		end
	end)

	interact.Interacted:Connect(function(p: Player, id: string, part: Instance)
		local s = id == "FortPlot" and shown[part:GetAttribute("Plot") :: string]
		if not s then
			return
		end
		local st = L.state(s.rec)
		local hammer = st == "site" or st == "standing" and (s.rec :: L.Plot).h < cfg.repair.below
		if hammer then
			local now = os.clock()
			if now - (lastBlow[p] or 0) >= cfg.work.blowEvery then
				lastBlow[p] = now
				blow(s, p)
			end
		elseif st == "standing" and s.owner == p and L.ready(cfg, s.rec :: L.Plot, os.time()) > 0 then
			collect(p, s)
		else
			Net.fire(p, "OpenScreen", "Build", s.id)
		end
	end)

	Net.on("FortBuildState", function(p: Player, id: string)
		local s = shown[id]
		if not s then
			return nil
		end
		local prof = data.get(p)
		return {
			plot = s.id,
			type = s.def.type,
			state = L.state(s.rec),
			rec = s.rec and table.clone(s.rec),
			mine = s.owner == p,
			owner = s.owner and s.owner.DisplayName,
			present = present(),
			ready = s.rec and L.ready(cfg, s.rec, os.time()) or 0,
			level = prof and prof.level or 1,
			credits = prof and prof.credits or 0,
			scrap = prof and prof.scrap or 0,
		}
	end)
	Net.on("FortBuildAct", function(p: Player, id: string, act: string, kind: string?)
		local s, f = shown[id], acts[act]
		if not s or not f then
			return { ok = false, reason = "plot" }
		elseif not near(p, s) then
			return { ok = false, reason = "range" }
		end
		local ok, why = f(p, s, kind)
		if ok then
			data.saveSoon(p)
		end
		return { ok = ok, reason = why }
	end)

	local acc, slow = 0, 0
	RunService.Heartbeat:Connect(Profile.wrap("S/FortBuild", function(dt)
		acc += dt
		if acc < cfg.tick then
			return
		end
		slow += acc
		acc = 0
		local now = os.clock()
		for _, s in shown do
			local rec = s.rec
			local a = rec and cfg.kinds[rec.k].attack
			if rec and a and now >= s.fireAt and L.state(rec) == "standing" then
				fight[a.kind](s, a, rec.l, now)
			end
		end
		if slow < 1 then
			return
		end
		local calm = (Workspace:GetAttribute("SiegeState") or "") == ""
		local mend = L.effect(cfg, best, "crew", "mend", 0) * slow
		local every = L.effect(cfg, best, "crew", "workEvery", cfg.crew.everyAlone)
		slow = 0
		for _, s in shown do
			local rec = s.rec
			local st = L.state(rec)
			if not rec then
				continue
			elseif st == "site" then
				s.blowAt = if s.blowAt == 0 then now + every else math.min(s.blowAt, now + every)
				if now >= s.blowAt then
					s.blowAt = now + every
					blow(s)
				end
			elseif st == "standing" then
				s.blowAt = 0
				if calm and mend > 0 and rec.h < 1 then
					rec.h = math.min(1, rec.h + mend)
					setHp(s)
				end
				face(s) -- goods may have become ready
			end
		end
	end))
end

return FB
