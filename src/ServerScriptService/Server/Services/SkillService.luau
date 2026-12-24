--!strict
-- Classes and skill trees (server authority). Effects are published as "Skill_<Stat>" player attributes that other
-- services and client prediction read through Logic/Perks. Medic heal aura ticks here.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Skills = require(Shared.Logic.Skills)
local Net = require(Shared.Net.Server)

local SkillSvc = {}
SkillSvc.Deps = { "DataService", "PlayerService", "EconomyService", "VitalsService", "SquadService" }
local data, playerSvc, economy, vitals, squad: any
local AURA_RADIUS = 18
local BARRACKS_RANGE = 25

function SkillSvc:Init(all)
	data, playerSvc, economy, vitals, squad =
		all.DataService, all.PlayerService, all.EconomyService, all.VitalsService, all.SquadService
end

local function apply(player: Player)
	local prof = data.get(player)
	if not prof then
		return
	end
	for name in player:GetAttributes() do
		if string.sub(name, 1, 6) == "Skill_" then
			player:SetAttribute(name, nil)
		end
	end
	for stat, v in Skills.effects(prof, Config.get("Skills")) do
		player:SetAttribute("Skill_" .. stat, v)
	end
	player:SetAttribute("Class", prof.skills.class)
	vitals.recalc(player)
end

SkillSvc.apply = apply -- E64 free test

local function nearBarracks(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, p in CollectionService:GetTagged("Interactable") do
		if
			p:IsA("BasePart")
			and p:GetAttribute("InteractId") == "Barracks"
			and (p.Position - root.Position).Magnitude <= BARRACKS_RANGE
		then
			return true
		end
	end
	return false
end

local function state(player: Player): any
	local prof = data.get(player)
	if not prof then
		return nil
	end
	return {
		class = prof.skills.class,
		points = prof.skills.points,
		unlocked = prof.skills.unlocked,
		effects = Skills.effects(prof, Config.get("Skills")),
	}
end

function SkillSvc:Start()
	local cfg = Config.get("Skills")
	playerSvc.Ready:Connect(apply)
	Net.on("SkillState", state)
	Net.on("SkillChoose", function(player, cls: string)
		local prof = data.get(player)
		if not prof or not cfg.classes[cls] or not nearBarracks(player) then
			return false, "range"
		end
		-- switching class keeps unlocked nodes of every class; only the current class's nodes apply
		prof.skills.class = cls
		apply(player)
		return true, nil
	end)
	Net.on("SkillUnlock", function(player, node: string)
		local prof = data.get(player)
		if not prof then
			return false, "unknown"
		end
		local ok, why = Skills.canUnlock(prof, cfg, node)
		if not ok then
			return false, why
		end
		prof.skills.points -= cfg.nodes[node].cost
		prof.skills.unlocked[node] = true
		apply(player)
		return true, nil
	end)
	Net.on("SkillRespec", function(player)
		local prof = data.get(player)
		if not prof or not nearBarracks(player) then
			return false, "range"
		end
		if not economy.spend(player, "credits", cfg.respecCost, "respec") then
			return false, "funds"
		end
		prof.skills.points += Skills.spent(prof, cfg)
		prof.skills.unlocked = {}
		apply(player)
		return true, nil
	end)
	-- Medic heal aura
	task.spawn(function()
		while true do
			task.wait(1)
			for _, medic in Players:GetPlayers() do
				local hps = (medic:GetAttribute("Skill_HealAura") :: number?) or 0
				local root = medic.Character
					and medic.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hps > 0 and root then
					for _, mate in squad.members(medic) do
						local r = mate.Character
							and mate.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if
							mate ~= medic
							and r
							and (r.Position - root.Position).Magnitude <= AURA_RADIUS
							and not mate:GetAttribute("Downed")
						then
							vitals.heal(mate, hps)
						end
					end
				end
			end
		end
	end)
end

return SkillSvc
