--!strict
-- Analytics through Roblox AnalyticsService: economy sources/sinks (batched per reason every flush), mission funnel,
-- onboarding steps, bosses, endings, Dawn runs, achievements. Every call is pcall'd so API changes or Studio limits
-- never break gameplay. No personal data beyond what the platform attaches (the Player).
local Players = game:GetService("Players")
local Analytics = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Telemetry")
local T = {}
T.Deps = {
	"DataService",
	"EconomyService",
	"MissionService",
	"BossService",
	"EndingService",
	"DawnService",
	"AchievementService",
}
local data, economy, missions, boss, ending, dawn, ach: any
local FLUSH = 60
type Bucket = { player: Player, currency: string, reason: string, amount: number }
local buckets: { [string]: Bucket } = {}
local warned = false

function T:Init(all)
	data, economy, missions, boss, ending, dawn, ach =
		all.DataService,
		all.EconomyService,
		all.MissionService,
		all.BossService,
		all.EndingService,
		all.DawnService,
		all.AchievementService
end

local function safe(fn: () -> ())
	local ok, err = pcall(fn)
	if not ok and not warned then
		warned = true
		log:warn("analytics unavailable: %s", tostring(err))
	end
end

function T.custom(player: Player, name: string, value: number?)
	safe(function()
		(Analytics :: any):LogCustomEvent(player, name, value or 1)
	end)
end

local function flush()
	for key, b in buckets do
		buckets[key] = nil
		if b.player.Parent and b.amount ~= 0 then
			local prof = data.get(b.player)
			safe(function()
				(Analytics :: any):LogEconomyEvent(
					b.player,
					b.amount > 0 and Enum.AnalyticsEconomyFlowType.Source
						or Enum.AnalyticsEconomyFlowType.Sink,
					b.currency,
					math.abs(b.amount),
					prof and prof[b.currency] or 0,
					b.amount > 0 and Enum.AnalyticsEconomyTransactionType.Gameplay.Name
						or Enum.AnalyticsEconomyTransactionType.Shop.Name,
					b.reason
				)
			end)
		end
	end
end

function T:Start()
	economy.Changed:Connect(function(player: Player, currency: string, amount: number, reason: string)
		-- group "mission:x", "op:x" etc. by prefix to keep cardinality low
		local tag = string.match(reason, "^([%w_]+)") or "other"
		local key = player.UserId .. "|" .. currency .. "|" .. tag .. "|" .. (amount > 0 and "+" or "-")
		local b = buckets[key]
		if not b then
			b = { player = player, currency = currency, reason = tag, amount = 0 }
			buckets[key] = b
		end
		b.amount += amount
	end)
	missions.Started:Connect(function(id: string, players: { Player })
		for _, p in players do
			safe(function()
				(Analytics :: any):LogProgressionEvent(
					p,
					"Missions",
					Enum.AnalyticsProgressionType.Start,
					1,
					id
				)
			end)
		end
	end)
	missions.Completed:Connect(function(id: string, players: { Player })
		for _, p in players do
			safe(function()
				(Analytics :: any):LogProgressionEvent(
					p,
					"Missions",
					Enum.AnalyticsProgressionType.Complete,
					1,
					id
				)
			end)
		end
	end)
	missions.Failed:Connect(function(id: string, players: { Player })
		for _, p in players do
			safe(function()
				(Analytics :: any):LogProgressionEvent(
					p,
					"Missions",
					Enum.AnalyticsProgressionType.Fail,
					1,
					id
				)
			end)
		end
	end)
	boss.Defeated:Connect(function(id: string, players: { Player })
		for _, p in players do
			T.custom(p, "BossDefeated_" .. id)
		end
	end)
	ending.Chosen:Connect(function(choice: string, players: { Player })
		for _, p in players do
			T.custom(p, "Ending_" .. choice)
		end
	end)
	dawn.Ended:Connect(function(players: { Player }, wave: number)
		for _, p in players do
			T.custom(p, "DawnWaves", wave)
		end
	end)
	ach.Unlocked:Connect(function(p: Player, id: string)
		T.custom(p, "Achievement_" .. id)
	end)
	task.spawn(function()
		while true do
			task.wait(FLUSH)
			flush()
		end
	end)
	Players.PlayerRemoving:Connect(function()
		flush()
	end)
end

return T
