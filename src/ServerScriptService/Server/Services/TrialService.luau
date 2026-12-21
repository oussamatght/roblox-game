--!strict
-- Phase E20: Proving Ground trials (Config/Trials, Config/Ecosystems). Builds the arena in the world's look, runs waves ->
-- mini-bosses -> final boss with that world's creatures only, pays the survivors and sends everyone home. The boss kill
-- itself completes the world (WorldProgressionService listens to BossService.Defeated).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Ecosystem = require(Shared.Logic.Ecosystem)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)
local Arena = require(ServerStorage.ModelFactory.TrialArena)

local log = Logger.new("Trial")
local Trial = {}
Trial.Deps = {
	"ZombieService",
	"BossService",
	"VehicleService",
	"AntiExploitService",
	"EconomyService",
	"ProgressionService",
	"WorldProgressionService",
}

type Run = {
	id: number,
	world: number,
	members: { [Player]: CFrame }, -- where to send them back
	arena: Model,
	over: boolean,
}

local zs, boss, vehicles, anti, econ, prog, campaign: any
local run: Run? = nil
local nextId = 0
local rng = Random.new()

function Trial:Init(all)
	zs, boss, vehicles, anti = all.ZombieService, all.BossService, all.VehicleService, all.AntiExploitService
	econ, prog, campaign = all.EconomyService, all.ProgressionService, all.WorldProgressionService
	campaign.setTrials(Trial) -- Phase E23: world travel enters mission-less worlds through their trial
end

local function cfg(): any
	return Config.get("Trials")
end
local function origin(): Vector3
	local o = cfg().origin
	return Vector3.new(o[1], o[2], o[3])
end
local function rootOf(p: Player): BasePart?
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if hum and hum.Health > 0 then root else nil
end

local function teleport(p: Player, cf: CFrame)
	local root = rootOf(p)
	if root then
		anti.exempt(p, 6)
		task.spawn(function()
			pcall(function()
				p:RequestStreamAroundAsync(cf.Position, 4)
			end)
		end)
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = cf
	end
end

local function tell(r: Run, kind: string, data: any)
	for p in r.members do
		Net.fire(p, "TrialState", kind, r.world, data)
	end
end

local function alive(r: Run): number
	local n = 0
	for _, z in zs.all() do
		if z.extra.trial == r.id and z.state ~= "Dead" then
			n += 1
		end
	end
	return n
end

-- members still fighting: alive and inside the arena
local function fighting(r: Run): number
	local n = 0
	for p in r.members do
		local root = rootOf(p)
		if root and (root.Position - origin()).Magnitude < cfg().size then
			n += 1
		end
	end
	return n
end

local function edge(): Vector3
	local a, d = rng:NextNumber(0, math.pi * 2), cfg().size * 0.4
	return origin() + Vector3.new(math.cos(a) * d, 2, math.sin(a) * d)
end

local function release(r: Run, p: Player)
	local back = r.members[p]
	r.members[p] = nil
	p:SetAttribute("Trial", nil)
	if back then
		teleport(p, back)
	end
	Net.fire(p, "TrialState", "left", r.world)
end

local function finish(r: Run, won: boolean)
	if r.over then
		return
	end
	r.over = true
	local world = Config.get("Ecosystems").worlds[r.world]
	tell(r, if won then "won" else "lost", nil)
	log:info("world %d trial %s", r.world, won and "won" or "lost")
	for _, z in zs.all() do
		if z.extra.trial == r.id and z.state ~= "Dead" then
			if z.type == world.boss then
				boss.dismiss(world.boss)
			else
				zs.despawn(z)
			end
		end
	end
	if won then
		local pay = cfg().reward
		for p in r.members do
			econ.add(p, "credits", pay.credits + pay.perWorld * r.world, "trial")
			prog.addXp(p, pay.xp + pay.xpPerWorld * r.world, "trial")
		end
	end
	task.wait(if won then cfg().returnAfter else 3)
	for p in table.clone(r.members) do
		release(r, p)
	end
	r.arena:Destroy()
	run = nil
end

-- waits until the stage is cleared. Returns false when the trial is lost.
local function clearStage(r: Run, pending: () -> boolean): boolean
	local t = 0
	while not r.over do
		task.wait(0.5)
		t += 0.5
		if fighting(r) == 0 or t > cfg().stageTimeout then
			return false
		end
		if not pending() and alive(r) == 0 then
			return true
		end
	end
	return false
end

local function hunter(r: Run, typeId: string)
	local z = zs.spawn(typeId, edge(), { exact = true, trial = r.id })
	if z then
		z.noisePos, z.noiseT = origin(), os.clock() + 20 -- walk in from the wall, then hunt
	end
end

local function play(r: Run)
	local c, eco = cfg(), Config.get("Ecosystems")
	local world = eco.worlds[r.world]
	local normal = Ecosystem.ofTier(eco, r.world, "normal")
	local special = Ecosystem.ofTier(eco, r.world, "special")
	tell(r, "start", nil)
	task.wait(c.breather)
	local stages = #c.waves + 2
	for i, base in c.waves do
		tell(r, "stage", { n = i, total = stages })
		local left = math.floor(base * (1 + c.perPlayer * math.max(fighting(r) - 1, 0)) + 0.5)
		task.spawn(function()
			local k = 0
			while left > 0 and not r.over do
				if alive(r) < c.maxAlive then
					k += 1
					-- every fourth arrival is a special; the pairings change with the wave
					local pool = if k % 4 == 0 then special else normal
					hunter(r, pool[(k + i) % #pool + 1])
					left -= 1
				end
				task.wait(c.spawnEvery)
			end
		end)
		local won = clearStage(r, function()
			return left > 0
		end)
		if not won then
			finish(r, false)
			return
		end
		task.wait(c.breather)
	end
	tell(r, "stage", { n = stages - 1, total = stages })
	tell(r, "mini", nil)
	for _, id in Ecosystem.ofTier(eco, r.world, "miniboss") do
		hunter(r, id)
	end
	local cleared = clearStage(r, function()
		return false
	end)
	if not cleared then
		finish(r, false)
		return
	end
	task.wait(c.breather)
	if r.over then
		return
	end
	tell(r, "stage", { n = stages, total = stages })
	tell(r, "boss", nil)
	local b = boss.spawn(world.boss, origin() + Vector3.new(0, 2, -c.size * 0.3), r.id)
	if not b or b.z.extra.trial ~= r.id then
		finish(r, false) -- the same boss is already fighting in the open world
		return
	end
	local won = false
	while not r.over do
		task.wait(0.5)
		if b.z.state == "Dead" then
			won = true
			break
		elseif fighting(r) == 0 then
			break
		end
	end
	finish(r, won)
end

-- Starts world n's trial, or joins it when it is already running. free = tester command, no unlock needed.
function Trial.enter(player: Player, worldId: number, free: boolean?): (boolean, string?)
	local world = Config.get("Ecosystems").worlds[worldId]
	local root = rootOf(player)
	if not world or not root or player:GetAttribute("Downed") then
		return false, "trial.locked"
	end
	if not free and not campaign.unlocked(player, worldId) then
		return false, "trial.locked"
	end
	if vehicles.of(player) then
		return false, "trial.vehicle"
	end
	local current = run
	if current and (current.over or current.world ~= worldId) then
		return false, "trial.busy"
	end
	local active: Run
	if current then
		active = current
	else
		nextId += 1
		active = {
			id = nextId,
			world = worldId,
			members = {},
			arena = Arena.build(world, cfg(), origin()),
			over = false,
		}
		run = active
	end
	if active.members[player] then
		return true
	end
	active.members[player] = root.CFrame
	player:SetAttribute("Trial", worldId)
	teleport(player, CFrame.new(origin() + Vector3.new(rng:NextNumber(-8, 8), 4, rng:NextNumber(-8, 8))))
	if not current then
		task.spawn(function()
			local ok, err = pcall(play, active)
			if not ok then
				log:error("trial failed: %s", tostring(err))
				finish(active, false)
			end
		end)
	end
	return true
end

function Trial.leave(player: Player): boolean
	local r = run
	if r and r.members[player] then
		release(r, player)
		return true
	end
	return false
end

-- Tester command: ends the current stage by removing its infected (not the boss).
function Trial.skip(): string
	local r = run
	if not r then
		return "no trial"
	end
	local n = 0
	for _, z in zs.all() do
		if z.extra.trial == r.id and z.cfg.tier ~= "boss" then
			zs.despawn(z)
			n += 1
		end
	end
	return "removed " .. n
end

function Trial:Start()
	Net.on("TrialEnter", function(player, worldId: number)
		return Trial.enter(player, worldId)
	end)
	Net.on("TrialLeave", function(player)
		return Trial.leave(player)
	end)
	local function hook(p: Player)
		-- a respawn happens at the Fort: the player left the arena by dying
		p.CharacterAdded:Connect(function()
			local r = run
			if r and r.members[p] then
				r.members[p] = nil
				p:SetAttribute("Trial", nil)
				Net.fire(p, "TrialState", "left", r.world)
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		local r = run
		if r then
			r.members[p] = nil
		end
	end)
end

return Trial
