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

local saveSoonAt: { [Player]: number } = {} -- E39 Data.saveSoon: when the pending save runs

-- what gets written for this player: the live profile, or in test mode the untouched copy (settings are kept)
local function toSave(player: Player, profile: any): any
	local copy = real[player]
	if copy then
		copy.settings = Table.deepClone(profile.settings)
		return copy
	end
	return profile
end

local function key(p: Player): string
	return "u_" .. p.UserId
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
		profile, reason = store:load(key(player))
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
	Data.Loaded:Fire(player, profile, temporary[player] == true)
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
