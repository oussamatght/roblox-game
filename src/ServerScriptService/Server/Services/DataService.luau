--!strict
-- Owns player profiles in memory. Load on join, autosave, save+release on leave and BindToClose.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage.Shared
local Logger = require(Shared.Util.Logger)
local Signal = require(Shared.Util.Signal)
local ReplaySignal = require(Shared.Util.ReplaySignal)
local Config = require(Shared.Config)
local ProfileSchema = require(Shared.Logic.ProfileSchema)
local Table = require(Shared.Util.Table)
local ProfileStore = require(script.Parent.Parent.Lib.ProfileStore)
local Slots = require(Shared.Logic.SaveSlots)

local log = Logger.new("DataService")
local Data = {}
Data.Deps = {}
Data.Loaded = ReplaySignal.new() -- (player, profile, isTemporary); services that start later hear of it too
Data.Unloading = Signal.new() -- (player)

local STORE_NAME = "TaskForceEcho_Profiles_v1"
local profiles: { [Player]: any } = {}
local temporary: { [Player]: boolean } = {}
local store: any = nil
-- E64: players in test mode (FreeTestService): their real progress as it was. Only this copy is ever saved.
local real: { [Player]: any } = {}

-- H3: the slot each player plays in, since when (for the time played), and the slots of temporary players
local slots: { [Player]: number } = {}
local since: { [Player]: number } = {}
local switching: { [Player]: boolean } = {}
local vault: { [number]: { [number]: any } } = {}

local saveSoonAt: { [Player]: number } = {} -- E39 Data.saveSoon: when the pending save runs

-- H3: writes the time played into the save
local function stamp(player: Player, profile: any)
	local now = os.clock()
	if type(profile.slot) == "table" then
		profile.slot.time = (profile.slot.time or 0) + (now - (since[player] or now))
		profile.slot.saved = os.time()
	end
	since[player] = now
end

-- what gets written for this player: the live profile, or in test mode the untouched copy (settings are kept)
local function toSave(player: Player, profile: any): any
	stamp(player, profile)
	local copy = real[player]
	if copy then
		copy.settings = Table.deepClone(profile.settings)
		return copy
	end
	return profile
end

local function key(p: Player): string
	return Slots.key(p.UserId, slots[p] or 1)
end

-- Phase E13: the player-visible "progress not saving" flag. The attribute replicates; the HUD shows a badge while
-- it is set. Reasons: "nostore" (DataStore unavailable, e.g. Studio without API access), "datastore", "locked"
-- (another server still holds the session), "lost-lock" (another server took it over), "too-large", "encode".
local function flagUnsaved(player: Player, reason: string)
	if player.Parent and player:GetAttribute("ProfileUnsaved") ~= reason then
		player:SetAttribute("ProfileUnsaved", reason)
	end
end

-- Logs what a save reported; returns ok.
local function report(player: Player, ok: boolean, why: string?, info: any, final: boolean): boolean
	if info and #info.issues > 0 then
		log:warn(
			"%s: profile repaired before save (%d): %s",
			player.Name,
			#info.issues,
			table.concat(info.issues, "; ", 1, math.min(#info.issues, 5))
		)
	end
	if info and info.size > Config.get("Balance").dataSoftBytes then
		log:warn(
			"%s: profile is %d bytes (soft limit %d)",
			player.Name,
			info.size,
			Config.get("Balance").dataSoftBytes
		)
	end
	if not ok then
		log:error("%s save failed for %s: %s", final and "final" or "auto", player.Name, tostring(why))
		-- a transient datastore error is retried by the next autosave; these mean the session can no longer save
		if why == "lost-lock" or why == "too-large" or why == "encode" then
			flagUnsaved(player, why :: string)
		end
		if why == "lost-lock" and profiles[player] then
			temporary[player] = true -- another server owns this profile now: stop writing for this session
		end
	end
	return ok
end

function Data:Init()
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = ProfileStore.new(ds :: any, {
			jobId = game.JobId ~= "" and game.JobId or HttpService:GenerateGUID(false),
			hardBytes = Config.get("Balance").dataHardBytes,
			lockSeconds = Config.get("Balance").sessionLock.staleSeconds,
			lockRetries = Config.get("Balance").sessionLock.retries,
		})
	else
		log:warn("DataStore unavailable (%s): all profiles will be temporary", tostring(ds))
	end
end

function Data.get(player: Player): any?
	return profiles[player]
end

function Data.isTemporary(player: Player): boolean
	return temporary[player] == true
end

-- E64 test mode: from now on nothing this player does is saved, until they leave. The live profile can be filled freely.
function Data.beginTest(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	if not real[player] then
		real[player] = Table.deepClone(profile)
		player:SetAttribute("TestMode", true)
	end
	return true
end

function Data.inTest(player: Player): boolean
	return real[player] ~= nil
end

-- the profile that would be saved now (specs and tests)
function Data.saved(player: Player): any?
	local profile = profiles[player]
	return profile and toSave(player, profile)
end

local function onJoin(player: Player)
	local profile, reason
	if store then
		-- H3: the slot played last
		local last = store:pointer(Slots.pointer(player.UserId))
		slots[player] = if Slots.valid(Config.get("SaveSlots"), last) then last else 1
		profile, reason = store:load(key(player))
	else
		slots[player] = 1
	end
	if not player.Parent then
		-- left while loading: release the lock we may have just taken
		if profile and store then
			store:save(key(player), profile, true)
		end
		return
	end
	if not profile then
		log:warn("%s: using temporary profile (%s)", player.Name, tostring(reason or "nostore"))
		profile = ProfileSchema.default()
		temporary[player] = true
		flagUnsaved(player, reason or "nostore")
	end
	profiles[player] = profile
	since[player] = os.clock()
	Data.Loaded:Fire(player, profile, temporary[player] == true)
end

-- H3 save slots -------------------------------------------------------------------------------------------------------
function Data.slotOf(player: Player): number
	return slots[player] or 1
end

-- the save in a slot as it is now: the live profile, or what is stored. nil = nothing there. Never changes anything.
function Data.peek(player: Player, slot: number): (any?, string?)
	if slot == Data.slotOf(player) then
		return Data.saved(player), nil
	end
	if temporary[player] or not store then
		local mine = vault[player.UserId]
		return mine and mine[slot], nil
	end
	return store:peek(Slots.key(player.UserId, slot))
end

-- attributes the services set from a profile and only ever add
local STALE = { "^Base_", "^Skill_", "^Ending$", "^TestMode$" }

-- Puts the player into another slot (make = nil), or begins a new story there (make returns the fresh profile).
-- The other save is loaded and locked before the current one is let go, so a failure leaves everything as it was.
function Data.switch(player: Player, slot: number, make: (() -> any)?): (boolean, string?)
	local old, from = profiles[player], Data.slotOf(player)
	if not old or switching[player] then
		return false, "busy"
	end
	if slot == from and not make then
		return true, nil
	end
	switching[player] = true
	local temp = temporary[player] == true or store == nil
	local fresh: any, why: string? = nil, nil
	if slot ~= from then
		if temp then
			local mine = vault[player.UserId] or {}
			fresh = mine[slot] or ProfileSchema.default()
		else
			fresh, why = store:load(Slots.key(player.UserId, slot))
		end
	else
		fresh = old
	end
	if not fresh or not player.Parent or profiles[player] ~= old then
		switching[player] = nil
		if fresh and slot ~= from and not temp then
			store:save(Slots.key(player.UserId, slot), fresh, true)
		end
		return false, why or "busy"
	end
	if make then
		fresh = make()
	end
	-- everybody lets go of the old save first (a running story writes its state)
	Data.Unloading:Fire(player)
	if slot ~= from then
		local keep = toSave(player, old)
		if temp then
			vault[player.UserId] = vault[player.UserId] or {}
			vault[player.UserId][from] = Table.deepClone(keep)
		else
			local ok, bad, info = store:save(Slots.key(player.UserId, from), keep, true)
			report(player, ok, bad, info, true)
			if not ok then
				-- nothing may be lost: stay in the old save
				store:save(Slots.key(player.UserId, slot), fresh, true)
				switching[player] = nil
				Data.Loaded:Forget(player)
				Data.Loaded:Fire(player, old, false)
				return false, "datastore"
			end
		end
	end
	Data.Loaded:Forget(player)
	real[player] = nil
	for name in player:GetAttributes() do
		for _, pattern in STALE do
			if string.find(name, pattern) then
				player:SetAttribute(name, nil)
			end
		end
	end
	if not player.Parent then
		-- left meanwhile: onLeave has saved the old one, let go of the new one
		if not temp and slot ~= from then
			store:save(Slots.key(player.UserId, slot), fresh, true)
		end
		switching[player] = nil
		return false, "left"
	end
	slots[player], profiles[player], since[player] = slot, fresh, os.clock()
	switching[player] = nil
	Data.Loaded:Fire(player, fresh, temp)
	if not temp then
		task.spawn(function()
			store:pointer(Slots.pointer(player.UserId), slot)
		end)
	end
	Data.saveSoon(player)
	log:info("%s plays in slot %d", player.Name, slot)
	return true, nil
end

-- empties a slot that is not being played
function Data.erase(player: Player, slot: number): (boolean, string?)
	if slot == Data.slotOf(player) then
		return false, "current"
	end
	if temporary[player] or not store then
		local mine = vault[player.UserId]
		if mine then
			mine[slot] = nil
		end
		return true, nil
	end
	return store:erase(Slots.key(player.UserId, slot))
end

local function onLeave(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	Data.Unloading:Fire(player)
	Data.Loaded:Forget(player)
	profiles[player] = nil
	saveSoonAt[player] = nil
	if store and not temporary[player] then
		local ok, why, info = store:save(key(player), toSave(player, profile), true)
		report(player, ok, why, info, true)
	end
	real[player] = nil
	temporary[player] = nil
	slots[player], since[player], switching[player] = nil, nil, nil
	vault[player.UserId] = nil
end

function Data.saveAll(release: boolean)
	if not store then
		return
	end
	local threads = 0
	for player, profile in profiles do
		if not temporary[player] then
			threads += 1
			task.spawn(function()
				local ok, why, info =
					store:save(key(player), Table.deepClone(toSave(player, profile)), release)
				report(player, ok, why, info, release)
				threads -= 1
			end)
		end
	end
	local t = os.clock()
	while threads > 0 and os.clock() - t < 25 do
		task.wait(0.1)
	end
end

-- E39: save one player's progress soon after something that matters (mission complete, purchase). At most one
-- write per player per `saveSoonGap` seconds; a request inside the gap is folded into one save at its end.
function Data.saveSoon(player: Player)
	if not store or temporary[player] or not profiles[player] or saveSoonAt[player] then
		return
	end
	local gap = Config.get("Balance").saveSoonGap
	saveSoonAt[player] = os.clock() + gap
	task.delay(gap, function()
		saveSoonAt[player] = nil
		local profile = profiles[player]
		if profile and store and not temporary[player] and player.Parent then
			local ok, why, info = store:save(key(player), Table.deepClone(toSave(player, profile)), false)
			report(player, ok, why, info, false)
		end
	end)
end

function Data:Start()
	Players.PlayerAdded:Connect(function(p)
		task.spawn(onJoin, p)
	end)
	Players.PlayerRemoving:Connect(onLeave)
	for _, p in Players:GetPlayers() do
		task.spawn(onJoin, p)
	end
	task.spawn(function()
		local every = Config.get("Balance").autosaveSeconds
		while true do
			task.wait(every)
			Data.saveAll(false)
		end
	end)
end

function Data:Destroy()
	if not RunService:IsStudio() or #Players:GetPlayers() > 0 then
		Data.saveAll(true)
	end
end

return Data
