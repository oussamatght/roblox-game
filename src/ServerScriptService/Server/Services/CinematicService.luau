--!strict
-- Phase E16 "more scenes and story": decides when the story scenes in Config.Story.cutscenes play.
--   world_<n>     : (E24, replaces arrive_<zone>, which it includes) the chapter film, the first time a player reaches
--                   world n's region on foot, not downed and with no infected close. Worlds without a region (12-20)
--                   play it when their trial is entered.
--   boss_reveal   : when a boss appears, for every player near it who has not met that boss yet; the boss holds
--                   still for the length of the scene.
--   boss_down     : (E24) when a boss dies, for the players near it.
--   victory_<n>   : (E24) when world n is completed (WorldProgressionService calls Cine.victory).
-- While a scene plays the player cannot be hurt (CinematicUntil, checked by VitalsService). A scene that arrives while
-- another plays waits for it. Seen scenes are saved in the profile (story.seen) so each plays once; Pause > Story
-- replays seen ones (StoryFilms / StoryReplay, only in the Fort so the protection cannot be abused).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Cinematic")
local Cine = {}
Cine.Deps = { "DataService", "ZoneService", "BossService", "ZombieService", "PlayerService" }

local data, zones, boss, zs: any
local pending: { [Player]: string } = {} -- player -> film id waiting for a calm moment
local lastReplay: { [Player]: number } = {}

function Cine:Init(all)
	data, zones, boss, zs = all.DataService, all.ZoneService, all.BossService, all.ZombieService
end

local function cfg(): any
	return Config.get("Story").cinematics
end

-- scene length in seconds (spoken lines can stretch a shot on the client; the margin covers that)
function Cine.length(id: string): number
	local scenes = Config.get("Story").cutscenes
	local def = scenes[id]
	local t = 0
	for _, s in def and def.shots or {} do
		if s.arrival and def.world then
			-- spliced arrival shots of the world's region
			for zid, z in Config.get("Zones") do
				if z.world == def.world and scenes["arrive_" .. zid] then
					for _, a in scenes["arrive_" .. zid].shots do
						t += a.t
					end
				end
			end
		else
			t += s.t or 0
		end
	end
	return t + cfg().protectMargin
end

local function seen(p: Player, id: string): boolean
	local prof = data.get(p)
	if not prof then
		return true
	end
	prof.story.seen = prof.story.seen or {}
	return prof.story.seen[id] == true
end

local function markSeen(p: Player, id: string)
	local prof = data.get(p)
	if prof then
		prof.story.seen = prof.story.seen or {}
		prof.story.seen[id] = true
	end
end

-- E48 (testers): mark every story film as seen, so jumping between worlds is not interrupted
function Cine.markAll(p: Player)
	for id in Config.get("Story").cutscenes do
		markSeen(p, id)
	end
	for _, w in Config.get("Ecosystems").worlds do
		markSeen(p, "boss_" .. w.boss)
	end
	pending[p] = nil
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- plays now, or right after the scene the player is watching (server time)
function Cine.play(p: Player, id: string, anchor: Vector3?, subject: string?, scale: number?, opts: any?)
	local now = Workspace:GetServerTimeNow()
	local busy = p:GetAttribute("CinematicUntil")
	local start = if typeof(busy) == "number" and busy > now then busy else now
	p:SetAttribute("CinematicUntil", start + Cine.length(id))
	Net.fire(p, "Cutscene", id, anchor, subject, scale, opts)
end

-- E54: a manga film of the story (Config/Manga), once per player. `again` plays a seen one too.
function Cine.manga(p: Player, film: string, again: boolean?): boolean
	local id = "manga_" .. film
	if not Config.get("Story").cutscenes[id] or (seen(p, id) and not again) then
		return false
	end
	markSeen(p, id)
	Cine.play(p, id)
	return true
end

-- E24: the completion film of world n (after a boss_down scene, which the client plays first)
function Cine.victory(p: Player, world: number)
	local id = "victory_" .. world
	if not Config.get("Story").cutscenes[id] then
		return
	end
	task.delay(Config.get("Story").film.victoryDelay, function()
		local root = rootOf(p)
		if p.Parent and root then
			markSeen(p, id)
			Cine.play(p, id, root.Position, nil, 1, { world = world })
			local last = Config.get("Manga").victories[world]
			if last then
				Cine.manga(p, last)
			end
		end
	end)
end

local function calm(p: Player): boolean
	local root = rootOf(p)
	-- E48: never inside a horror place (the world film would play over the chase)
	if
		not root
		or p:GetAttribute("VehicleRole")
		or p:GetAttribute("Downed")
		or p:GetAttribute("HorrorSite")
		or p:GetAttribute("Chapter")
	then
		return false
	end
	local until_ = p:GetAttribute("CinematicUntil")
	if typeof(until_) == "number" and until_ > Workspace:GetServerTimeNow() then
		return false
	end
	local r = cfg().calmRadius
	for _, z in zs.all() do
		if z.state ~= "Dead" and (z.root.Position - root.Position).Magnitude < r then
			return false
		end
	end
	return true
end

-- ===== Pause > Story: what can be replayed, and the replay =====
local function bossWorld(bossId: string): number?
	for _, w in Config.get("Ecosystems").worlds do
		if w.boss == bossId then
			return w.id
		end
	end
	return nil
end

local function replay(p: Player, key: string): (boolean, string?)
	local root = rootOf(p)
	if not root or p:GetAttribute("Zone") ~= Config.get("Story").film.replayZone then
		return false, "story.err.fort"
	end
	local now = os.clock()
	local until_ = p:GetAttribute("CinematicUntil")
	if
		(lastReplay[p] or 0) > now or (typeof(until_) == "number" and until_ > Workspace:GetServerTimeNow())
	then
		return false, "story.err.busy"
	end
	if key ~= "intro" and not seen(p, key) then
		return false, "story.err.unseen"
	end
	local scenes = Config.get("Story").cutscenes
	local ahead = root.Position + root.CFrame.LookVector * 30
	local world = tonumber(string.match(key, "^world_(%d+)$") or string.match(key, "^victory_(%d+)$") or "")
	local bossId = string.match(key, "^boss_(.+)$") or string.match(key, "^down_(.+)$")
	if key == "intro" then
		Cine.play(p, "intro")
	elseif scenes[key] and string.match(key, "^manga_") then
		Cine.play(p, key)
	elseif world and scenes[key] then
		Cine.play(p, key, root.Position, nil, 1, { world = world, replay = true })
	elseif bossId and Config.get("Zombies")[bossId] then
		local zc = Config.get("Zombies")[bossId]
		local own = Config.get("Story").bossFilms[bossId]
		local film = if string.sub(key, 1, 5) == "boss_"
			then (own and own.reveal or "boss_reveal")
			else (own and own.down or "boss_down")
		Cine.play(
			p,
			film,
			ahead,
			bossId,
			zc.scale,
			{ world = bossWorld(bossId), standIn = true, replay = true }
		)
	else
		return false, "story.err.unseen"
	end
	lastReplay[p] = now + 3
	return true
end
Cine.replay = replay

function Cine:Start()
	local scenes = Config.get("Story").cutscenes
	local zcfg = Config.get("Zones")
	zones.Changed:Connect(function(p: Player, z: string)
		local w = z ~= "" and zcfg[z] and zcfg[z].world or 0
		local id = if w > 0 and scenes["world_" .. w] then "world_" .. w else "arrive_" .. z
		if z ~= "" and scenes[id] and not seen(p, id) then
			pending[p] = id
		end
	end)
	-- worlds without a region: their film plays when the trial starts
	local function watchTrial(p: Player)
		p:GetAttributeChangedSignal("Trial"):Connect(function()
			local w = p:GetAttribute("Trial")
			if typeof(w) ~= "number" then
				return
			end
			local id = "world_" .. w
			for _, z in zcfg do
				if z.world == w then
					return -- it has a region: the film plays there
				end
			end
			if scenes[id] and not seen(p, id) then
				task.delay(1.5, function()
					local root = rootOf(p)
					if root and p:GetAttribute("Trial") == w then
						markSeen(p, id)
						Cine.play(p, id, root.Position, nil, 1, { world = w })
					end
				end)
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		watchTrial(p)
	end
	Players.PlayerAdded:Connect(watchTrial)
	boss.Spawned:Connect(function(bossId: string, z: any)
		local own = Config.get("Story").bossFilms[bossId]
		local id = own and own.reveal or "boss_reveal"
		local key = "boss_" .. bossId
		local pos = z.root.Position
		local any = false
		local hintAfter = Config.get("BossKit").hintDelay
		for _, p in Players:GetPlayers() do
			local root = rootOf(p)
			if root and (root.Position - pos).Magnitude < cfg().bossRadius then
				local wait = hintAfter
				if not seen(p, key) then
					markSeen(p, key)
					Cine.play(p, id, pos, bossId, z.cfg.scale, { world = bossWorld(bossId) })
					any = true
					wait += Cine.length(id)
				end
				-- E25: how to beat it (its weak points), after the entrance scene
				if Config.get("BossKit").kits[bossId] then
					task.delay(wait, function()
						if p.Parent then
							Net.fire(p, "Notify", "boss.hint." .. bossId)
						end
					end)
				end
			end
		end
		if any then
			-- the boss poses for the camera instead of attacking frozen players
			zs.stun(z, Cine.length(id))
		end
	end)
	boss.Defeated:Connect(function(bossId: string, _participants: { Player }, pos: Vector3?)
		if not pos then
			return
		end
		local zc = Config.get("Zombies")[bossId]
		for _, p in Players:GetPlayers() do
			local root = rootOf(p)
			if root and (root.Position - pos).Magnitude < cfg().bossRadius then
				markSeen(p, "down_" .. bossId)
				local own = Config.get("Story").bossFilms[bossId]
				local film = own and own.down or "boss_down"
				Cine.play(p, film, pos, bossId, zc and zc.scale or 1, { world = bossWorld(bossId) })
			end
		end
	end)
	Net.on("StoryFilms", function(p: Player)
		local prof = data.get(p)
		local out = {}
		for k, v in (prof and prof.story.seen) or {} do
			if v == true then
				out[k] = true
			end
		end
		return out
	end)
	Net.on("StoryReplay", function(p: Player, key: string)
		local ok, why = replay(p, key)
		return { ok = ok, reason = why }
	end)
	Players.PlayerRemoving:Connect(function(p)
		pending[p] = nil
		lastReplay[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(cfg().checkEvery)
			for p, id in pending do
				local z = p:GetAttribute("Zone")
				local zc = if typeof(z) == "string" then zcfg[z] else nil
				local still = zc ~= nil
					and (id == "world_" .. tostring(zc.world) or id == "arrive_" .. tostring(z))
				if not p.Parent or not still then
					pending[p] = nil
				elseif calm(p) then
					pending[p] = nil
					markSeen(p, id)
					local root = rootOf(p)
					Cine.play(p, id, root and root.Position, nil, 1, { world = zc and zc.world })
					log:info("%s: %s", p.Name, id)
				end
			end
		end
	end)
end

return Cine
