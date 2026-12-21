--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Prog = require(Shared.Logic.Progression)
local Net = require(Shared.Net.Server)

local Progression = {}
Progression.Deps = { "DataService", "EconomyService" }
local data, economy: any

function Progression:Init(all)
	data, economy = all.DataService, all.EconomyService
end

function Progression.addXp(player: Player, amount: number, reason: string)
	local p = data.get(player)
	if not p then
		return
	end
	local cfg = Config.get("Progression")
	amount = math.floor(
		amount * (player:GetAttribute("XpMult") or 1) * (Workspace:GetAttribute("XpEventMult") or 1) + 0.5
	)
	local level, xp, gained = Prog.addXp(cfg, p.level, p.xp, amount)
	p.level, p.xp = level, xp
	player:SetAttribute("Level", level)
	if gained > 0 then
		p.skills.points += gained * Config.get("Skills").pointsPerLevel
		for l = level - gained + 1, level do
			economy.add(player, "credits", cfg.creditsPerLevel, "levelup")
			if l % cfg.tokensEvery == 0 then
				economy.add(player, "tokens", 1, "levelup")
			end
		end
		Net.fire(player, "Notify", "notify.levelup", { level = level })
		if level >= cfg.veteranLevel then
			player:SetAttribute("Veteran", true)
		end
	end
	Net.fire(player, "ProfileUpdate", { level = level, xp = xp, xpNeed = Prog.xpForLevel(cfg, level) })
end

function Progression:Start()
	data.Loaded:Connect(function(player, p)
		player:SetAttribute("Level", p.level)
		player:SetAttribute("Credits", p.credits)
	end)
end

return Progression
