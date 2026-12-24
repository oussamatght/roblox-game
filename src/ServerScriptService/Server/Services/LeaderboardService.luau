--!strict
-- Leaderboards: writes each player's board stats to OrderedDataStores on a slow cadence (and on leave), reads the
-- top N back into a cache served by LeaderboardList. All DataStore calls are pcall'd: in Studio without API access
-- the boards just stay empty. Also keeps Roblox `leaderstats` (Level, Kills) for the player list.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Leaderboard")
local LB = {}
LB.Deps = { "DataService", "PlayerService" }
local data, playerSvc: any
local cache: { [string]: { { name: string, value: number } } } = {}
local names: { [number]: string } = {}
local PREFIX = "EchoLB_"

function LB:Init(all)
	data, playerSvc = all.DataService, all.PlayerService
end

local function statOf(prof: any, stat: string): number
	if stat == "level" then
		return prof.level
	end
	return math.floor(prof.stats[stat] or 0)
end

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local ok, n = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = ok and n or ("#" .. userId)
	return names[userId]
end

local function write(player: Player)
	local prof = data.get(player)
	if not prof or data.isTemporary(player) or data.inTest(player) then
		return
	end
	for id, b in Config.get("Leaderboards").boards do
		local value = statOf(prof, b.stat)
		local ok, err = pcall(function()
			DataStoreService:GetOrderedDataStore(PREFIX .. id):SetAsync(tostring(player.UserId), value)
		end)
		if not ok then
			log:warn("write %s failed: %s", id, tostring(err))
			return
		end
	end
end

local function refresh()
	local cfg = Config.get("Leaderboards")
	for id in cfg.boards do
		local ok, pages = pcall(function()
			return DataStoreService:GetOrderedDataStore(PREFIX .. id):GetSortedAsync(false, cfg.top)
		end)
		if ok and pages then
			local list = {}
			for _, entry in (pages :: any):GetCurrentPage() do
				table.insert(list, { name = nameOf(tonumber(entry.key) or 0), value = entry.value })
			end
			cache[id] = list
		end
	end
end

local function leaderstats(player: Player)
	local prof = data.get(player)
	if not prof then
		return
	end
	local folder = player:FindFirstChild("leaderstats") or Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, stat in Config.get("Leaderboards").leaderstats do
		local v = folder:FindFirstChild(stat) :: IntValue? or Instance.new("IntValue");
		(v :: IntValue).Name = stat;
		(v :: IntValue).Value = stat == "Level" and prof.level or math.floor(prof.stats.kills);
		(v :: IntValue).Parent = folder
	end
	folder.Parent = player
end

function LB:Start()
	local cfg = Config.get("Leaderboards")
	Net.on("LeaderboardList", function(_, board: string)
		if not cfg.boards[board] then
			return nil
		end
		return cache[board] or {}
	end)
	playerSvc.Ready:Connect(leaderstats)
	Players.PlayerRemoving:Connect(function(p)
		task.spawn(write, p)
	end)
	task.spawn(function()
		task.wait(20)
		while true do
			for _, p in Players:GetPlayers() do
				write(p)
			end
			refresh()
			task.wait(cfg.refreshSeconds)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			for _, p in Players:GetPlayers() do
				leaderstats(p)
			end
		end
	end)
end

return LB
