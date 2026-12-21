--!strict
-- Firing range: moving silhouette targets on RangeTarget markers. Hits increase player attribute RangeScore.
-- Phase E4: timed drill (Range upgrade tier 1) and elite drill (tier 2: faster targets, headshots worth double).
-- Drill state: player attributes DrillEndsAt (server time), DrillScore, DrillElite; best score in profile.stats.rangeBest.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Profile = require(ReplicatedStorage.Shared.Util.Profile)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local FortLogic = require(ReplicatedStorage.Shared.Logic.Fort)
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Range = {}
Range.Deps = { "CombatService", "WorldService", "DataService", "ProgressionService", "EconomyService" }
local combat, data, prog, econ: any
local lastReward: { [Player]: number } = {}
local speedMult = 1
-- Phase E12 perf: targets only slide while someone is near the Range (each moving target replicated every frame)
local active = false
local targetBases: { Vector3 } = {}

function Range:Init(all)
	combat, data, prog, econ = all.CombatService, all.DataService, all.ProgressionService, all.EconomyService
end

local function inDrill(p: Player): boolean
	return (p:GetAttribute("DrillEndsAt") or 0) > Workspace:GetServerTimeNow()
end

local function nearRange(p: Player): boolean
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, part in CollectionService:GetTagged("Interactable") do
		if
			part:IsA("BasePart")
			and part:GetAttribute("InteractId") == "FiringRange"
			and (part.Position - root.Position).Magnitude <= 40
		then
			return true
		end
	end
	return false
end

local function refreshSpeed()
	speedMult = 1
	for _, p in Players:GetPlayers() do
		if inDrill(p) and p:GetAttribute("DrillElite") then
			speedMult = Config.get("FortDefense").drill.eliteSpeedMult
		end
	end
end

local function finishDrill(p: Player)
	local d = Config.get("FortDefense").drill
	local score = p:GetAttribute("DrillScore") or 0
	p:SetAttribute("DrillEndsAt", nil)
	refreshSpeed()
	local profile = data.get(p)
	if profile then
		profile.stats.rangeBest = math.max(profile.stats.rangeBest or 0, score)
	end
	local paid = false
	if score >= d.minScore and FortLogic.rewardDue(lastReward[p], os.clock(), d.rewardCooldown) then
		lastReward[p] = os.clock()
		prog.addXp(p, d.rewardXp, "drill")
		econ.add(p, "credits", d.rewardCredits, "drill")
		paid = true
	end
	Net.fire(
		p,
		"Notify",
		paid and "drill.reward" or "drill.done",
		{ score = score, best = profile and profile.stats.rangeBest or score, xp = d.rewardXp }
	)
end

-- returns ok, reason ("tier" | "range" | "busy")
function Range.startDrill(p: Player, elite: boolean): (boolean, string?)
	local d = Config.get("FortDefense").drill
	local tier = p:GetAttribute("Base_range") or 0
	if tier < 1 or (elite and tier < d.eliteTier) then
		return false, "tier"
	end
	if not nearRange(p) then
		return false, "range"
	end
	if inDrill(p) then
		return false, "busy"
	end
	p:SetAttribute("DrillScore", 0)
	p:SetAttribute("DrillElite", elite or nil)
	p:SetAttribute("DrillEndsAt", Workspace:GetServerTimeNow() + d.seconds)
	refreshSpeed()
	task.delay(d.seconds, function()
		if p.Parent and p:GetAttribute("DrillEndsAt") then
			finishDrill(p)
		end
	end)
	return true, nil
end

local function makeTarget(marker: BasePart)
	local lane = marker:GetAttribute("Lane") or 1
	local m = Instance.new("Model")
	m.Name = "RangeTarget"
	local function part(size: Vector3, offset: Vector3, color: Color3, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Size, p.Anchored, p.CanCollide, p.Color, p.Material = size, true, false, color, Enum.Material.Metal
		if shape then
			p.Shape = shape
		end
		p.CFrame = marker.CFrame * CFrame.new(offset)
		p.Parent = m
		return p
	end
	local body = part(Vector3.new(2.6, 3.4, 0.3), Vector3.new(0, 0, 0), Color3.fromRGB(190, 38, 38))
	part(Vector3.new(1.4, 1.4, 0.3), Vector3.new(0, 2.4, 0), Color3.fromRGB(235, 160, 30), Enum.PartType.Ball)
	m.PrimaryPart = body
	m.Parent = Workspace
	local down = false
	local base = marker.Position
	local speed = 0.4 + lane * 0.25
	combat.register({
		model = m,
		root = body,
		kind = "target",
		radius = 1.4,
		height = 5.5,
		headY = 2.4,
		alive = function()
			return not down
		end,
		takeDamage = function(_, info)
			down = true
			local pl: Player? = info and info.player
			if pl then
				pl:SetAttribute(
					"RangeScore",
					(pl:GetAttribute("RangeScore") or 0) + (info.headshot and 2 or 1)
				)
				if inDrill(pl) then
					local pts =
						FortLogic.drillPoints(info.headshot == true, pl:GetAttribute("DrillElite") == true)
					pl:SetAttribute("DrillScore", (pl:GetAttribute("DrillScore") or 0) + pts)
				end
			end
			m:PivotTo(m:GetPivot() * CFrame.Angles(math.rad(-80), 0, 0))
			task.delay(2.5, function()
				down = false
			end)
			return false
		end,
	})
	local t0 = math.random() * 6
	table.insert(targetBases, base)
	RunService.Heartbeat:Connect(Profile.wrap("S/Range", function()
		if active and not down and m.Parent then
			local x = math.sin(os.clock() * speed * speedMult + t0) * 20
			m:PivotTo(CFrame.new(base + Vector3.new(x, 0, 0)) * marker.CFrame.Rotation)
		end
	end))
end

function Range:Start()
	Net.on("RangeDrill", function(p, elite)
		local ok, why = Range.startDrill(p, elite == true)
		return { ok = ok, reason = why }
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastReward[p] = nil
	end)
	for _, mk in CollectionService:GetTagged("RangeTarget") do
		if mk:IsA("BasePart") then
			makeTarget(mk)
		end
	end
	local radius = Config.get("Perf").rangeActiveRadius
	task.spawn(function()
		while true do
			local near = false
			for _, p in Players:GetPlayers() do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					for _, b in targetBases do
						if (root.Position - b).Magnitude < radius then
							near = true
							break
						end
					end
				end
				if near then
					break
				end
			end
			active = near
			task.wait(1)
		end
	end)
end

return Range
