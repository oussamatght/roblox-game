--!strict
-- Obstacle course in the Fort training area (Phase E4). Interact at the start arch to begin a timed run: pass the
-- checkpoints in order (server checks positions), crouch under the laser bars (+penalty seconds if standing),
-- finish within the timeout. Best time is saved in profile.stats.courseBest; a run under par pays XP (rate limited).
-- Client reads player attributes CourseStartAt (server time), CourseCp (next checkpoint index), CoursePenalty.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local FortLogic = require(Shared.Logic.Fort)

local Training = {}
Training.Deps = { "InteractService", "DataService", "ProgressionService", "ZoneService" }

local interact, data, prog: any
type Run = { started: number, cp: number, penalty: number, lasers: { [number]: boolean } }
local runs: { [Player]: Run } = {}
local lastReward: { [Player]: number } = {}
local origin = Vector3.zero

function Training:Init(all)
	interact, data, prog = all.InteractService, all.DataService, all.ProgressionService
end

local function clear(p: Player)
	runs[p] = nil
	p:SetAttribute("CourseStartAt", nil)
	p:SetAttribute("CourseCp", nil)
	p:SetAttribute("CoursePenalty", nil)
end

function Training.start(p: Player): boolean
	if runs[p] then
		return false
	end
	runs[p] = { started = os.clock(), cp = 1, penalty = 0, lasers = {} }
	p:SetAttribute("CourseStartAt", Workspace:GetServerTimeNow())
	p:SetAttribute("CourseCp", 1)
	p:SetAttribute("CoursePenalty", 0)
	Net.fire(p, "Notify", "course.go")
	return true
end

local function finish(p: Player, run: Run)
	local c = Config.get("FortDefense").course
	local time = (os.clock() - run.started) + run.penalty
	clear(p)
	local profile = data.get(p)
	local best = time
	if profile then
		local prev = profile.stats.courseBest or 0
		best = (prev > 0 and prev < time) and prev or time
		profile.stats.courseBest = best
	end
	local paid = time <= c.par and FortLogic.rewardDue(lastReward[p], os.clock(), c.rewardCooldown)
	if paid then
		lastReward[p] = os.clock()
		prog.addXp(p, c.rewardXp, "course")
	end
	Net.fire(p, "Notify", paid and "course.reward" or "course.done", {
		t = string.format("%.1f", time),
		best = string.format("%.1f", best),
		xp = c.rewardXp,
	})
end

local function step()
	local fd = Config.get("FortDefense")
	local c = fd.course
	for p, run in runs do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if not root or not hum or hum.Health <= 0 or os.clock() - run.started > c.timeout then
			Net.fire(p, "Notify", "course.failed")
			clear(p)
			continue
		end
		local local_ = root.Position - origin
		local nextCp = FortLogic.courseStep(fd, run.cp, local_.X, local_.Z)
		if nextCp ~= run.cp then
			run.cp = nextCp
			p:SetAttribute("CourseCp", nextCp)
			if FortLogic.courseDone(fd, nextCp) then
				finish(p, run)
				continue
			end
		end
		-- laser bars: standing up while passing under one costs penalty seconds (once per bar)
		for i, l in c.lasers do
			if not run.lasers[i] then
				local dx, dz = local_.X - l.x, local_.Z - l.z
				if dx * dx + dz * dz < 2.2 * 2.2 then
					run.lasers[i] = true
					if not p:GetAttribute("Crouched") then
						run.penalty += c.laserPenalty
						p:SetAttribute("CoursePenalty", run.penalty)
						Net.fire(p, "Notify", "course.laser", { s = c.laserPenalty })
					end
				end
			end
		end
	end
end

function Training:Start()
	local center = Config.get("Zones").A.center
	origin = Vector3.new(center[1], 0, center[2])
	interact.Interacted:Connect(function(p: Player, id: string)
		if id == "ObstacleCourse" then
			if runs[p] then
				clear(p) -- interacting again at the start cancels / restarts
			end
			Training.start(p)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		runs[p] = nil
		lastReward[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			step()
		end
	end)
end

return Training
