--!strict
-- Phase E59: red nights (Config/BloodMoon). While Workspace attribute "BloodMoon" is set, infected that were not shot
-- in the head (or blown up, or run over) get up once more, more of them gather, they are faster and pay better, and
-- nearly every body on the ground pretends. Whoever stays outside and lives until dawn is paid.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.BloodMoon)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("BloodMoon")
local BM = {}
BM.Deps = {
	"DayNightService",
	"ZombieService",
	"FallenService",
	"ZoneService",
	"EconomyService",
	"ProgressionService",
}

local daynight, zs, fallen, zones, economy, progression: any
local nights, since = 0, 0
local active, forced = false, false
local lasted = 0
local outside: { [Player]: number } = {}
local conns: { any } = {}
local rng = Random.new()
local running = false

function BM:Init(all)
	daynight, zs, fallen = all.DayNightService, all.ZombieService, all.FallenService
	zones, economy, progression = all.ZoneService, all.EconomyService, all.ProgressionService
end

local function cfg(): any
	return Config.get("BloodMoon")
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	return if c and hum and hum.Health > 0 then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function begin()
	if active then
		return
	end
	active, since, lasted = true, 0, 0
	table.clear(outside)
	Workspace:SetAttribute("BloodMoon", true)
	log:info("night %d is red", nights)
end

local function finish()
	if not active then
		return
	end
	active = false
	Workspace:SetAttribute("BloodMoon", nil)
	local r = cfg().reward
	for _, p in Players:GetPlayers() do
		if rootOf(p) and lasted > 20 and (outside[p] or 0) >= lasted * r.share then
			economy.add(p, "credits", r.credits, "bloodmoon")
			progression.addXp(p, r.xp, "bloodmoon")
			Net.fire(p, "Notify", "moon.lived", { credits = r.credits })
		end
	end
	table.clear(outside)
end

function BM.active(): boolean
	return active
end

-- TEST: a red night now, or back to day
function BM.toggle(): boolean
	if active then
		daynight.skipTo(12)
		finish()
		return false
	end
	forced = true
	daynight.skipTo(20)
	begin()
	return true
end

local function onDied(z: any, info: any)
	local c = cfg()
	if
		not active
		or z.extra.trial
		or z.extra.siegeGoal
		or z.extra.lair
		or z.extra.flee
		or z.extra.nemesis
	then
		return
	end
	if not Logic.rises(c, z.cfg.tier, z.extra.risen == true, info, rng:NextNumber()) then
		return
	end
	task.delay(rng:NextNumber(c.rise.after[1], c.rise.after[2]), function()
		if not active or not z.model.Parent then
			return
		end
		for _, p in Players:GetPlayers() do
			local root = rootOf(p)
			if root and (root.Position - z.root.Position).Magnitude < c.rise.range then
				fallen.raise(z, { hpMult = c.rise.hp, rewardMult = c.rise.pay })
				return
			end
		end
	end)
end

function BM:Start()
	table.insert(
		conns,
		daynight.NightChanged:Connect(function(night: boolean)
			if not night then
				finish()
				return
			end
			nights += 1
			since += 1
			if forced then
				forced = false
				begin()
			elseif Logic.due(cfg(), nights, since, rng:NextNumber()) then
				begin()
			end
		end)
	)
	table.insert(conns, zs.Died:Connect(onDied))
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			outside[p] = nil
		end)
	)
	running = true
	task.spawn(function()
		while running do
			task.wait(1)
			if active then
				lasted += 1
				for _, p in Players:GetPlayers() do
					if rootOf(p) and not zones.playerInSafeZone(p) then
						outside[p] = (outside[p] or 0) + 1
					end
				end
			end
		end
	end)
end

function BM:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	Workspace:SetAttribute("BloodMoon", nil)
end

return BM
