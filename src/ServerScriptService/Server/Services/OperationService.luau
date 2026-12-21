--!strict
-- Daily / weekly operations. The active set is derived from the UTC day/week number (same everywhere); progress and
-- claims live in profile.ops and reset when the day/week rolls over.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)

local Ops = {}
Ops.Deps = {
	"DataService",
	"EconomyService",
	"ProgressionService",
	"ZombieService",
	"ZoneService",
	"MissionService",
	"ReviveService",
	"BossService",
	"EventService",
	"VehicleService",
}
local data, economy, progression, zs, zones, missions, revive, boss, events, vehicles: any
local DAY = 86400

function Ops:Init(all)
	data, economy, progression, zs, zones =
		all.DataService, all.EconomyService, all.ProgressionService, all.ZombieService, all.ZoneService
	missions, revive, boss, events, vehicles =
		all.MissionService, all.ReviveService, all.BossService, all.EventService, all.VehicleService
end

local function pick(pool: { any }, count: number, seed: number): { any }
	local rng = Random.new(seed)
	local idx = {}
	for i = 1, #pool do
		idx[i] = i
	end
	for i = #idx, 2, -1 do
		local j = rng:NextInteger(1, i)
		idx[i], idx[j] = idx[j], idx[i]
	end
	local out = {}
	for i = 1, math.min(count, #idx) do
		table.insert(out, pool[idx[i]])
	end
	return out
end

-- The ops currently active, with their period key.
function Ops.active(): { { op: any, period: string } }
	local cfg = Config.get("Operations")
	local day = os.time() // DAY
	local week = day // 7
	local out = {}
	for _, op in pick(cfg.daily, cfg.dailyCount, day * 7919) do
		table.insert(out, { op = op, period = "d" .. day })
	end
	for _, op in pick(cfg.weekly, cfg.weeklyCount, week * 104729) do
		table.insert(out, { op = op, period = "w" .. week })
	end
	return out
end

local function roll(prof: any)
	local day = os.time() // DAY
	local week = day // 7
	if prof.ops.day ~= day then
		-- drop daily progress from older days
		for key in prof.ops.progress do
			if string.sub(key, 1, 2) == "d_" then
				prof.ops.progress[key] = nil
				prof.ops.claimed[key] = nil
			end
		end
		prof.ops.day = day
	end
	if prof.ops.week ~= week then
		for key in prof.ops.progress do
			if string.sub(key, 1, 2) == "w_" then
				prof.ops.progress[key] = nil
				prof.ops.claimed[key] = nil
			end
		end
		prof.ops.week = week
	end
end

function Ops.bump(player: Player, kind: string, amount: number, zone: string?)
	local prof = data.get(player)
	if not prof then
		return
	end
	roll(prof)
	for _, a in Ops.active() do
		local op = a.op
		if op.kind == kind and (not op.zone or op.zone == zone) and not prof.ops.claimed[op.id] then
			prof.ops.progress[op.id] = math.min(op.n, (prof.ops.progress[op.id] or 0) + amount)
		end
	end
end

function Ops:Start()
	Net.on("OpsState", function(player)
		local prof = data.get(player)
		if not prof then
			return nil
		end
		roll(prof)
		local out = {}
		for _, a in Ops.active() do
			local op = a.op
			table.insert(
				out,
				{
					id = op.id,
					kind = op.kind,
					zone = op.zone,
					n = op.n,
					progress = prof.ops.progress[op.id] or 0,
					claimed = prof.ops.claimed[op.id] == true,
					credits = op.credits,
					xp = op.xp,
					tokens = op.tokens,
					weekly = string.sub(op.id, 1, 2) == "w_",
				}
			)
		end
		return out
	end)
	Net.on("OpClaim", function(player, id: string)
		local prof = data.get(player)
		if not prof then
			return false
		end
		roll(prof)
		for _, a in Ops.active() do
			local op = a.op
			if op.id == id and not prof.ops.claimed[id] and (prof.ops.progress[id] or 0) >= op.n then
				prof.ops.claimed[id] = true
				prof.stats.opsClaimed += 1
				economy.add(player, "credits", op.credits, "op:" .. id)
				if op.tokens then
					economy.add(player, "tokens", op.tokens, "op:" .. id)
				end
				progression.addXp(player, op.xp, "operation")
				return true
			end
		end
		return false
	end)
	zs.Died:Connect(function(z, info)
		local p = info and info.player
		if typeof(p) == "Instance" and (p :: Instance):IsA("Player") then
			local zone = zones.zoneAt(z.root.Position)
			Ops.bump(p :: Player, "kills", 1)
			Ops.bump(p :: Player, "zoneKills", 1, zone)
			if info.headshot then
				Ops.bump(p :: Player, "headshots", 1)
			end
		end
	end)
	missions.Completed:Connect(function(_, players: { Player })
		for _, p in players do
			Ops.bump(p, "missions", 1)
		end
	end)
	revive.Revived:Connect(function(_, reviver: Player)
		Ops.bump(reviver, "revives", 1)
	end)
	boss.Defeated:Connect(function(_, players: { Player })
		for _, p in players do
			Ops.bump(p, "boss", 1)
		end
	end)
	events.Ended:Connect(function(_, players: { Player })
		for _, p in players do
			Ops.bump(p, "events", 1)
		end
	end)
	vehicles.Winched:Connect(function(op: Player)
		Ops.bump(op, "rescues", 1)
	end)
	-- driving distance (drivers only), sampled every 2 s
	local last: { [Player]: Vector3 } = {}
	task.spawn(function()
		while true do
			task.wait(2)
			for _, p in Players:GetPlayers() do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and p:GetAttribute("VehicleRole") == "Driver" then
					local prev = last[p]
					if prev then
						local d = (root.Position - prev).Magnitude
						if d < 400 then
							Ops.bump(p, "drive", d)
							local prof = data.get(p)
							if prof then
								local v = vehicles.of(p)
								if v and v.cfg.air then
									prof.stats.distanceFlown += d
								else
									prof.stats.distanceDriven += d
								end
							end
						end
					end
					last[p] = root.Position
				else
					last[p] = nil
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		last[p] = nil
	end)
end

return Ops
