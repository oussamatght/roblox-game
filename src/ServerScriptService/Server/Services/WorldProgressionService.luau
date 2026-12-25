--!strict
-- Server-authoritative campaign world progression (Phase E20, rules from E23 Config/Campaign).
--   * A world is complete when every mission in Campaign.worlds[n].required is done (the last is the final-boss
--     mission); worlds without missions yet (trial worlds) complete when their boss dies. Completing world n unlocks n+1.
--   * World ACCESS is position based and covers every way of arriving (walking, cars, tanks, aircraft, teleports):
--     a player inside a locked world's region is put back where they last stood legally, with their vehicle.
--   * Teleport travel between unlocked worlds from a travel point (the Fort or a captured outpost); once
--     `travel.expandedAt` worlds are unlocked it works from anywhere. Worlds without an open region (12-20) are entered
--     through their Proving Ground trial.
--   * Entering a world below its recommended level or with little reserve ammo gives a warning (never blocks).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local WorldProgression = require(Shared.Logic.WorldProgression)
local MapData = require(Shared.Logic.MapData)
local Pois = require(Shared.Logic.Pois)
local Net = require(Shared.Net.Server)

local Campaign = {}
Campaign.Deps = {
	"DataService",
	"BossService",
	"MissionService",
	"VehicleService",
	"AmmoService",
	"InventoryService",
	"AntiExploitService",
	"CinematicService",
}

local data, boss, missions, vehicles, ammo, inv, guard, cine: any
local trials: any = nil -- set by TrialService (it depends on this service)
local checkpoints: any = nil -- E42: set by CheckpointService (it depends on this service)

local function camp(): any
	return Config.get("Campaign")
end

-- Phase E29: the last playable world (Config/Campaign.finalWorld)
local function final(): number
	return camp().finalWorld
end

local function worldOfZone(zoneId: string?): number?
	local z = zoneId and Config.get("Zones")[zoneId]
	return z and z.world or nil
end

local function zoneOfWorld(worldId: number): string?
	for id, z in Config.get("Zones") do
		if z.world == worldId then
			return id
		end
	end
	return nil
end

-- missions of world n that are done / required
local function missionProgress(profile: any, worldId: number): (number, number)
	local w = camp().worlds[worldId]
	local done = 0
	for _, id in w.required do
		if profile.story.missions[id] then
			done += 1
		end
	end
	return done, #w.required
end

-- Re-checks the whole chain in order: a world whose required missions are all done is completed (this also brings
-- saves from before E23, where missions were done in another order, up to date). Never takes progress away.
local function settle(profile: any): any
	local save = WorldProgression.ensure(profile.story.worlds)
	profile.story.worlds = save
	for n = 1, final() do
		if camp().openWorlds then
			save.unlocked[n] = true -- E66: worlds may be finished in any order
		elseif not WorldProgression.isUnlocked(save, n) then
			break
		end
		local done, need = missionProgress(profile, n)
		if need > 0 and done >= need and not save.completed[n] then
			WorldProgression.complete(save, n, final())
		end
	end
	return save
end

-- the live save (settled once on join; completions after that go through completeWorld so they are announced)
local function saveFor(player: Player): any
	local profile = data.get(player)
	if not profile then
		return nil
	end
	local save = WorldProgression.ensure(profile.story.worlds)
	profile.story.worlds = save
	return save
end

local function unlockedCount(save: any): number
	local n = 0
	for i = 1, final() do
		if WorldProgression.isUnlocked(save, i) then
			n += 1
		end
	end
	return n
end

local function catalogFor(player: Player): { any }
	local profile = data.get(player)
	local save = saveFor(player)
	local c = camp()
	local out = {}
	for _, world in Config.get("WorldProgression").worlds do
		local done, need = 0, 0
		if profile then
			done, need = missionProgress(profile, world.id)
		end
		local weapons, attachments = {}, {}
		for id, n in c.weaponWorld do
			if n == world.id then
				table.insert(weapons, id)
			end
		end
		for id, n in c.attachmentWorld do
			if n == world.id then
				table.insert(attachments, id)
			end
		end
		table.sort(weapons)
		table.sort(attachments)
		table.insert(out, {
			id = world.id,
			nameKey = world.nameKey,
			envKey = world.envKey,
			zone = world.zone,
			status = world.status,
			bossId = world.bossId,
			level = c.worlds[world.id].level,
			missionsDone = done,
			missionsNeed = need,
			weapons = weapons,
			attachments = attachments,
			unlocked = Campaign.unlocked(player, world.id),
			completed = save ~= nil and save.completed[world.id] == true or false,
		})
	end
	return out
end

-- E24 guide: the next thing the campaign asks of this player (the HUD guide points there when no mission runs):
-- the first unfinished required mission of the first unfinished world, else its final boss (lair or trial)
local function nextStep(player: Player): any
	local profile = data.get(player)
	local save = saveFor(player)
	if not profile or not save then
		return nil
	end
	-- E42: after a mission, first the world's checkpoint (save your place), then the next mission
	local cp = checkpoints and checkpoints.guideFor(player)
	if cp then
		return cp
	end
	-- E66: with every world open, the world you stand in comes first, then the first unfinished one
	local order: { number } = {}
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if camp().openWorlds and root then
		local here = worldOfZone(MapData.zoneAt(root.Position.X, root.Position.Z)) or 0
		if here >= 1 and here <= final() then
			table.insert(order, here)
		end
	end
	for n = 1, final() do
		table.insert(order, n)
	end
	for _, n in order do
		if not Campaign.unlocked(player, n) then
			return nil
		end
		if not save.completed[n] then
			for _, id in camp().worlds[n].required do
				if not profile.story.missions[id] then
					return { kind = "mission", id = id, world = n }
				end
			end
			local eco = Config.get("Ecosystems").worlds[n]
			return { kind = if zoneOfWorld(n) then "boss" else "trial", boss = eco and eco.boss, world = n }
		end
	end
	return nil
end
Campaign.nextStep = nextStep

local function payload(player: Player): any
	return {
		worlds = catalogFor(player),
		travelAnywhere = Campaign.travelAnywhere(player),
		next = nextStep(player),
	}
end

local function pushCatalog(player: Player)
	Net.fire(player, "WorldProgressionChanged", payload(player))
end

local function completeWorld(player: Player, worldId: number)
	local save = saveFor(player)
	if save and camp().openWorlds and worldId <= final() then
		save.unlocked[worldId] = true
	end
	if save and WorldProgression.complete(save, worldId, final()) then
		Net.fire(player, "Notify", "world.completed", { world = worldId })
		if worldId < final() and not camp().openWorlds then
			Net.fire(player, "Notify", "world.unlocked", { world = worldId + 1 })
		end
		player:SetAttribute("WorldsUnlocked", unlockedCount(save))
		pushCatalog(player)
		cine.victory(player, worldId) -- E24 completion film
	end
end

-- re-send the catalogue and the unlocked count (after an admin/test change to the save)
function Campaign.refresh(player: Player)
	local save = saveFor(player)
	if save then
		player:SetAttribute("WorldsUnlocked", unlockedCount(save))
	end
	pushCatalog(player)
end

-- Phase E20: may this player play world n? (the previous one must be completed)
function Campaign.unlocked(player: Player, worldId: number): boolean
	if worldId <= 0 then
		return true -- the Fort hub
	end
	local save = saveFor(player)
	if save and camp().openWorlds then
		return worldId <= final()
	end
	return save ~= nil and WorldProgression.isUnlocked(save, worldId)
end

-- Phase E23: the world a mission belongs to (Config/Campaign), or nil for Fort / unlisted missions
function Campaign.worldOfMission(missionId: string): number?
	for n, w in camp().worlds do
		if table.find(w.required, missionId) or table.find(w.side, missionId) then
			return n
		end
	end
	return nil
end

-- Phase E23: a world's final boss can be fought once every other required mission of that world is done (bosses of
-- worlds without missions are always ready; they are reached through their trial)
function Campaign.bossReady(player: Player, bossId: string): (boolean, number?)
	local profile = data.get(player)
	if not profile then
		return false, nil
	end
	for _, world in Config.get("WorldProgression").worlds do
		if world.bossId == bossId then
			if not Campaign.unlocked(player, world.id) then
				return false, world.id
			end
			local req = camp().worlds[world.id].required
			for i = 1, #req - 1 do
				if not profile.story.missions[req[i]] then
					return false, world.id
				end
			end
			return true, world.id
		end
	end
	return true, nil -- not a world's final boss
end

function Campaign.travelAnywhere(player: Player): boolean
	local save = saveFor(player)
	if save and camp().openWorlds then
		return true
	end
	return save ~= nil and unlockedCount(save) >= camp().travel.expandedAt
end

function Campaign.setTrials(t: any)
	trials = t
end

function Campaign.setCheckpoints(c: any)
	checkpoints = c
end

-- ---------------------------------------------------------------------------------------------------------------
-- access enforcement
type Track = { lastCF: CFrame?, lastVehCF: CFrame?, noticeAt: number, warned: { [number]: boolean } }
local track: { [Player]: Track } = {}

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function fortSpawn(): CFrame
	local a = Config.get("Zones").A.center
	return CFrame.new(a[1], 8, a[2])
end

local function warnPreparation(player: Player, worldId: number)
	local t = track[player]
	if not t or t.warned[worldId] then
		return
	end
	t.warned[worldId] = true
	local profile = data.get(player)
	local c = camp()
	if profile and profile.level < c.worlds[worldId].level - c.warn.levelGap then
		Net.fire(player, "Notify", "world.warnLevel", { world = worldId, level = c.worlds[worldId].level })
	end
	-- reserve ammo of the weapon in hand, counted in magazines
	local ok, low = pcall(function()
		local id = inv.equippedId and inv.equippedId(player)
		local w = id and Config.get("Weapons")[id]
		if not w or not w.ammoType or not w.mag then
			return false
		end
		local st = ammo.get(player)
		return (st.reserve[w.ammoType] or 0) < w.mag * c.warn.magazines
	end)
	if ok and low then
		Net.fire(player, "Notify", "world.warnAmmo", { world = worldId })
	end
end

local function checkPlayer(player: Player, now: number)
	local root = rootOf(player)
	local t = track[player]
	if not root or not t or player:GetAttribute("Trial") then
		return
	end
	local zoneId = MapData.zoneAt(root.Position.X, root.Position.Z)
	local worldId = worldOfZone(zoneId) or 0
	local v = vehicles.occupiedBy and vehicles.occupiedBy(player)
	if Campaign.unlocked(player, worldId) then
		t.lastCF = root.CFrame
		t.lastVehCF = v and v.chassis and v.chassis.CFrame or nil
		if worldId > 0 then
			warnPreparation(player, worldId)
		end
		return
	end
	-- inside a locked world: back to the last legal spot (with the vehicle when driving), whatever the transport
	guard.exempt(player, 3) -- a server move, not a speed hack
	if v and t.lastVehCF and vehicles.relocate then
		vehicles.relocate(v, t.lastVehCF)
	elseif t.lastCF then
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = t.lastCF
	else
		root.CFrame = fortSpawn()
	end
	if now >= t.noticeAt then
		t.noticeAt = now + camp().access.noticeEvery
		Net.fire(player, "Notify", "world.locked", { world = worldId, prev = worldId - 1 })
	end
end

-- ---------------------------------------------------------------------------------------------------------------
-- travel
local lastTravel: { [Player]: number } = {}

local function atTravelPoint(player: Player): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	if MapData.zoneAt(root.Position.X, root.Position.Z) == "A" then
		return true -- anywhere inside the Fort
	end
	local range = camp().travel.pointRange
	for _, part in CollectionService:GetTagged("Interactable") do
		local id = part:GetAttribute("InteractId")
		if
			part:IsA("BasePart")
			and type(id) == "string"
			and string.sub(id, 1, 7) == "Outpost"
			and (part.Position - root.Position).Magnitude <= range
		then
			return true
		end
	end
	return false
end

-- E33: a party launch puts each member at the entrance of the chosen world (no cooldown / travel point: the launch
-- is the server's own move). Still refused for a world this player has not unlocked.
function Campaign.arrive(player: Player, worldId: number): (boolean, string?)
	if type(worldId) ~= "number" or worldId < 0 or worldId > final() then
		return false, "unknown"
	end
	if worldId > 0 and not Campaign.unlocked(player, worldId) then
		return false, "locked"
	end
	local root = rootOf(player)
	local zoneId = if worldId == 0 then "A" else zoneOfWorld(worldId)
	if not root or not zoneId then
		return false, "unknown"
	end
	if vehicles.occupiedBy and vehicles.occupiedBy(player) and vehicles.exit then
		vehicles.exit(player)
	end
	local c = camp().travel
	local e = Config.get("Roads").entrances[zoneId]
	local zc = Config.get("Zones")[zoneId].center
	local y = (Config.get("Zones")[zoneId].altitude or 0) + c.arrivalHeight
	local at = if e then Vector3.new(e[1], y, e[2]) else Vector3.new(zc[1], y, zc[2])
	-- party members land side by side, not inside each other
	at += Vector3.new((player.UserId % 5) * 3 - 6, 0, 0)
	guard.exempt(player, 5)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(at, Vector3.new(zc[1], at.Y, zc[2]))
	Net.fireAll("EcoFx", "burst", at, 6)
	return true, nil
end

-- E33: worlds this player has unlocked, as a set (party launch picks one every member has)
function Campaign.unlockedSet(player: Player): { [number]: boolean }
	local out = {}
	for w = 1, final() do
		if Campaign.unlocked(player, w) then
			out[w] = true
		end
	end
	return out
end

function Campaign.finalWorld(): number
	return final()
end

function Campaign.travel(player: Player, worldId: number): (boolean, string?)
	if type(worldId) ~= "number" or worldId < 0 or worldId > final() or worldId % 1 ~= 0 then
		return false, "unknown"
	end
	if not Campaign.unlocked(player, worldId) then
		return false, "locked"
	end
	local c = camp().travel
	local now = os.clock()
	if now < (lastTravel[player] or 0) then
		return false, "cooldown"
	end
	if not Campaign.travelAnywhere(player) and not atTravelPoint(player) then
		return false, "point"
	end
	local root = rootOf(player)
	if not root then
		return false, "unknown"
	end
	local zoneId = if worldId == 0 then "A" else zoneOfWorld(worldId)
	if not zoneId then
		-- no open region yet: its Proving Ground trial is the way in
		if not trials then
			return false, "unknown"
		end
		local ok, why = trials.enter(player, worldId, false)
		if ok then
			lastTravel[player] = now + c.cooldown
		end
		return ok, why
	end
	if vehicles.occupiedBy and vehicles.occupiedBy(player) and vehicles.exit then
		vehicles.exit(player)
	end
	local e = Config.get("Roads").entrances[zoneId]
	local zc = Config.get("Zones")[zoneId].center
	local y = (Config.get("Zones")[zoneId].altitude or 0) + c.arrivalHeight -- E26: the sky island's landing pad
	local at = if e then Vector3.new(e[1], y, e[2]) else Vector3.new(zc[1], y, zc[2])
	guard.exempt(player, 5) -- the jump is the server's own
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(at, Vector3.new(zc[1], at.Y, zc[2]))
	lastTravel[player] = now + c.cooldown
	Net.fireAll("EcoFx", "burst", at, 6) -- teleport flash for everyone nearby
	return true, nil
end

function Campaign:Init(all)
	data, boss, missions, vehicles, ammo, inv =
		all.DataService,
		all.BossService,
		all.MissionService,
		all.VehicleService,
		all.AmmoService,
		all.InventoryService
	guard = all.AntiExploitService
	cine = all.CinematicService
end

function Campaign:Start()
	Net.on("WorldCatalog", function(player)
		return catalogFor(player)
	end)
	Net.on("WorldProgressionRequest", function(player)
		return payload(player)
	end)
	Net.on("WorldTravel", function(player, worldId: number)
		local ok, why = Campaign.travel(player, worldId)
		-- reasons from TrialService are already localisation keys ("trial.busy")
		local key = if ok
			then "travel.done"
			elseif why and string.find(why, ".", 1, true) then why
			else "travel.err." .. tostring(why)
		Net.fire(player, "Notify", key, { world = worldId })
		return ok, why
	end)

	-- missions of the world gate their own world; the boss door waits for the rest of the world's missions
	if missions.addGate then
		missions.addGate(function(player: Player, missionId: string): (boolean, string?)
			local n = Campaign.worldOfMission(missionId)
			if n and not Campaign.unlocked(player, n) then
				return false, "world"
			end
			return true, nil
		end)
	end
	if boss.setGate then
		boss.setGate(function(player: Player, bossId: string): boolean
			local ok, worldId = Campaign.bossReady(player, bossId)
			if not ok then
				Net.fire(player, "Notify", "world.bossLocked", { world = worldId or 0 })
			end
			return ok
		end)
	end

	-- completion: the last required mission done (missions), or a mission-less world's boss killed (trials)
	missions.Completed:Connect(function(missionId: string, players: { Player })
		local n = Campaign.worldOfMission(missionId)
		if not n then
			return
		end
		for _, player in players do
			local profile = data.get(player)
			if profile then
				local done, need = missionProgress(profile, n)
				if need > 0 and done >= need then
					completeWorld(player, n)
				else
					pushCatalog(player)
				end
			end
		end
	end)
	boss.Defeated:Connect(function(bossId: string, participants: { Player })
		for _, world in Config.get("WorldProgression").worlds do
			if world.bossId == bossId and #camp().worlds[world.id].required == 0 then
				for _, player in participants do
					completeWorld(player, world.id)
				end
			end
		end
	end)

	local function join(player: Player)
		track[player] = { lastCF = nil, lastVehCF = nil, noticeAt = 0, warned = {} }
		task.spawn(function()
			-- the profile loads asynchronously
			for _ = 1, 60 do
				if data.get(player) then
					break
				end
				task.wait(0.5)
			end
			local profile = data.get(player)
			if profile then
				player:SetAttribute("WorldsUnlocked", unlockedCount(settle(profile)))
				pushCatalog(player) -- E24: the guide's first "next step"
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(function(p)
		track[p] = nil
		lastTravel[p] = nil
	end)
	-- E39: walking into the gold beam starts the mission it points at (no trip to the Missions board needed)
	local autoNotice: { [Player]: number } = {}
	local function firstPlace(objectives: { any }): Vector3?
		for _, o in objectives do
			local name = o.poi or (o.kind == "interact" and o.id) or nil
			if type(name) == "string" then
				local ok, pos = pcall(Pois.get, name)
				if ok and typeof(pos) == "Vector3" then
					return pos
				end
				for _, part in CollectionService:GetTagged("Interactable") do
					if part:IsA("BasePart") and part:GetAttribute("InteractId") == name then
						return part.Position
					end
				end
			end
		end
		return nil
	end
	task.spawn(function()
		while true do
			local cfg = camp().autoStart
			task.wait(cfg.every)
			for _, p in Players:GetPlayers() do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				-- E40: a downed (or dead) player lying in the beam does not start it (it failed again and again)
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if
					not root
					or not hum
					or hum.Health <= 0
					or p:GetAttribute("Downed")
					or missions.runOf(p)
				then
					continue
				end
				local step = nextStep(p)
				local def = step and step.kind == "mission" and Config.get("Missions")[step.id]
				local at = def and firstPlace(def.objectives)
				if not at or not Pois.inside(at, root.Position, cfg.radius) then
					continue
				end
				local ok, why = missions.start(p, step.id)
				if ok then
					Net.fire(p, "Notify", "mission.autoStarted", { name = def.nameKey })
				elseif os.clock() - (autoNotice[p] or -1e9) >= cfg.notice then
					autoNotice[p] = os.clock()
					Net.fire(p, "Notify", "mission.autoRefused", {
						name = def.nameKey,
						why = "mission.reason." .. tostring(why),
					})
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		autoNotice[p] = nil
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < camp().access.checkEvery then
			return
		end
		acc = 0
		local now = os.clock()
		for _, p in Players:GetPlayers() do
			if data.get(p) then
				checkPlayer(p, now)
			end
		end
	end)
end

return Campaign
