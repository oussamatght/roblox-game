--!strict
-- Phase H2: runs the story chapters (Config/Chapters, Logic/Chapter) inside levels made in Blender.
--   * A story belongs to its host: the state lives in the host's save (story.chapters[id]) and nowhere else. Friends who
--     join play in the host's level; their own saves only get their own reward, once.
--   * Each running story has its own copy of the level (built the first time, then reused). Doors, things to take,
--     papers, supplies, infected and the boss are put there from the state, so a continued story looks as it was left.
--   * Clients send prompts, a typed code and the choice. Range, needs and who may do it are checked here.
-- Presentation (doors turning, lamps, alarm, screens, sound) is ChapterController's job.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local L = require(Shared.Logic.Chapter)
local PartyLogic = require(Shared.Logic.Party)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local Eco = require(script.Parent.Parent.Lib.EcoAbilities)
local Station = require(ServerStorage.WorldChunks.Station)
local LevelMesh = require(ServerStorage.ModelFactory.LevelMesh)
local Folk = require(ServerStorage.ModelFactory.Folk)

local log = Logger.new("Chapter")
local CS = {}
CS.Deps = {
	"DataService",
	"ZombieService",
	"VitalsService",
	"CombatService",
	"EconomyService",
	"ProgressionService",
	"InventoryService",
	"AmmoService",
	"PartyService",
	"AntiExploitService",
	"CinematicService",
	"StanceService",
}
CS.Finished = Signal.new() -- (host, chapterId, members)

type Site = { index: number, site: Station.Site, folder: Folder, busy: boolean }
type Session = {
	def: any,
	host: Player,
	state: L.State,
	members: { [Player]: Vector3 }, -- where each one came from
	place: Site,
	things: Folder,
	foes: { [string]: any }, -- mark -> infected
	extra: { any }, -- escape horde and the boss's helpers
	boss: any?,
	bossUntil: { slam: number, stun: number, called: boolean, waitFrom: number, song: number },
	panels: { [string]: number },
	escapeAt: number?,
	nextChaser: number,
	exitFrom: number?,
	warm: number, -- os.clock() of the last push
	dials: { number }, -- what the tuning wheels show
	live: string?, -- the horn the boss sings through
	over: boolean,
}

local data, zs, vitals, combat, economy, progression, inv, ammo, party, anti, cine, stance: any
local places: { Site } = {}
local building = false
local sessions: { [Player]: Session } = {} -- by host
local inside: { [Player]: Session } = {}
local conns: { RBXScriptConnection } = {}
local running = false
local rng = Random.new()

function CS:Init(all)
	data, zs, vitals, combat = all.DataService, all.ZombieService, all.VitalsService, all.CombatService
	economy, progression, inv, ammo =
		all.EconomyService, all.ProgressionService, all.InventoryService, all.AmmoService
	party, anti, cine, stance =
		all.PartyService, all.AntiExploitService, all.CinematicService, all.StanceService
end

local function cfg(): any
	return Config.get("Chapters")
end

-- the host's difficulty is everybody's (Config/SaveSlots)
local function hard(s: any): any
	local d = Config.get("SaveSlots").difficulties
	return d[s.host:GetAttribute("Difficulty") or "Normal"] or d.Normal
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function up(p: Player): BasePart?
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return if hum and hum.Health > 0 and not p:GetAttribute("Downed") then rootOf(p) else nil
end

local function tell(s: Session, ...: any)
	for p in s.members do
		Net.fire(p, "ChapterFx", ...)
	end
end

local function push(s: Session)
	local names = {}
	for p in s.members do
		table.insert(names, p.DisplayName)
	end
	local goal, step = L.goal(s.def, s.state)
	local at = goal and s.place.site.marks[goal.mark]
	for p in s.members do
		Net.fire(p, "ChapterState", {
			id = s.def.id,
			host = s.host.UserId,
			hostName = s.host.DisplayName,
			flags = s.state.flags,
			docs = s.state.docs,
			goal = goal and goal.id,
			step = step,
			total = #s.def.goals,
			at = at and at.Position,
			folder = s.place.site.folder,
			escape = s.escapeAt and (s.escapeAt - os.clock()) or nil,
			names = names,
		})
	end
end

-- level copies ------------------------------------------------------------------------------------------------------
local function freePlace(name: string): Site?
	while building do
		task.wait(0.2)
	end
	for _, pl in places do
		if not pl.busy and pl.site.folder.Name == name then
			pl.busy = true
			return pl
		end
	end
	local c = cfg().site
	building = true
	local index = #places
	if index >= c.max then
		-- the copy of another chapter that nobody plays makes room (the last one first: the first is the menu's picture)
		local out = nil
		for i, pl in places do
			if not pl.busy then
				out = i
			end
		end
		if not out then
			building = false
			return nil
		end
		local old = table.remove(places, out) :: Site
		index = old.index
		old.folder:Destroy()
	end
	local root = Workspace:FindFirstChild("Chapters")
	if not root then
		root = Instance.new("Folder")
		root.Name = "Chapters"
		root.Parent = Workspace
	end
	local ok, site =
		pcall(Station.build, name, CFrame.new(c.at[1] + index * c.gap, c.at[2], c.at[3]), root :: Instance)
	building = false
	if not ok then
		log:error("building %s failed: %s", name, tostring(site))
		return nil
	end
	local pl: Site = { index = index, site = site :: any, folder = (site :: any).folder, busy = true }
	table.insert(places, pl)
	return pl
end

local function setDoor(s: Session, id: string, open: boolean)
	local d = s.place.site.doors[id]
	if d then
		d.solid.CanCollide = not open
		d.solid.CanQuery = not open
		d.model:SetAttribute("Open", open)
	end
end

-- a prompt on an invisible spot (or on the thing given)
local function prompt(
	s: Session,
	at: CFrame,
	id: string,
	name: string,
	action: string,
	hold: number
): BasePart
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Transparency, p.Size = id, true, 1, Vector3.one * 0.6
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CFrame = at
	p:SetAttribute("LocKey", name)
	p:SetAttribute("ActionKey", action)
	local pp = Instance.new("ProximityPrompt")
	pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = hold, cfg().prompt, false
	pp.Parent = p
	p.Parent = s.things
	return p
end

-- calls fn(player) when a member who stands near and is on their feet uses the prompt
local function onUse(s: Session, part: BasePart, fn: (Player) -> ())
	local pp = part:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt
	pp.Triggered:Connect(function(p: Player)
		local root = up(p)
		if s.over or inside[p] ~= s or not root then
			return
		end
		if (root.Position - part.Position).Magnitude <= cfg().reach then
			fn(p)
		end
	end)
end

local function piece(s: Session, kind: string, at: CFrame, parent: Instance)
	local level = LevelMesh.load(s.def.id)
	local m = LevelMesh.piece(level, kind, false)
	m:PivotTo(at)
	m.Parent = parent
end

local function glow(part: BasePart, color: Color3, range: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, 0.7, false
	l.Parent = part
end

-- infected ------------------------------------------------------------------------------------------------------------
local function spawnFoe(s: Session, mark: string, kind: string, prey: Vector3?): any?
	local at = s.place.site.marks[mark]
	if not at then
		return nil
	end
	-- ZombieService already makes everything tougher for the team nearby; the boss gets the boss value for all members
	local more = 1
	if kind == s.def.boss.kind then
		local players = 0
		for _ in s.members do
			players += 1
		end
		local by = Config.get("Party").scaling
		more = PartyLogic.scale(by, players).bossHp / PartyLogic.scale(by, zs.teamNear(at.Position)).zombieHp
	end
	local z = zs.spawn(kind, at.Position + Vector3.new(0, 0.2, 0), {
		exact = true,
		world = s.def.world,
		speedMult = cfg().calm * hard(s).pace,
		hpMult = more,
	})
	if z then
		z.extra.chapter = s
		z.extra.speedMult = cfg().calm * hard(s).pace
		z.extra.braced = nil
		if prey then
			z.noisePos, z.noiseT = prey, os.clock()
		end
	end
	return z
end

local function nearestTo(s: Session, pos: Vector3): (Vector3?, number)
	local best, bestD = nil, math.huge
	for p in s.members do
		local root = up(p)
		local d = root and (root.Position - pos).Magnitude or math.huge
		if root and d < bestD then
			best, bestD = root.Position, d
		end
	end
	return best, bestD
end

local function placeFoes(s: Session, flag: string)
	for _, f in L.foes(s.def, s.state) do
		if (flag == "" or f.from == flag) and not s.foes[f.at] then
			local at = s.place.site.marks[f.at]
			s.foes[f.at] =
				spawnFoe(s, f.at, f.kind, if f.awake and flag ~= "" then nearestTo(s, at.Position) else nil)
		end
	end
end

local function clearFoes(s: Session)
	for _, z in s.foes do
		zs.despawn(z)
	end
	for _, z in s.extra do
		zs.despawn(z)
	end
	table.clear(s.foes)
	table.clear(s.extra)
end

-- the story -----------------------------------------------------------------------------------------------------------
local fill: (Session) -> ()

local function film(s: Session, id: string)
	for p in s.members do
		if rootOf(p) then
			cine.play(p, id, s.place.site.at.Position, nil, 1, { world = s.def.world })
		end
	end
end

local function radio(s: Session, key: string, voice: string?)
	for p in s.members do
		Net.fire(p, "Radio", "ch.voice." .. (voice or "ines"), key, voice or "ines")
	end
end

local function setFlag(s: Session, flag: string)
	if s.state.flags[flag] then
		return
	end
	s.state.flags[flag] = true
	log:info("%s: %s %s", s.host.Name, s.def.id, flag)
	for _, d in s.def.opens do
		if d.flag == flag then
			setDoor(s, d.door, true)
		end
	end
	placeFoes(s, flag)
	data.saveSoon(s.host)
	fill(s)
	push(s)
	local goal = L.goal(s.def, s.state)
	tell(s, "flag", flag, goal and goal.id)
	local line = "ch." .. s.def.id .. ".say." .. flag
	if require(Shared.Localization).has(line) then
		radio(s, line, s.def.voices[flag])
	end
end

local function give(s: Session, p: Player, row: any)
	local n = math.max(1, math.floor(row.n * hard(s).loot + 0.5))
	if row.item then
		if not inv.addItem(p, row.item, n) then
			Net.fire(p, "Notify", "ch.full")
			return
		end
		Net.fire(p, "Notify", "ch.got", { item = Config.get("Items")[row.item].nameKey, n = n })
	else
		for q in s.members do -- ammunition is shared
			ammo.add(q, row.ammo, n)
			Net.fire(q, "Notify", "ch.got", { item = "ammo." .. row.ammo, n = n })
		end
	end
	s.state.loot[row.at] = true
	push(s)
	fill(s)
end

local function openDoor(s: Session, p: Player, id: string)
	local d = s.place.site.doors[id]
	if d.model:GetAttribute("Open") then
		-- nobody gets shut into the frame
		for q in s.members do
			local r = rootOf(q)
			if r and (r.Position - d.solid.Position).Magnitude < 3.6 then
				return
			end
		end
		setDoor(s, id, false)
		return
	end
	if s.boss and id == s.def.arena.door then
		Net.fire(p, "Notify", "ch.door.sealed")
		return
	end
	local ok, why = L.door(s.def, d.needs, s.state)
	if ok then
		setDoor(s, id, true)
	else
		tell(s, "locked", d.solid.Position)
		Net.fire(p, "Notify", "ch.door." .. L.doorHint(why, s.state))
	end
end

local startBoss: (Session) -> ()
local finish: (Session) -> ()
local join: (Session, Player, Vector3?) -> ()

-- the person at the end of the chapter (Ines, Tomas): first a film, then the question to the host
local function askInes(s: Session, p: Player)
	if not s.state.flags.warden then
		return
	end
	if not s.state.flags.ines then
		film(s, s.def.films.person)
		setFlag(s, "ines")
		task.delay(cine.length(s.def.films.person), function()
			if not s.over and s.host.Parent and not s.state.flags.choice then
				Net.fire(s.host, "ChapterFx", "choice")
			end
		end)
	else
		Net.fire(p, "ChapterFx", "choice")
	end
end

-- a lit number on a tuning stand; the stand leans back
local function numberPlate(s: Session, at: CFrame, n: number): TextLabel
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Transparency, p.Size = "Number", true, 1, Vector3.new(1.2, 0.95, 0.05)
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CFrame = at * CFrame.Angles(math.rad(-24), 0, 0) * CFrame.new(0, 0, 0.06)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.PixelsPerStud, gui.LightInfluence, gui.Brightness = Enum.NormalId.Back, 60, 0, 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.TextScaled = UDim2.fromScale(1, 1), 1, true
	t.Font, t.TextColor3, t.Text = Enum.Font.Code, Color3.fromRGB(255, 176, 90), tostring(n)
	t.Parent = gui
	gui.Parent = p
	p.Parent = s.things
	return t
end

local function turnDial(s: Session, p: Player, u: any, i: number, face: TextLabel)
	local k = s.def.dials
	local why = L.blocked(u, s.state)
	if why == "need" then
		Net.fire(p, "Notify", "ch.need.dial")
	end
	if why then
		return
	end
	s.dials[i] = L.turn(k, s.dials[i])
	face.Text = tostring(s.dials[i])
	tell(s, "dial", s.place.site.marks[k.at[i]].Position)
	if L.tuned(k, s.dials) then
		setFlag(s, k.flag)
	end
end

-- everything that can be used now, from the state
function fill(s: Session)
	s.things:ClearAllChildren()
	local marks = s.place.site.marks
	local f = s.state.flags
	for id, d in s.place.site.doors do
		local at = d.solid.CFrame
		if d.needs == "end" or (d.needs == "sealed" and not d.model:GetAttribute("Open")) then
			continue
		end
		local part = prompt(
			s,
			at,
			"Door_" .. id,
			"ch.door",
			if d.model:GetAttribute("Open") then "ch.close" else "ch.open",
			0
		)
		local pp = part:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt
		pp.MaxActivationDistance = 7
		onUse(s, part, function(p)
			openDoor(s, p, id)
			part:SetAttribute("ActionKey", if d.model:GetAttribute("Open") then "ch.close" else "ch.open")
		end)
	end
	for _, u in s.def.use do
		if u.dials then
			for i, at in s.def.dials.at do
				local face =
					numberPlate(s, marks[at], if f[u.gives] then s.def.dials.answer[i] else s.dials[i] or 0)
				if not f[u.gives] then
					local part = prompt(
						s,
						marks[at] * CFrame.new(0, -2, 0.6),
						"Dial_" .. i,
						"ch.use.tune",
						"ch.do.tune",
						u.hold
					)
					onUse(s, part, function(p)
						turnDial(s, p, u, i, face)
					end)
				end
			end
			continue
		end
		if f[u.gives] then
			continue
		end
		local part = prompt(s, marks[u.at], "Use_" .. u.id, "ch.use." .. u.id, "ch.do." .. u.id, u.hold)
		if u.glow then
			glow(part, Color3.fromRGB(255, 214, 150), 7)
			if u.glow ~= "light" then -- "light": the thing itself already stands there
				piece(s, "item_" .. u.id, marks[u.at], part)
			end
		end
		onUse(s, part, function(p)
			local why, missing = L.blocked(u, s.state)
			if why == "have" then
				return
			elseif why == "need" then
				tell(s, "locked", part.Position)
				Net.fire(p, "Notify", "ch.need." .. tostring(missing))
				return
			end
			if u.id == s.def.gift.use then
				local prof = data.get(s.host)
				if prof then
					prof.owned.weapons[s.def.weapon] = true
				end
				for q in s.members do
					inv.giveWeapon(q, s.def.weapon)
					ammo.add(q, s.def.gift.ammo, s.def.gift.n)
				end
			end
			setFlag(s, u.gives)
			if u.gives == "power" then
				tell(s, "power")
			end
		end)
	end
	if not f.keycard then
		local part = prompt(s, marks.SafeBox, "SafeBox", "ch.use.safe", "ch.do.safe", 0.3)
		onUse(s, part, function(p)
			Net.fire(p, "ChapterFx", "keypad")
		end)
	end
	for _, d in s.def.docs do
		local part =
			prompt(s, marks[d.at], "Doc_" .. d.id, "ch." .. s.def.id .. ".doc." .. d.id .. ".t", "ch.read", 0)
		piece(s, "item_paper", marks[d.at], part)
		if not s.state.docs[d.id] then
			glow(part, Color3.fromRGB(230, 226, 200), 5)
		end
		onUse(s, part, function(p)
			local new = not s.state.docs[d.id]
			s.state.docs[d.id] = true
			local light = part:FindFirstChildOfClass("PointLight")
			if light then
				light:Destroy()
			end
			Net.fire(p, "ChapterFx", "doc", s.def.id, d.id)
			if new then
				push(s)
			end
		end)
	end
	for _, l in s.def.loot do
		if not s.state.loot[l.at] then
			local part = prompt(
				s,
				marks[l.at],
				"Loot_" .. l.at,
				if l.item then Config.get("Items")[l.item].nameKey else "ammo." .. l.ammo,
				"ch.take",
				0.2
			)
			glow(part, Color3.fromRGB(200, 226, 210), 5)
			piece(
				s,
				if l.item then (if l.item == "FRAG" then "item_ammo" else "item_med") else "item_ammo",
				marks[l.at],
				part
			)
			onUse(s, part, function(p)
				if not s.state.loot[l.at] then
					give(s, p, l)
				end
			end)
		end
	end
	local rec = prompt(s, marks[s.def.save], "Recorder", "ch.recorder", "ch.save", 0.5)
	glow(rec, Color3.fromRGB(255, 190, 120), 8)
	onUse(s, rec, function(_)
		s.state.safe = true
		for q in s.members do
			local hum = q.Character and q.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				hum.Health = hum.MaxHealth
			end
		end
		data.saveSoon(s.host)
		tell(s, "saved")
	end)
	if f.warden then
		local who = s.def.person
		if not who.goes or s.state.choice ~= who.goes then
			local body: Model
			if who.piece then
				body = LevelMesh.piece(LevelMesh.load(s.def.id), who.piece, false)
				local bump = Instance.new("Part") -- nobody walks through them
				bump.Name, bump.Anchored, bump.Transparency = "Bump", true, 1
				bump.CanQuery, bump.CanTouch = false, false
				bump.Size = Vector3.new(1.8, who.height, 1.5)
				bump.CFrame = body:GetPivot() * CFrame.new(0, who.height / 2, 0)
				bump.Parent = body
			else
				body = Folk.person(who.body, who.height)
			end
			body.Name = "Ines"
			body:PivotTo(marks.Ines)
			body.Parent = s.things
		end
		if not f.choice then
			local part = prompt(s, marks.Ines * CFrame.new(0, 3, -2), "Ines", who.name, "ch.talk", 0.3)
			onUse(s, part, function(p)
				askInes(s, p)
			end)
		end
	end
	if s.boss then
		local k = s.def.boss.panel
		for _, id in s.def.boss.panels do
			local part = prompt(s, marks[id], id, k.name, k.action, k.hold)
			local spark = Color3.fromRGB(k.color[1], k.color[2], k.color[3])
			local ready = os.clock() >= (s.panels[id] or 0) and (not s.def.boss.speaks or s.live == id)
			glow(part, spark, if ready then 16 else 0)
			onUse(s, part, function(p)
				CS.throwPanel(s, p, id)
			end)
		end
	end
end

-- the boss ------------------------------------------------------------------------------------------------------------
local function roomHas(s: Session, room: string, pos: Vector3): boolean
	local r = s.place.site.rooms[room]
	local q = s.place.site.at:PointToObjectSpace(pos)
	return q.X > r[1].X
		and q.X < r[2].X
		and q.Z > r[1].Z
		and q.Z < r[2].Z
		and q.Y > r[1].Y - 1
		and q.Y < r[2].Y + 1
end
CS.roomHas = roomHas

local function bossStunned(s: Session): boolean
	return os.clock() < s.bossUntil.stun
end

-- the boss sings through another horn (none while he is silenced)
local function sing(s: Session, id: string?)
	s.live = id
	tell(s, "speaks", id and s.place.site.marks[id].Position)
	fill(s)
end

function startBoss(s: Session)
	local b = s.def.boss
	local z = spawnFoe(s, b.at, b.kind, nil)
	if not z then
		return
	end
	s.boss = z
	s.bossUntil = { slam = os.clock() + b.slam.every + 6, stun = 0, called = false, waitFrom = 0, song = 0 }
	s.live = nil
	table.clear(s.panels)
	setDoor(s, s.def.arena.door, false)
	z.model:SetAttribute("Boss", b.kind)
	z.extra.speedMult = 1
	z.busyUntil = os.clock() + cine.length(s.def.films.boss)
	z.extra.resist = function(amount: number, info: any): number
		local from = info and info.player and rootOf(info.player)
		local pos = if from then from.Position else info and info.pos
		if typeof(pos) ~= "Vector3" then
			return amount
		end
		local k = L.shield(b, z.root.CFrame.LookVector, pos - z.root.Position, bossStunned(s))
		if k == b.shield then
			tell(s, "spark", z.root.Position + z.root.CFrame.LookVector * 2.5, b.look)
		end
		return amount * k
	end
	-- what the boss wears, made in Blender
	if b.bare and s.place.site.real then
		for _, d in z.model:GetChildren() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Art_" then
				d.Transparency = 1
			end
		end
	end
	for _, g in b.gear do
		local gear = LevelMesh.piece(LevelMesh.load(s.def.id), g[1], false)
		gear.Name = g[1]
		local follow = (z.model:FindFirstChild(g[2]) or z.root) :: BasePart
		gear:PivotTo(follow.CFrame * g[3])
		for _, part in gear:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored, part.CanCollide, part.CanQuery, part.Massless = false, false, false, true
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = follow, part
				w.Parent = part
			end
		end
		gear.Parent = z.model
	end
	-- whoever is still outside is brought in: the gate is shut now
	for p in s.members do
		local root = up(p)
		if root and not roomHas(s, s.def.arena.room, root.Position) then
			anti.exempt(p, 4);
			(p.Character :: Model):PivotTo(s.place.site.marks.Arena * CFrame.new(rng:NextNumber(-5, 5), 3, 8))
		end
		Net.fire(p, "BossState", "spawn", b.kind)
	end
	film(s, s.def.films.boss)
	fill(s)
	push(s)
end

local function endBoss(s: Session)
	local z = s.boss
	s.boss = nil
	if z and z.state ~= "Dead" then
		zs.despawn(z)
	end
	for _, e in s.extra do
		zs.despawn(e)
	end
	table.clear(s.extra)
	if s.live then
		s.live = nil
		tell(s, "speaks", nil)
	end
	setDoor(s, s.def.arena.door, true)
	for p in s.members do
		Net.fire(p, "BossState", "defeated", s.def.boss.kind)
	end
end

function CS.throwPanel(s: Session, p: Player, id: string): boolean
	local b, z = s.def.boss, s.boss
	local now = os.clock()
	if not z then
		return false
	end
	if now < (s.panels[id] or 0) then
		Net.fire(p, "Notify", b.panel.wait, { s = math.ceil(s.panels[id] - now) })
		return false
	end
	if b.speaks and s.live ~= id then
		-- a silent horn: nothing to cut, only current
		s.panels[id] = now + 3
		tell(s, "spark", s.place.site.marks[id].Position, b.look)
		vitals.damage(p, b.sting, s.place.site.marks[id].Position, "hazard")
		Net.fire(p, "Notify", "ch.horn.wrong")
		return false
	end
	s.panels[id] = now + b.recharge
	if b.speaks then
		s.live = nil
		s.bossUntil.song = now + b.warn + b.stun
		tell(s, "speaks", nil)
	end
	for q in s.members do
		for kind, n in b.supply do
			ammo.add(q, kind, n)
		end
	end
	local at = s.place.site.marks[id]
	local centre =
		Vector3.new(at.Position.X, s.place.site.marks.Arena.Position.Y + 0.2, at.Position.Z + b.out)
	if not b.cut then
		Eco.warn(centre, b.reach, b.warn)
	end
	tell(s, "panel", if b.cut then at.Position else centre, b.warn)
	task.delay(b.warn, function()
		if s.over or s.boss ~= z then
			return
		end
		tell(s, "shock", if b.cut then at.Position else centre, b.reach, b.look)
		local flat = Vector3.new(1, 0, 1)
		if (b.cut or ((z.root.Position - centre) * flat).Magnitude <= b.reach) and z.state ~= "Dead" then
			s.bossUntil.stun = os.clock() + b.stun
			zs.stun(z, b.stun)
			tell(s, "stun", z.model, b.stun, b.look)
		end
	end)
	task.delay(b.recharge, function()
		if s.boss == z and not s.over then
			fill(s)
		end
	end)
	fill(s)
	return true
end

local function bossTick(s: Session, now: number)
	local b, z = s.def.boss, s.boss
	if z.state == "Dead" then
		return
	end
	if not z.model.Parent or not z.root.Parent then
		endBoss(s) -- taken away by something else: he waits for the next visit
		fill(s)
		return
	end
	-- nobody left standing: the fight starts again when they come back
	local alive = false
	for p in s.members do
		local root = up(p)
		if root and roomHas(s, s.def.arena.room, root.Position) then
			alive = true
		end
	end
	if not alive then
		if s.bossUntil.waitFrom == 0 then
			s.bossUntil.waitFrom = now
		elseif now - s.bossUntil.waitFrom > 3 then
			endBoss(s)
			fill(s)
			push(s)
		end
		return
	end
	s.bossUntil.waitFrom = 0
	if b.speaks and now >= s.bossUntil.song then
		s.bossUntil.song = now + b.speaks
		sing(s, L.horn(b.panels, s.panels, s.live, now, rng:NextNumber()))
	end
	local prey, dist = nearestTo(s, z.root.Position)
	if prey then
		z.noisePos, z.noiseT = prey, now
	end
	if z.hp / z.maxHp <= b.rage and not s.bossUntil.called then
		s.bossUntil.called = true
		z.extra.speedMult = b.rageSpeed
		tell(s, "rage", z.root.Position)
		for _, mark in b.calls do
			local e = spawnFoe(s, mark, b.callKind, prey)
			if e then
				table.insert(s.extra, e)
			end
		end
	end
	if
		now >= s.bossUntil.slam
		and prey
		and dist <= b.slam.range
		and not bossStunned(s)
		and now >= z.busyUntil
	then
		s.bossUntil.slam = now + b.slam.every
		local at = Vector3.new(prey.X, s.place.site.marks.Arena.Position.Y + 0.2, prey.Z)
		local wait = b.slam.warn + hard(s).warn
		z.busyUntil = now + wait + 0.4
		z.hum:MoveTo(z.root.Position)
		z.model:SetAttribute("Attacking", now)
		Eco.warn(at, b.slam.radius, wait)
		tell(s, "windup", z.root.Position)
		task.delay(wait, function()
			if s.over or s.boss ~= z or z.state == "Dead" or bossStunned(s) then
				return
			end
			tell(s, "slam", at)
			for p in s.members do
				local root = up(p)
				if root and ((root.Position - at) * Vector3.new(1, 0, 1)).Magnitude <= b.slam.radius then
					vitals.damage(p, b.slam.damage, at, "boss")
				end
			end
		end)
	end
end

-- way out -------------------------------------------------------------------------------------------------------------
local function living(s: Session): number
	for i = #s.extra, 1, -1 do
		if s.extra[i].state == "Dead" or not s.extra[i].model.Parent then
			table.remove(s.extra, i)
		end
	end
	return #s.extra
end

local function escapeTick(s: Session, now: number, dt: number)
	local e = s.def.escape
	if not s.escapeAt then
		s.escapeAt = now + e.seconds
		s.nextChaser = now + 4
		tell(s, "alarm", e.seconds)
		push(s)
		-- the next chapter's house is put up while they run, so the story can go straight on
		if s.def.next then
			task.spawn(function()
				local pl = freePlace(s.def.next)
				if pl then
					pl.busy = false
				end
			end)
		end
	end
	local left = (s.escapeAt :: number) - now
	local exit = s.place.site.marks.ExitZone.Position
	local there, all = 0, 0
	for p in s.members do
		local root = up(p)
		if root then
			all += 1
			if (root.Position - exit).Magnitude <= e.reach then
				there += 1
			end
			if left <= 0 then
				vitals.damage(p, 4 * dt, nil, "hazard") -- the smoke
			end
		end
	end
	if there > 0 then
		s.exitFrom = s.exitFrom or now
		if there == all or now - (s.exitFrom :: number) > 12 then
			finish(s)
			return
		end
	else
		s.exitFrom = nil
	end
	if now >= s.nextChaser and living(s) < e.max then
		local hunted = if e.hunted and s.state.choice == "take" then e.hunted else 1
		s.nextChaser = now + (if e.seconds - left > e.after then e.every * 0.7 else e.every) * hunted
		local spots = {}
		for _, id in e.spots do
			local at = s.place.site.marks[id].Position
			local _, d = nearestTo(s, at)
			if d > 26 and d < 130 then
				table.insert(spots, { id, d })
			end
		end
		table.sort(spots, function(a, b)
			return (a[2] :: number) < (b[2] :: number)
		end)
		if #spots > 0 then
			local spot = spots[rng:NextInteger(1, math.min(3, #spots))][1] :: string
			local at = s.place.site.marks[spot].Position
			local z = spawnFoe(s, spot, e.kinds[rng:NextInteger(1, #e.kinds)], nearestTo(s, at))
			if z then
				z.extra.speedMult = 1
				table.insert(s.extra, z)
			end
		end
	end
end

-- sessions ------------------------------------------------------------------------------------------------------------
local function bring(s: Session, p: Player, at: CFrame)
	anti.exempt(p, 8)
	pcall(function()
		p:RequestStreamAroundAsync(at.Position, 5)
	end)
	local char = p.Character
	local root = rootOf(p)
	if char and root then
		root.AssemblyLinearVelocity = Vector3.zero
		char:PivotTo(at * CFrame.new(rng:NextNumber(-3, 3), 3.2, rng:NextNumber(-1, 2)))
		Net.fire(p, "ChapterFx", "face", at.LookVector)
		stance.setFlashlight(p, true)
	end
end

local function sendBack(p: Player, to: Vector3)
	local char = p.Character
	if char and rootOf(p) then
		anti.exempt(p, 6)
		pcall(function()
			p:RequestStreamAroundAsync(to, 4)
		end)
		char:PivotTo(CFrame.new(to + Vector3.new(0, 1, 0)))
	end
end

local function remove(s: Session, p: Player, reason: string, stay: boolean?)
	local back = s.members[p]
	s.members[p] = nil
	inside[p] = nil
	if p.Parent then
		p:SetAttribute("Chapter", nil)
		p:SetAttribute("ChapterHost", nil)
		p:SetAttribute("StoryDifficulty", nil)
		Net.fire(p, "ChapterState", nil)
		Net.fire(p, "ChapterFx", "left", reason)
		if s.boss then
			Net.fire(p, "BossState", "defeated", s.def.boss.kind)
		end
		if back and not stay then
			sendBack(p, back)
		end
	end
end

local function close(s: Session, reason: string, stay: boolean?)
	if s.over then
		return
	end
	s.over = true
	sessions[s.host] = nil
	clearFoes(s)
	if s.boss then
		zs.despawn(s.boss)
		s.boss = nil
	end
	for p in table.clone(s.members) do
		remove(s, p, reason, stay)
	end
	s.things:Destroy()
	s.place.busy = false
end
CS.close = function(host: Player, reason: string)
	local s = sessions[host]
	if s then
		close(s, reason)
	end
end

local function pay(s: Session, p: Player)
	local prof = data.get(p)
	if not prof then
		return nil
	end
	local host = p == s.host
	local key = if host then s.def.id else "guest_" .. s.def.id
	local first = not prof.story.paid[key]
	prof.story.paid[key] = true
	local r = if not first then s.def.again elseif host then s.def.reward else cfg().guest
	economy.add(p, "credits", r.credits, "mission")
	progression.addXp(p, r.xp, "mission")
	if (r.tokens or 0) > 0 then
		economy.add(p, "tokens", r.tokens, "mission")
	end
	data.saveSoon(p)
	return r
end

-- the campaign goes on: the same team, the next chapter; everybody keeps the place in the open world they came from
local function goOn(s: Session)
	local def = s.def.next and L.byId(cfg(), s.def.next)
	local prof = data.get(s.host)
	if not def or not prof or L.done(def, L.read(prof.story.chapters[def.id])) or not up(s.host) then
		close(s, "done")
		return
	end
	local back = table.clone(s.members)
	close(s, "done", true)
	local ok = CS.start(s.host, def.id, false, back[s.host])
	for p, at in back do
		if p ~= s.host and p.Parent and not inside[p] then
			local new = sessions[s.host]
			if ok and new and up(p) then
				join(new, p, at)
			else
				sendBack(p, at)
			end
		end
	end
	if not ok and s.host.Parent then
		sendBack(s.host, back[s.host])
	end
end

function finish(s: Session)
	if s.state.flags.out then
		return
	end
	setFlag(s, "out")
	s.state.runs += 1
	s.escapeAt = nil
	clearFoes(s)
	local id = s.def.films[if s.state.choice == "take" then "take" else "leave"]
	local members = {}
	for p in s.members do
		table.insert(members, p)
		Net.fire(p, "ChapterFx", "done", s.def.id, pay(s, p))
	end
	film(s, id)
	CS.Finished:Fire(s.host, s.def.id, members)
	task.delay(cine.length(id), function()
		goOn(s)
	end)
end

function join(s: Session, p: Player, back: Vector3?)
	local root = rootOf(p)
	s.members[p] = back or (if root then root.Position else Vector3.new(0, 10, 0))
	inside[p] = s
	p:SetAttribute("Chapter", s.def.id)
	p:SetAttribute("ChapterHost", s.host.UserId)
	p:SetAttribute("StoryDifficulty", s.host:GetAttribute("Difficulty"))
	Net.fire(p, "ChapterFx", "begin", s.def.id)
	bring(s, p, s.place.site.marks[if s.state.safe then s.def.safe else s.def.start])
	push(s)
end

local function free(p: Player): string?
	if inside[p] or sessions[p] then
		return "inside"
	elseif not up(p) then
		return "dead"
	elseif p:GetAttribute("HorrorSite") or p:GetAttribute("VehicleRole") then
		return "busy"
	end
	return nil
end

local starting: { [Player]: boolean } = {}
function CS.start(p: Player, id: string, again: boolean?, back: Vector3?): (boolean, string?)
	local def = L.byId(cfg(), id)
	local prof = data.get(p)
	if not def or not prof then
		return false, "unknown"
	end
	local why = free(p)
	if why or starting[p] then
		return false, why or "busy"
	end
	starting[p] = true
	Net.fire(p, "ChapterFx", "load", id)
	local place = freePlace(id)
	starting[p] = nil
	prof = data.get(p)
	if not place then
		Net.fire(p, "ChapterFx", "left", "full")
		return false, "full"
	end
	why = free(p)
	if not prof or not p.Parent or why then
		place.busy = false
		Net.fire(p, "ChapterFx", "left", why or "busy")
		return false, why or "busy"
	end
	local state = L.read(prof.story.chapters[id])
	if again or L.done(def, state) then
		L.again(state)
	end
	prof.story.chapters[id] = state
	local things = Instance.new("Folder")
	things.Name = "Things"
	things.Parent = place.folder
	local s: Session = {
		def = def,
		host = p,
		state = state,
		members = {},
		place = place,
		things = things,
		foes = {},
		extra = {},
		boss = nil,
		bossUntil = { slam = 0, stun = 0, called = false, waitFrom = 0, song = 0 },
		dials = {},
		live = nil,
		panels = {},
		escapeAt = nil,
		nextChaser = 0,
		exitFrom = nil,
		warm = 0,
		over = false,
	}
	sessions[p] = s
	for doorId in place.site.doors do
		setDoor(s, doorId, false)
	end
	for _, d in def.opens do
		if state.flags[d.flag] then
			setDoor(s, d.door, true)
		end
	end
	fill(s)
	join(s, p, back)
	placeFoes(s, "")
	if not next(state.flags) then
		film(s, def.film)
	end
	log:info("%s plays %s (place %d, step %d)", p.Name, id, place.index + 1, select(2, L.goal(def, state)))
	return true, nil
end

function CS.join(p: Player, hostId: number): (boolean, string?)
	local host = Players:GetPlayerByUserId(hostId)
	local s = host and sessions[host]
	if not s or not host then
		return false, "gone"
	end
	local why = free(p)
	if why then
		return false, why
	end
	local n = 0
	for _ in s.members do
		n += 1
	end
	if n >= Config.get("Party").modes.elite.size then
		return false, "full"
	end
	local mate = table.find(party.onlinePlayers(host), p) ~= nil
	if not mate then
		local ok, friend = pcall(function()
			return p:IsFriendsWithAsync(host.UserId)
		end)
		if not ok or not friend then
			return false, "friends"
		end
	end
	join(s, p)
	for q in s.members do
		Net.fire(q, "Notify", "ch.joined", { name = p.DisplayName })
	end
	return true, nil
end

function CS.leave(p: Player): boolean
	local s = inside[p]
	if not s then
		return false
	end
	if s.host == p then
		data.saveSoon(p)
		close(s, "left")
	else
		remove(s, p, "left")
		push(s)
	end
	return true
end

-- host -> running story
function CS.sessions(): { [Player]: any }
	return sessions
end

function CS.sessionOf(p: Player): any
	return inside[p]
end

-- DeathService: where somebody who died in a story comes back
function CS.respawnAt(p: Player): Vector3?
	local s = inside[p]
	if not s then
		return nil
	end
	local m = s.place.site.marks
	if s.boss then
		for q in s.members do
			if q ~= p and up(q) then
				return m.Arena.Position + Vector3.new(0, 3, 10)
			end
		end
	end
	return m[if s.state.safe then s.def.safe else s.def.start].Position + Vector3.new(0, 3, 0)
end

local function tick(s: Session, now: number, dt: number)
	s.state.time += dt
	for mark, z in s.foes do
		if z.state == "Dead" then
			s.state.dead[mark] = true
			s.foes[mark] = nil
		elseif not z.model.Parent then
			s.foes[mark] = nil
		elseif roomHas(s, "Safe", z.root.Position) then
			z.model:PivotTo(s.place.site.marks[mark] + Vector3.new(0, 3, 0)) -- nothing gets into the safe room
			z.noisePos, z.target = nil, nil
		end
	end
	local f = s.state.flags
	if s.boss then
		bossTick(s, now)
	elseif f[s.def.boss.wakes] and not f.warden then
		-- the boss wakes when everybody is in the arena, or ten seconds after the first one
		local n, all = 0, 0
		for p in s.members do
			local root = up(p)
			if root then
				all += 1
				if roomHas(s, s.def.arena.room, root.Position) then
					n += 1
				end
			end
		end
		if n == 0 then
			s.bossUntil.waitFrom = 0
		elseif s.bossUntil.waitFrom == 0 then
			s.bossUntil.waitFrom = now
		end
		if n > 0 and (n == all or now - s.bossUntil.waitFrom > 10) then
			startBoss(s)
		end
	elseif f.choice and not f.out then
		escapeTick(s, now, dt)
	end
end

function CS:Start()
	table.insert(
		conns,
		zs.Died:Connect(function(z: any)
			local s = z.extra and z.extra.chapter
			if s and s.boss == z then
				endBoss(s)
				tell(s, "slain", z.root.Position)
				setFlag(s, "warden")
			end
		end)
	)
	table.insert(
		conns,
		data.Unloading:Connect(function(p: Player)
			local s = inside[p]
			if s and s.host == p then
				close(s, "host") -- the save already holds everything; friends go back where they came from
			elseif s then
				remove(s, p, "left", true)
				push(s)
			end
		end)
	)
	Net.on("ChapterStart", function(p, id: string, again: boolean?)
		local ok, why = CS.start(p, id, again)
		return { ok = ok, why = why }
	end)
	Net.on("ChapterLeave", function(p)
		return { ok = CS.leave(p) }
	end)
	Net.on("ChapterCode", function(p, code: string)
		local s, root = inside[p], up(p)
		if not s or not root or s.state.flags.keycard then
			return { ok = false }
		end
		if (root.Position - s.place.site.marks.SafeBox.Position).Magnitude > cfg().reach then
			return { ok = false }
		end
		if not L.code(s.def, code) then
			return { ok = false }
		end
		setFlag(s, "keycard")
		return { ok = true }
	end)
	Net.on("ChapterChoice", function(p, take: boolean)
		local s, root = inside[p], up(p)
		if not s or not root or not s.state.flags.ines or s.state.flags.choice then
			return { ok = false }
		end
		if p ~= s.host then
			Net.fire(p, "Notify", "ch.hostChooses")
			return { ok = false }
		end
		if (root.Position - s.place.site.marks.Ines.Position).Magnitude > cfg().reach then
			return { ok = false }
		end
		s.state.choice = if take then "take" else "leave"
		setFlag(s, "choice")
		radio(s, "ch." .. s.def.id .. ".say." .. s.state.choice, s.def.voices[s.state.choice])
		return { ok = true }
	end)
	Net.on("ChapterList", function(p)
		local prof = data.get(p)
		local out: { [string]: any } = { chapters = {} }
		for _, def in cfg().list do
			local raw = prof and prof.story.chapters[def.id]
			local st = L.read(raw)
			table.insert(out.chapters, {
				id = def.id,
				n = def.n,
				started = next(st.flags) ~= nil,
				progress = L.progress(def, st),
				runs = st.runs,
				time = math.floor(st.time),
				docs = st.docs,
				totalDocs = #def.docs,
			})
		end
		return out
	end)
	running = true
	task.spawn(function()
		local last = os.clock()
		while running do
			task.wait(cfg().tick)
			local now = os.clock()
			for _, s in table.clone(sessions) do
				if not s.over then
					local ok, err = pcall(tick, s, now, now - last)
					if not ok then
						log:warn("tick: %s", tostring(err))
					end
				end
			end
			last = now
		end
	end)
	-- the first level is built while everybody is still in the menu: it is the menu's picture and the first story
	task.spawn(function()
		task.wait(cfg().site.early)
		if running and #places == 0 then
			local pl = freePlace(cfg().list[1].id)
			if pl then
				pl.busy = false
				Workspace:SetAttribute("MenuScene", pl.site.at.Position)
			end
		end
	end)
	log:info("%d story chapters", #cfg().list)
end

-- Studio admin / tests ------------------------------------------------------------------------------------------------
function CS.setFlag(p: Player, flag: string): boolean
	local s = inside[p]
	if not s then
		return false
	end
	if flag == "choice" then
		s.state.choice = "take"
	end
	setFlag(s, flag)
	return true
end

function CS.go(p: Player, mark: string): boolean
	local s = inside[p]
	local at = s and s.place.site.marks[mark]
	if not s or not at then
		return false
	end
	bring(s, p, at)
	return true
end

function CS:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
end

return CS
