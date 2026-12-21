--!strict
-- Runtime performance watchdog: rolling server frame time, active zombies vs budget, vehicles' part counts, total
-- world parts (sampled rarely). Warns once per breach window; `Perf.report()` feeds the admin `perf` command and the
-- PerfState attribute on Workspace (for an in-Studio overlay / soak tests).
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Perf")
local Perf = {}
Perf.Deps = { "ZombieService", "VehicleService" }
local zs, vehicles: any
local frameAvg = 1 / 60
local worldParts = 0
local lastWarn: { [string]: number } = {}
local WARN_EVERY = 120
local WORLD_SAMPLE_EVERY = 6 -- samples

function Perf:Init(all)
	zs, vehicles = all.ZombieService, all.VehicleService
end

local function warnOnce(key: string, fmt: string, ...: any)
	if os.clock() - (lastWarn[key] or -math.huge) >= WARN_EVERY then
		lastWarn[key] = os.clock()
		log:warn(fmt, ...)
	end
end

function Perf.report(): { [string]: number }
	local maxVehicleParts = 0
	for _, v in vehicles.all() do
		local n = 0
		for _, d in v.model:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
			end
		end
		maxVehicleParts = math.max(maxVehicleParts, n)
	end
	return {
		frameMs = frameAvg * 1000,
		zombies = zs.activeCount(),
		worldParts = worldParts,
		maxVehicleParts = maxVehicleParts,
	}
end

function Perf:Start()
	local budget = Config.get("Perf")
	RunService.Heartbeat:Connect(Profile.wrap("S/Perf", function(dt)
		frameAvg += (dt - frameAvg) * 0.02
	end))
	task.spawn(function()
		local n = 0
		while true do
			task.wait(budget.sampleSeconds)
			n += 1
			if n % WORLD_SAMPLE_EVERY == 1 then
				local count = 0
				for _, d in Workspace:GetDescendants() do
					if d:IsA("BasePart") then
						count += 1
					end
				end
				worldParts = count
			end
			local r = Perf.report()
			Workspace:SetAttribute(
				"PerfState",
				string.format("%.1fms z%d p%d v%d", r.frameMs, r.zombies, r.worldParts, r.maxVehicleParts)
			)
			if r.frameMs > budget.heartbeatMs then
				warnOnce(
					"frame",
					"server frame %.1f ms > budget %d ms (zombies %d)",
					r.frameMs,
					budget.heartbeatMs,
					r.zombies
				)
			end
			if r.zombies > budget.activeZombies then
				warnOnce("zombies", "active zombies %d > budget %d", r.zombies, budget.activeZombies)
			end
			if r.maxVehicleParts > budget.vehicleParts then
				warnOnce(
					"vehicle",
					"a vehicle has %d parts > budget %d",
					r.maxVehicleParts,
					budget.vehicleParts
				)
			end
			if r.worldParts > budget.worldPartWarn then
				warnOnce("world", "world has %d parts > %d", r.worldParts, budget.worldPartWarn)
			end
		end
	end)
end

return Perf
