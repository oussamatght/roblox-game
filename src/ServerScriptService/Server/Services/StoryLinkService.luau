--!strict
-- Phase H5: finds the stories a player may join and brings the player there.
--   * this server: straight from ChapterService
--   * other servers (published game only): every running story keeps a card in MemoryStore (host, chapter, players,
--     difficulty, server) that expires by itself; friends are sent to that server and join on arrival
-- The friendship is asked from Roblox here, never believed from the client.
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local L = require(Shared.Logic.Chapter)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("StoryLink")
local SL = {}
SL.Deps = { "ChapterService", "PartyService", "PlayerService" }

local chapters, party, playerSvc: any
local map: any = nil
local running = false
local conns: { RBXScriptConnection } = {}

function SL:Init(all)
	chapters, party, playerSvc = all.ChapterService, all.PartyService, all.PlayerService
end

local function cfg(): any
	return Config.get("Chapters").link
end

local function card(host: Player, s: any): any
	local n = 0
	for _ in s.members do
		n += 1
	end
	return {
		id = host.UserId,
		name = host.DisplayName,
		chapter = s.def.id,
		players = n,
		max = Config.get("Party").modes.elite.size,
		progress = L.progress(s.def, s.state),
		difficulty = host:GetAttribute("Difficulty") or "Normal",
	}
end

local function friends(p: Player, id: number): boolean
	local ok, yes = pcall(function()
		return p:IsFriendsWithAsync(id)
	end)
	return ok and yes == true
end

function SL.list(p: Player, ids: { number }): { any }
	local out, have = {}, {}
	for host, s in chapters.sessions() do
		if host ~= p then
			local mate = table.find(party.onlinePlayers(host), p) ~= nil
			if mate or friends(p, host.UserId) then
				local c = card(host, s)
				c.here = true
				have[host.UserId] = true
				table.insert(out, c)
			end
		end
	end
	if map then
		for _, id in ids do
			if not have[id] and friends(p, id) then
				have[id] = true
				local ok, c = pcall(function()
					return map:GetAsync(tostring(id))
				end)
				if ok and type(c) == "table" and c.job ~= game.JobId then
					c.here, c.job, c.place = false, nil, nil
					table.insert(out, c)
				end
			end
		end
	end
	return out
end

function SL.join(p: Player, id: number): (boolean, string?)
	local host = Players:GetPlayerByUserId(id)
	if host then
		return chapters.join(p, id)
	end
	if not map then
		return false, "gone"
	end
	if not friends(p, id) then
		return false, "friends"
	end
	local ok, c = pcall(function()
		return map:GetAsync(tostring(id))
	end)
	if not ok or type(c) ~= "table" or type(c.job) ~= "string" then
		return false, "gone"
	elseif c.players >= c.max then
		return false, "full"
	end
	local options = Instance.new("TeleportOptions")
	options.ServerInstanceId = c.job
	options:SetTeleportData({ story = id })
	local sent, err = pcall(function()
		TeleportService:TeleportAsync(c.place or game.PlaceId, { p }, options)
	end)
	if not sent then
		log:warn("teleport to a story failed: %s", tostring(err))
	end
	return sent, if sent then nil else "gone"
end

function SL:Start()
	if not RunService:IsStudio() then
		local ok, m = pcall(function()
			return MemoryStoreService:GetHashMap(cfg().map)
		end)
		map = if ok then m else nil
	end
	Net.on("StoryFriends", function(p, ids: { number })
		return SL.list(p, ids)
	end)
	Net.on("StoryJoin", function(p, id: number)
		local ok, why = SL.join(p, id)
		return { ok = ok, why = why }
	end)
	-- arrived from another server to join somebody
	table.insert(
		conns,
		playerSvc.Ready:Connect(function(p: Player)
			local join = p:GetJoinData()
			local to = type(join.TeleportData) == "table" and join.TeleportData.story
			if type(to) ~= "number" or p:GetAttribute("StoryArrived") then
				return
			end
			p:SetAttribute("StoryArrived", true)
			for _ = 1, 20 do
				task.wait(1)
				local ok, why = chapters.join(p, to)
				if ok or not p.Parent or why == "gone" or why == "full" or why == "friends" then
					break
				end
			end
		end)
	)
	running = true
	if map then
		task.spawn(function()
			while running do
				for host, s in chapters.sessions() do
					local c = card(host, s)
					c.job, c.place = game.JobId, game.PlaceId
					pcall(function()
						map:SetAsync(tostring(host.UserId), c, cfg().ttl)
					end)
				end
				task.wait(cfg().every)
			end
		end)
	end
end

function SL:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
end

return SL
