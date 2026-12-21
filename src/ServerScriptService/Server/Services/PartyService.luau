--!strict
-- Phase E33 multiplayer parties (owner brief "FINAL MULTIPLAYER" + "reconnect, anti-cheat, leader handoff,
-- difficulty by party size, save progress, a friend joins me with their own data").
--   * Modes Duo (2) / Squad (4) / Elite Squad (6) from Config/Party; rules in Logic/Party (pure, specced).
--   * Invites: in-server invites (accept / decline, expiry), Roblox friend invites from the client (SocialService)
--     carry "party:<id>" launch data; a friend who arrives through one is offered the inviter's party.
--   * Ready check, leader start, 5 s countdown (cancelled by any change), launch to a world EVERY member has
--     unlocked; each member keeps their own save, progress and rewards.
--   * Matchmaking: queued parties of the same mode merge in this server; live servers also list open parties in
--     MemoryStore and the smaller party teleports to the bigger one. Timeout notice, cancel any time.
--   * Launch in place, or (live, strangers in this server) to a private reserved server with the whole party.
--   * Disconnect: the slot waits `disconnectGrace`, leadership passes at once; a rejoin in time restores the slot.
--     Live: the squad's server is remembered in MemoryStore so a player who lands elsewhere is offered a rejoin.
--   * Difficulty: every player carries PartySize (their party's online members); VitalsService scales the damage
--     they take, ZombieService / BossService scale health with the players near the fight (Config/Party.scaling).
-- SquadService keeps its API (members, sameSquad, Changed) on top of these parties.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local PartyLogic = require(Shared.Logic.Party)

local log = Logger.new("Party")
local Party = {}
-- no Deps on WorldProgressionService: it needs Missions -> Squad -> Party, a cycle. Party only calls it at
-- run time (launch), so it is taken from the full service table in Init.
Party.Deps = {}
Party.LazyDeps = { "WorldProgressionService" } -- used at run time only (tools/static_check.py)
Party.Changed = Signal.new() -- (partyId, memberUserIds)

type P = PartyLogic.Party
local parties: { [number]: P } = {}
local partyOf: { [number]: number } = {} -- userId -> party id
local invites: { [number]: { [number]: { party: number, from: number, expires: number } } } = {} -- invitee -> party
local names: { [number]: string } = {}
local queuedSince: { [number]: number } = {}
local warnedTimeout: { [number]: boolean } = {}
local reservedCode: string? = nil -- this server's own access code when it is a party's reserved server
local nextId = 0
local campaign: any

local function cfg(): any
	return Config.get("Party")
end

local function live(): boolean
	return not RunService:IsStudio()
end

function Party:Init(all)
	campaign = all.WorldProgressionService
end

local function newId(): number
	nextId += 1
	-- unique enough across servers for the reconnect / matchmaking records: time + server-local counter
	return (os.time() % 100000000) * 1000 + nextId % 1000
end

local function playerOf(userId: number): Player?
	return Players:GetPlayerByUserId(userId)
end

function Party.of(player: Player): P?
	local id = partyOf[player.UserId]
	return id and parties[id] or nil
end

-- online members as Players (a party of one when not in a party)
function Party.onlinePlayers(player: Player): { Player }
	local party = Party.of(player)
	if not party then
		return { player }
	end
	local out = {}
	for _, id in PartyLogic.online(party) do
		local p = playerOf(id)
		if p then
			table.insert(out, p)
		end
	end
	if #out == 0 then
		return { player }
	end
	return out
end

function Party.sizeOf(player: Player): number
	return #Party.onlinePlayers(player)
end

-- difficulty for a fight at `pos`: the bigger of (players within bossRange) and (largest party among them)
function Party.teamNear(pos: Vector3, range: number?): number
	local r = range or cfg().bossRange
	local near, biggest = 0, 1
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude <= r then
			near += 1
			biggest = math.max(biggest, Party.sizeOf(p))
		end
	end
	return math.max(1, near, biggest)
end

function Party.scale(n: number): { [string]: number }
	return PartyLogic.scale(cfg().scaling, n)
end

local function push(party: P)
	local view = PartyLogic.view(party, names, os.clock())
	local online = PartyLogic.online(party)
	for _, m in party.members do
		local p = playerOf(m.id)
		if p then
			Net.fire(p, "PartyState", view)
			p:SetAttribute("PartyId", party.id)
			p:SetAttribute("PartySize", #online)
			p:SetAttribute("PartyLeader", party.leader == m.id)
		end
	end
	local ids = {}
	for _, m in party.members do
		table.insert(ids, m.id)
	end
	Party.Changed:Fire(party.id, ids)
end

local function clearPlayer(userId: number)
	partyOf[userId] = nil
	local p = playerOf(userId)
	if p then
		Net.fire(p, "PartyState", nil)
		Net.fire(p, "SquadState", nil)
		p:SetAttribute("PartyId", nil)
		p:SetAttribute("PartySize", 1)
		p:SetAttribute("PartyLeader", nil)
	end
end

local function dissolve(party: P)
	for _, m in party.members do
		clearPlayer(m.id)
	end
	parties[party.id] = nil
	queuedSince[party.id] = nil
	warnedTimeout[party.id] = nil
	Party.Changed:Fire(party.id, {})
end

-- leave for good (button, kick, grace ran out)
function Party.leave(player: Player): boolean
	local party = Party.of(player)
	if not party then
		return false
	end
	local alive = PartyLogic.remove(party, player.UserId)
	clearPlayer(player.UserId)
	if alive then
		push(party)
	else
		dissolve(party)
	end
	return true
end

function Party.create(player: Player, mode: string): (boolean, string?)
	local existing = Party.of(player)
	if existing then
		-- a lone leader may just switch mode
		if existing.leader == player.UserId then
			local ok, why = PartyLogic.setMode(existing, player.UserId, mode, cfg().modes)
			if ok then
				push(existing)
			end
			return ok, why
		end
		return false, "inparty"
	end
	local party = PartyLogic.new(newId(), player.UserId, mode, cfg().modes)
	if not party then
		return false, "mode"
	end
	names[player.UserId] = player.DisplayName
	parties[party.id] = party
	partyOf[player.UserId] = party.id
	push(party)
	log:info("%s created a %s party", player.Name, mode)
	return true, nil
end

local function join(player: Player, party: P): (boolean, string?)
	if partyOf[player.UserId] == party.id then
		return false, "already"
	end
	if Party.of(player) then
		Party.leave(player)
	end
	local ok, why = PartyLogic.add(party, player.UserId)
	if not ok then
		return false, why
	end
	names[player.UserId] = player.DisplayName
	partyOf[player.UserId] = party.id
	push(party)
	return true, nil
end

function Party.invite(player: Player, userId: number): (boolean, string?)
	local target = playerOf(userId)
	if not target or target == player then
		return false, "target"
	end
	local party = Party.of(player)
	if not party then
		local ok, why = Party.create(player, "squad")
		if not ok then
			return false, why
		end
		party = Party.of(player)
	end
	if not party then
		return false, "noparty"
	end
	if partyOf[userId] == party.id then
		return false, "already"
	end
	if PartyLogic.isFull(party) then
		return false, "full"
	end
	invites[userId] = invites[userId] or {}
	invites[userId][party.id] =
		{ party = party.id, from = player.UserId, expires = os.clock() + cfg().inviteTimeout }
	Net.fire(target, "PartyInvited", party.id, player.DisplayName, party.mode)
	return true, nil
end

function Party.respond(player: Player, partyId: number, accept: boolean): (boolean, string?)
	local pending = invites[player.UserId]
	local inv = pending and pending[partyId]
	if not inv then
		return false, "noinvite"
	end
	pending[partyId] = nil
	local from = playerOf(inv.from)
	if not accept then
		if from then
			Net.fire(from, "Notify", "party.declined", { name = player.DisplayName })
		end
		return true, nil
	end
	if inv.expires < os.clock() then
		return false, "expired"
	end
	local party = parties[partyId]
	if not party then
		return false, "gone"
	end
	return join(player, party)
end

-- the older squad prompt answers by the inviter's user id
function Party.respondFrom(player: Player, fromUserId: number, accept: boolean): (boolean, string?)
	for partyId, inv in invites[player.UserId] or {} do
		if inv.from == fromUserId then
			return Party.respond(player, partyId, accept)
		end
	end
	return false, "noinvite"
end

local function launch(party: P, world: number)
	local members: { Player } = {}
	for _, id in PartyLogic.online(party) do
		local p = playerOf(id)
		if p then
			table.insert(members, p)
		end
	end
	party.countdownAt = nil
	party.queued = false
	queuedSince[party.id] = nil
	-- strangers share this server: the party moves to its own reserved server (live only)
	local strangers = false
	for _, p in Players:GetPlayers() do
		if partyOf[p.UserId] ~= party.id then
			strangers = true
		end
	end
	if live() and cfg().launch.reserve and strangers and reservedCode == nil then
		local ok = Party.toReserved(party, members, world)
		if ok then
			return
		end
		log:warn("reserved server launch failed; launching in this server")
	end
	for _, p in members do
		Net.fire(p, "PartyLaunched", world)
		local ok, why = campaign.arrive(p, world)
		if not ok then
			Net.fire(p, "Notify", "party.launch.failed", { why = tostring(why) })
		end
	end
	for _, p in members do
		Net.fire(p, "Notify", "party.launched", { world = world })
	end
	push(party)
	log:info("party %d launched to world %d with %d players", party.id, world, #members)
end

local function unlockedSets(party: P): { { [number]: boolean } }
	local sets = {}
	for _, id in PartyLogic.online(party) do
		local p = playerOf(id)
		if p then
			table.insert(sets, campaign.unlockedSet(p))
		end
	end
	return sets
end

local launchWorld: { [number]: number } = {}

function Party.start(player: Player, world: number?): (boolean, string?)
	local party = Party.of(player)
	if not party then
		return false, "noparty"
	end
	local ok, why = PartyLogic.canStart(party, player.UserId)
	if not ok then
		return false, why
	end
	local sets = unlockedSets(party)
	local final = campaign.finalWorld()
	local w = world or PartyLogic.commonWorld(sets, final)
	-- nobody skips a world by joining a stronger party: the world must be open for every member
	if not PartyLogic.worldAllowed(sets, w) then
		return false, "worldlocked"
	end
	launchWorld[party.id] = w
	party.countdownAt = os.clock() + cfg().readyCountdown
	push(party)
	return true, nil
end

function Party.setReady(player: Player, ready: boolean): boolean
	local party = Party.of(player)
	if not party or not PartyLogic.setReady(party, player.UserId, ready) then
		return false
	end
	push(party)
	return true
end

function Party.kick(player: Player, userId: number): (boolean, string?)
	local party = Party.of(player)
	if not party then
		return false, "noparty"
	end
	local ok, why = PartyLogic.kick(party, player.UserId, userId)
	if ok then
		clearPlayer(userId)
		local p = playerOf(userId)
		if p then
			Net.fire(p, "Notify", "party.kicked")
		end
		push(party)
	end
	return ok, why
end

function Party.setMode(player: Player, mode: string): (boolean, string?)
	local party = Party.of(player)
	if not party then
		return Party.create(player, mode)
	end
	local ok, why = PartyLogic.setMode(party, player.UserId, mode, cfg().modes)
	if ok then
		push(party)
	end
	return ok, why
end

-- matchmaking -------------------------------------------------------------------------------------------------

function Party.queue(player: Player, on: boolean): (boolean, string?)
	local party = Party.of(player)
	if not party then
		return false, "noparty"
	end
	if party.leader ~= player.UserId then
		return false, "leader"
	end
	party.queued = on
	queuedSince[party.id] = if on then os.clock() else nil
	warnedTimeout[party.id] = nil
	push(party)
	return true, nil
end

-- queued parties of one mode in this server merge (the bigger one keeps its leader)
local function mergeLocal()
	local byMode: { [string]: { P } } = {}
	for _, party in parties do
		if party.queued and not PartyLogic.isFull(party) then
			byMode[party.mode] = byMode[party.mode] or {}
			table.insert(byMode[party.mode], party)
		end
	end
	for _, list in byMode do
		table.sort(list, function(a, b)
			return #a.members > #b.members or (#a.members == #b.members and a.id < b.id)
		end)
		for i = 1, #list do
			local a = list[i]
			if parties[a.id] then
				for j = i + 1, #list do
					local b = list[j]
					if parties[b.id] and PartyLogic.canMerge(a, b) then
						local moved = {}
						for _, m in b.members do
							table.insert(moved, m.id)
						end
						PartyLogic.merge(a, b)
						parties[b.id] = nil
						queuedSince[b.id] = nil
						for _, id in moved do
							partyOf[id] = a.id
							local p = playerOf(id)
							if p then
								Net.fire(p, "Notify", "party.matched")
							end
						end
						push(a)
					end
				end
				if PartyLogic.isFull(a) then
					a.queued = false
					queuedSince[a.id] = nil
					push(a)
				end
			end
		end
	end
end

-- live only: list open queued parties in MemoryStore, move a smaller party to a bigger one in another server
local function matchAcrossServers()
	if not live() then
		return
	end
	local ok, err = pcall(function()
		local MemoryStoreService = game:GetService("MemoryStoreService")
		local TeleportService = game:GetService("TeleportService")
		local mm = cfg().matchmaking
		for _, party in parties do
			if party.queued and not PartyLogic.isFull(party) then
				local map = MemoryStoreService:GetSortedMap(mm.mapName .. "_" .. party.mode)
				local free = party.size - #party.members
				map:SetAsync(
					game.JobId .. ":" .. party.id,
					{ job = game.JobId, party = party.id, free = free, count = #party.members },
					mm.listingTtl
				)
				local entries = map:GetRangeAsync(Enum.SortDirection.Ascending, 50)
				for _, e in entries do
					local v = e.value
					if
						v.job ~= game.JobId
						and v.free >= #party.members
						and (v.count > #party.members or (v.count == #party.members and v.party < party.id))
					then
						local members = {}
						for _, id in PartyLogic.online(party) do
							local p = playerOf(id)
							if p then
								table.insert(members, p)
							end
						end
						local opts = Instance.new("TeleportOptions")
						opts.ServerInstanceId = v.job
						opts:SetTeleportData({ joinParty = v.party })
						map:RemoveAsync(game.JobId .. ":" .. party.id)
						TeleportService:TeleportAsync(game.PlaceId, members, opts)
						log:info("party %d matched to %s:%d", party.id, v.job, v.party)
						return
					end
				end
			end
		end
	end)
	if not ok then
		log:warn("matchmaking listing failed: %s", tostring(err))
	end
end

-- reserved server launch (live only) ---------------------------------------------------------------------------

function Party.toReserved(party: P, members: { Player }, world: number): boolean
	local ok, err = pcall(function()
		local TeleportService = game:GetService("TeleportService")
		local code = TeleportService:ReserveServer(game.PlaceId)
		local ids = {}
		for _, p in members do
			table.insert(ids, p.UserId)
		end
		local opts = Instance.new("TeleportOptions")
		opts.ReservedServerAccessCode = code
		opts:SetTeleportData({
			party = { id = party.id, mode = party.mode, leader = party.leader, members = ids },
			world = world,
			code = code,
		})
		local tries = cfg().launch.teleportRetries
		for i = 1, tries do
			local okT = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, members, opts)
			if okT then
				return
			end
			task.wait(i)
		end
		error("teleport failed")
	end)
	if not ok then
		log:warn("reserve launch: %s", tostring(err))
	end
	return ok
end

-- reconnect records (live only) --------------------------------------------------------------------------------

local function sessionMap(): any
	return game:GetService("MemoryStoreService"):GetSortedMap(cfg().reconnect.mapName)
end

local function rememberSession(userId: number, party: P)
	if not live() then
		return
	end
	pcall(function()
		sessionMap():SetAsync(
			tostring(userId),
			{ job = game.JobId, party = party.id, code = reservedCode, place = game.PlaceId },
			cfg().disconnectGrace
		)
	end)
end

local function forgetSession(userId: number)
	if not live() then
		return
	end
	pcall(function()
		sessionMap():RemoveAsync(tostring(userId))
	end)
end

local rejoinOffer: { [number]: any } = {}

function Party.rejoin(player: Player): (boolean, string?)
	local rec = rejoinOffer[player.UserId]
	if not rec or not live() then
		return false, "none"
	end
	rejoinOffer[player.UserId] = nil
	local ok = pcall(function()
		local TeleportService = game:GetService("TeleportService")
		local opts = Instance.new("TeleportOptions")
		if rec.code then
			opts.ReservedServerAccessCode = rec.code
		else
			opts.ServerInstanceId = rec.job
		end
		opts:SetTeleportData({ rejoinParty = rec.party })
		TeleportService:TeleportAsync(rec.place or game.PlaceId, { player }, opts)
	end)
	return ok, if ok then nil else "teleport"
end

-- arrivals -----------------------------------------------------------------------------------------------------

local function onJoin(player: Player)
	names[player.UserId] = player.DisplayName
	player:SetAttribute("PartySize", 1)
	-- back in time to this server: same slot
	local id = partyOf[player.UserId]
	local party = id and parties[id]
	if party and PartyLogic.reconnect(party, player.UserId, os.clock()) then
		Net.fire(player, "Notify", "party.rejoined")
		forgetSession(player.UserId)
		push(party)
		return
	end
	local jd = player:GetJoinData()
	local td = jd and jd.TeleportData
	if type(td) == "table" then
		-- a party moved here together (reserved launch): rebuild it from the server-set teleport data; only users
		-- listed in it are admitted to it
		local tp = td.party
		if type(tp) == "table" and type(tp.members) == "table" and table.find(tp.members, player.UserId) then
			reservedCode = if type(td.code) == "string" then td.code else reservedCode
			local p = parties[tp.id]
			if not p then
				p = PartyLogic.new(tp.id, player.UserId, tp.mode, cfg().modes)
				if p then
					parties[p.id] = p
					p.leader = tp.leader
					partyOf[player.UserId] = p.id
					push(p)
				end
			elseif not PartyLogic.find(p, player.UserId) then
				join(player, p)
			end
			if p and type(td.world) == "number" then
				task.delay(3, function()
					if player.Parent then
						campaign.arrive(player, td.world)
					end
				end)
			end
			return
		end
		-- matched or rejoining into a party here: joining an open party is allowed to anyone anyway
		local target = tonumber(td.joinParty or td.rejoinParty)
		local p = target and parties[target]
		if p then
			if PartyLogic.find(p, player.UserId) then
				PartyLogic.reconnect(p, player.UserId, os.clock())
				partyOf[player.UserId] = p.id
				push(p)
			else
				join(player, p)
			end
			return
		end
	end
	-- arrived through a Roblox friend invite: offer the inviter's party (the player still chooses)
	local launchData = jd and jd.LaunchData
	if type(launchData) == "string" then
		local pid = tonumber(string.match(launchData, "^party:(%d+)$"))
		local p = pid and parties[pid]
		if p and not PartyLogic.isFull(p) then
			invites[player.UserId] = invites[player.UserId] or {}
			invites[player.UserId][p.id] =
				{ party = p.id, from = p.leader, expires = os.clock() + cfg().inviteTimeout }
			Net.fire(player, "PartyInvited", p.id, names[p.leader] or "", p.mode)
			return
		end
	end
	-- dropped from a squad elsewhere: offer the way back (live only)
	if live() then
		task.spawn(function()
			local ok, rec = pcall(function()
				return sessionMap():GetAsync(tostring(player.UserId))
			end)
			if ok and type(rec) == "table" and rec.job ~= game.JobId then
				rejoinOffer[player.UserId] = rec
				Net.fire(player, "PartyRejoinOffer")
			end
		end)
	end
end

local function onLeave(player: Player)
	invites[player.UserId] = nil
	local party = Party.of(player)
	if not party then
		return
	end
	PartyLogic.disconnect(party, player.UserId, os.clock(), cfg().disconnectGrace)
	if #PartyLogic.online(party) == 0 then
		-- the whole party left: nothing to come back to in this server
		dissolve(party)
		return
	end
	rememberSession(player.UserId, party)
	for _, id in PartyLogic.online(party) do
		local p = playerOf(id)
		if p then
			Net.fire(p, "Notify", "party.dropped", { name = names[player.UserId] or "" })
		end
	end
	push(party)
end

function Party:Start()
	local c = cfg()
	Net.on("PartyCreate", function(p, mode: string)
		return Party.create(p, mode)
	end)
	Net.on("PartySetMode", function(p, mode: string)
		return Party.setMode(p, mode)
	end)
	Net.on("PartyInvite", function(p, userId: number)
		return Party.invite(p, userId)
	end)
	Net.on("PartyRespond", function(p, partyId: number, accept: boolean)
		return Party.respond(p, partyId, accept)
	end)
	Net.on("PartyLeave", function(p)
		return Party.leave(p)
	end)
	Net.on("PartyKick", function(p, userId: number)
		return Party.kick(p, userId)
	end)
	Net.on("PartyReady", function(p, ready: boolean)
		return Party.setReady(p, ready)
	end)
	Net.on("PartyStart", function(p, world: number?)
		return Party.start(p, world)
	end)
	Net.on("PartyQueue", function(p, on: boolean)
		return Party.queue(p, on)
	end)
	Net.on("PartyGet", function(p)
		local party = Party.of(p)
		return if party then PartyLogic.view(party, names, os.clock()) else nil
	end)
	Net.on("PartyRejoin", function(p)
		return Party.rejoin(p)
	end)
	for _, p in Players:GetPlayers() do
		task.spawn(onJoin, p)
	end
	Players.PlayerAdded:Connect(onJoin)
	Players.PlayerRemoving:Connect(onLeave)

	task.spawn(function()
		local lastPoll = 0
		while true do
			task.wait(1)
			local now = os.clock()
			for id, party in parties do
				-- slots whose grace ran out are freed
				if #PartyLogic.expire(party, now) > 0 then
					if #party.members == 0 then
						dissolve(party)
						continue
					end
					push(party)
				end
				-- countdown: launch, or cancel when someone is no longer ready
				if party.countdownAt then
					if not PartyLogic.allReady(party) then
						party.countdownAt = nil
						push(party)
					elseif now >= party.countdownAt then
						launch(party, launchWorld[id] or 1)
					else
						push(party) -- the seconds left
					end
				end
				-- queued too long: say so once (the party may start with who is there or keep waiting)
				local since = queuedSince[id]
				if
					party.queued
					and since
					and now - since > c.matchmaking.timeout
					and not warnedTimeout[id]
				then
					warnedTimeout[id] = true
					for _, uid in PartyLogic.online(party) do
						local p = playerOf(uid)
						if p then
							Net.fire(p, "Notify", "party.mm.timeout")
						end
					end
				end
			end
			-- expired invites
			for uid, list in invites do
				for pid, inv in list do
					if inv.expires < now then
						list[pid] = nil
					end
				end
				if next(list) == nil then
					invites[uid] = nil
				end
			end
			mergeLocal()
			if now - lastPoll >= c.matchmaking.pollEvery then
				lastPoll = now
				task.spawn(matchAcrossServers)
			end
		end
	end)
end

return Party
