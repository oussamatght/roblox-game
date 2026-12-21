--!strict
-- Downed state: lethal damage downs a player instead (if a teammate could help). Bleed-out timer, crawl speed,
-- hold-to-revive ProximityPrompt on the downed player (Medic class revives faster), reward + stats.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Perks = require(Shared.Logic.Perks)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)

local Revive = {}
Revive.Deps = { "VitalsService", "SquadService", "DataService", "ProgressionService" }
Revive.Revived = Signal.new() -- (downed, reviver)

local vitals, squad, data, progression: any
local prompts: { [Player]: ProximityPrompt } = {}

function Revive:Init(all)
	vitals, squad, data, progression =
		all.VitalsService, all.SquadService, all.DataService, all.ProgressionService
end

local function others(player: Player): boolean
	-- downed only matters if someone else is alive and up to revive you
	for _, p in Players:GetPlayers() do
		if p ~= player and not p:GetAttribute("Downed") then
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				return true
			end
		end
	end
	return false
end

local function clear(player: Player)
	player:SetAttribute("Downed", nil)
	player:SetAttribute("BleedUntil", nil)
	if prompts[player] then
		prompts[player]:Destroy()
		prompts[player] = nil
	end
	vitals.recalc(player)
end

local function down(player: Player)
	local balance = Config.get("Balance")
	player:SetAttribute("Downed", true)
	player:SetAttribute("BleedUntil", Workspace:GetServerTimeNow() + balance.downedBleedSeconds)
	vitals.recalc(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "RevivePrompt"
	pp.ActionText = "" -- localized on the client (InteractController reads LocKey on the parent)
	pp.HoldDuration = balance.reviveSeconds
	pp.MaxActivationDistance = 8
	pp.RequiresLineOfSight = false
	pp.Parent = root
	root:SetAttribute("LocKey", "revive.prompt")
	prompts[player] = pp
	pp.PromptButtonHoldBegan:Connect(function(reviver)
		-- medics revive faster: shorten the hold for this attempt
		local prof = data.get(reviver)
		local medic = (prof and prof.skills.class == "Medic") and balance.medicReviveMult or 1
		pp.HoldDuration = balance.reviveSeconds * medic * Perks.mult(reviver, "ReviveMult")
	end)
	pp.Triggered:Connect(function(reviver)
		if reviver == player or reviver:GetAttribute("Downed") or not player:GetAttribute("Downed") then
			return
		end
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not hum then
			return
		end
		clear(player)
		hum.Health = hum.MaxHealth * balance.reviveHealthFraction
		local prof = data.get(reviver)
		if prof then
			prof.stats.revives += 1
		end
		progression.addXp(reviver, 75, "revive")
		for _, p in squad.members(player) do
			Net.fire(p, "Notify", "revive.done", { name = player.DisplayName })
		end
		Revive.Revived:Fire(player, reviver)
	end)
end

function Revive:Start()
	local balance = Config.get("Balance")
	vitals.DeathInterceptor = function(player: Player, _cause: string): boolean
		if player:GetAttribute("Downed") then
			-- extra hits while downed shorten the bleed-out; the timer loop finishes the job
			local t = (player:GetAttribute("BleedUntil") or 0) - balance.downedHitPenalty
			player:SetAttribute("BleedUntil", t)
			return t > Workspace:GetServerTimeNow()
		end
		if not others(player) then
			return false
		end
		down(player)
		return true
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = Workspace:GetServerTimeNow()
			for _, p in Players:GetPlayers() do
				if p:GetAttribute("Downed") and (p:GetAttribute("BleedUntil") or 0) <= now then
					clear(p)
					local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
					if hum then
						hum.Health = 0
					end
				end
			end
		end
	end)
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			clear(p)
		end)
	end)
	for _, p in Players:GetPlayers() do
		p.CharacterAdded:Connect(function()
			clear(p)
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		prompts[p] = nil
	end)
end

return Revive
