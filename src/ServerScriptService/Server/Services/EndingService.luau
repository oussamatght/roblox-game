--!strict
-- Chapter 5 finale: when the Prototype falls, the squad votes Cure / Seal / Burn. Majority wins; a tie goes to the
-- squad leader's vote (or Seal if the leader didn't vote). Each player gets the ending's title + emblem, Burn carries
-- a hidden reputation penalty, the ending cutscene plays, and the global tally (DataStore, best effort) decides the
-- server-wide "dominant ending" that flavours Dawn Protocol briefings (Workspace attribute DominantEnding).
local Workspace = game:GetService("Workspace")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Endings = require(Shared.Logic.Endings)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Ending")
local Ending = {}
Ending.Deps = { "DataService", "MissionService", "SquadService", "PlayerService" }
Ending.Chosen = Signal.new() -- (choice, players)
local data, missions, squad, playerSvc: any
local FINALE = "aegis_prototype"
local TALLY_STORE, TALLY_KEY = "EchoEndings", "global"

type Vote = {
	players: { Player },
	leader: Player,
	votes: { [Player]: string },
	closesAt: number,
	done: boolean,
}
local open: { Vote } = {}

function Ending:Init(all)
	data, missions, squad, playerSvc =
		all.DataService, all.MissionService, all.SquadService, all.PlayerService
end

local function tally(v: Vote): ({ [string]: number }, string)
	return Endings.tally(v.votes, v.leader)
end

local function bumpGlobal(choice: string)
	task.spawn(function()
		local ok, err = pcall(function()
			local ds = DataStoreService:GetDataStore(TALLY_STORE)
			local new = ds:UpdateAsync(TALLY_KEY, function(old: any)
				old = old or { cure = 0, seal = 0, burn = 0 }
				old[choice] = (old[choice] or 0) + 1
				return old
			end)
			local top, n = "", -1
			for c, k in new do
				if k > n then
					top, n = c, k
				end
			end
			Workspace:SetAttribute("DominantEnding", top)
		end)
		if not ok then
			log:warn("ending tally unavailable: %s", tostring(err))
		end
	end)
end

local function resolve(v: Vote)
	if v.done then
		return
	end
	v.done = true
	local counts, c = tally(v)
	local balance = Config.get("Balance")
	for _, p in v.players do
		local prof = data.get(p)
		if p.Parent and prof then
			prof.story.ending = c
			prof.story.endings = prof.story.endings or {}
			prof.story.endings[c] = true
			prof.unlocks["title_" .. c] = true
			prof.owned.cosmetics["emblem_" .. c] = true
			-- Phase E11: the ending's award gear (wearable at the Outfitter) and its title shown to the squad
			local gear = Config.get("Story").endingRewards[c]
			if gear then
				prof.owned.cosmetics[gear] = true
				Net.fire(
					p,
					"Notify",
					"ending.reward",
					{ item = Config.get("Market").cosmetics[gear].nameKey, title = "title." .. c }
				)
			end
			if c == "burn" then
				prof.reputation.Medical = math.max(0, (prof.reputation.Medical or 0) - balance.burnRepPenalty) -- secret penalty
			end
			p:SetAttribute("Ending", c)
			Net.fire(p, "EndingVoteState", counts, c)
			Net.fire(p, "Cutscene", "ending_" .. c)
		end
	end
	bumpGlobal(c)
	Ending.Chosen:Fire(c, v.players)
	log:info("ending chosen: %s", c)
end

function Ending:Start()
	local balance = Config.get("Balance")
	-- Phase E11: restore the player's ending (title shown in squad markers) when they join
	playerSvc.Ready:Connect(function(p: Player, prof: any)
		local e = prof.story and prof.story.ending
		if type(e) == "string" and e ~= "" then
			p:SetAttribute("Ending", e)
		end
	end)
	missions.Completed:Connect(function(id: string, players: { Player })
		if id ~= FINALE or #players == 0 then
			return
		end
		local leader = players[1]
		for _, p in players do
			if squad.idOf(p) == p.UserId then
				leader = p
			end
		end
		local v: Vote = {
			players = players,
			leader = leader,
			votes = {},
			closesAt = os.clock() + balance.endingVoteSeconds,
			done = false,
		}
		table.insert(open, v)
		for _, p in players do
			Net.fire(p, "EndingVoteOpen", balance.endingVoteSeconds)
		end
		task.delay(balance.endingVoteSeconds, function()
			resolve(v)
		end)
	end)
	Net.on("EndingVote", function(player: Player, choice: string)
		for i = #open, 1, -1 do
			local v = open[i]
			if v.done then
				table.remove(open, i)
			elseif table.find(v.players, player) and os.clock() <= v.closesAt then
				v.votes[player] = choice
				local counts = tally(v)
				for _, p in v.players do
					Net.fire(p, "EndingVoteState", counts, nil)
				end
				local all = true
				for _, p in v.players do
					if p.Parent and not v.votes[p] then
						all = false
					end
				end
				if all then
					resolve(v)
				end
			end
		end
	end)
	-- read the global tally once at boot
	task.spawn(function()
		local ok, t = pcall(function()
			return DataStoreService:GetDataStore(TALLY_STORE):GetAsync(TALLY_KEY)
		end)
		if ok and type(t) == "table" then
			local top, n = "", -1
			for c, k in t do
				if type(k) == "number" and k > n then
					top, n = c, k
				end
			end
			Workspace:SetAttribute("DominantEnding", top)
		end
	end)
end

return Ending
