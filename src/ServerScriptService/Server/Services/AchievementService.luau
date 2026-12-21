--!strict
-- Achievements: evaluated from profile state (Logic/Achievements) on a slow sweep and after notable events; grants
-- credits/tokens once, stores the unlock time in profile.achievements, and toasts the player. Also maintains the
-- stats the rules read but no other service owns (zones visited, bosses defeated, credits earned, ops claimed).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Rules = require(Shared.Logic.Achievements)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)

local Ach = {}
Ach.Deps =
	{ "DataService", "EconomyService", "ZoneService", "BossService", "MissionService", "PlayerService" }
Ach.Unlocked = Signal.new() -- (player, id)
local data, economy, zones, boss, missions, playerSvc: any
local SWEEP = 10
local pending: { [Player]: boolean } = {}

function Ach:Init(all)
	data, economy, zones, boss, missions, playerSvc =
		all.DataService,
		all.EconomyService,
		all.ZoneService,
		all.BossService,
		all.MissionService,
		all.PlayerService
end

local function ctx(): any
	return { collectibles = Config.get("Story").collectibles, reputation = Config.get("Reputation") }
end

function Ach.check(player: Player)
	local prof = data.get(player)
	if not prof then
		return
	end
	local c = ctx()
	for _, def in Config.get("Achievements").list do
		if not prof.achievements[def.id] and Rules.done(prof, def, c) then
			prof.achievements[def.id] = os.time()
			economy.add(player, "credits", def.credits, "ach:" .. def.id)
			if def.tokens then
				economy.add(player, "tokens", def.tokens, "ach:" .. def.id)
			end
			Net.fire(player, "Notify", "ach.unlocked", { name = "ach." .. def.id, credits = def.credits })
			Ach.Unlocked:Fire(player, def.id)
		end
	end
end

-- Coalesce bursts of events into one check per player per frame.
function Ach.poke(player: Player)
	if pending[player] then
		return
	end
	pending[player] = true
	task.defer(function()
		pending[player] = nil
		if player.Parent then
			Ach.check(player)
		end
	end)
end

function Ach:Start()
	Net.on("AchievementList", function(player)
		local prof = data.get(player)
		if not prof then
			return nil
		end
		local c, out = ctx(), {}
		for _, def in Config.get("Achievements").list do
			local v, n = Rules.value(prof, def, c)
			table.insert(
				out,
				{
					id = def.id,
					value = math.min(v, n),
					target = n,
					at = prof.achievements[def.id],
					credits = def.credits,
				}
			)
		end
		return out
	end)
	playerSvc.Ready:Connect(Ach.poke)
	economy.Changed:Connect(function(player: Player, currency: string, amount: number)
		local prof = data.get(player)
		if prof and currency == "credits" and amount > 0 then
			prof.stats.creditsEarned += amount
		end
	end)
	boss.Defeated:Connect(function(bossId: string, players: { Player })
		for _, p in players do
			local prof = data.get(p)
			if prof then
				prof.stats.bossKills += 1
				prof.stats.bosses[bossId] = true
				Ach.poke(p)
			end
		end
	end)
	missions.Completed:Connect(function(_, players: { Player })
		for _, p in players do
			Ach.poke(p)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(SWEEP)
			for _, p in Players:GetPlayers() do
				local prof = data.get(p)
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if prof and root then
					local z = zones.zoneAt(root.Position)
					if z then
						prof.stats.zones[z] = true
					end
				end
				Ach.check(p)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		pending[p] = nil
	end)
end

return Ach
