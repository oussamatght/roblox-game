--!strict
-- Player lifecycle glue: waits for profile, exposes ready state, applies settings.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Server)
local ReplaySignal = require(Shared.Util.ReplaySignal)
local Table = require(Shared.Util.Table)
local Config = require(Shared.Config)

local PlayerService = {}
PlayerService.Deps = { "DataService" }
-- (player, profile) profile loaded AND client booted; services that connect later hear of players already ready
PlayerService.Ready = ReplaySignal.new()
local data: any
local clientReady: { [Player]: boolean } = {}
local profileReady: { [Player]: boolean } = {}

local function check(player: Player)
	if clientReady[player] and profileReady[player] then
		PlayerService.Ready:Fire(player, data.get(player))
	end
end

function PlayerService:Init(all)
	data = all.DataService
end

function PlayerService:Start()
	data.Loaded:Connect(function(player, profile, temp)
		profileReady[player] = true
		if temp then
			Net.fire(player, "Notify", "notify.tempProfile")
		end
		Net.fire(
			player,
			"ProfileUpdate",
			{ credits = profile.credits, level = profile.level, xp = profile.xp, settings = profile.settings }
		)
		check(player)
	end)
	-- H3: another save slot is about to be loaded: everybody hears of the player again
	data.Unloading:Connect(function(player)
		profileReady[player] = nil
		PlayerService.Ready:Forget(player)
	end)
	Net.on("ClientReady", function(player)
		clientReady[player] = true
		check(player)
	end)
	Net.on("SetSetting", function(player, key, value)
		local p = data.get(player)
		if p and (p.settings[key] ~= nil or Table.count(p.settings) < Config.get("Balance").settingsMax) then
			p.settings[key] = value
		end
	end)
	Net.on("ProfileState", function(player)
		local p = data.get(player)
		if not p then
			return nil
		end
		return {
			level = p.level,
			xp = p.xp,
			credits = p.credits,
			tokens = p.tokens,
			scrap = p.scrap,
			owned = p.owned,
			unlocks = p.unlocks,
			loadout = p.loadout,
			stats = p.stats,
			story = p.story,
			mastery = p.mastery,
			base = p.base,
			settings = p.settings,
			skills = p.skills,
			reputation = p.reputation,
			achievements = p.achievements,
			cosmetic = p.cosmetic, -- Phase E12 Operator screen
		}
	end)
	Net.on("Ping", function()
		return os.clock()
	end)
	Players.PlayerRemoving:Connect(function(p)
		clientReady[p], profileReady[p] = nil, nil
		PlayerService.Ready:Forget(p)
	end)
end

return PlayerService
