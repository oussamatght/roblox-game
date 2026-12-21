--!strict
-- Dawn Protocol (post-game skeleton): endless escalating waves at Lakeside Dam. A squad member with any ending
-- unlocked starts it at the DawnBeacon; waves grow each round, elites join every eliteEvery waves, the Tidecaller
-- arrives at bossWave. Extract at the beacon to bank credits/XP/tokens; a full squad wipe pays wipePayout.
-- The weekly modifier is picked from the UTC week number. One run per squad; zombies respect the global cap.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Dawn")
local Dawn = {}
Dawn.Deps = {
	"DataService",
	"InteractService",
	"ZombieService",
	"BossService",
	"SquadService",
	"EconomyService",
	"ProgressionService",
	"WeatherService",
	"MissionService",
	"DayNightService",
}
Dawn.Ended = Signal.new() -- (players, wave, extracted)
local data, interact, zs, boss, squad, economy, progression, weather, missions, daynight: any
local DAY = 86400

type Run = {
	squadId: number,
	players: { Player },
	wave: number,
	nextWave: number,
	centre: Vector3,
	modifier: any,
	bossDone: boolean,
}
local runs: { [number]: Run } = {}

function Dawn:Init(all)
	data, interact, zs, boss, squad, economy, progression, weather, missions =
		all.DataService,
		all.InteractService,
		all.ZombieService,
		all.BossService,
		all.SquadService,
		all.EconomyService,
		all.ProgressionService,
		all.WeatherService,
		all.MissionService
	daynight = all.DayNightService
end

function Dawn.modifier(): any
	local mods = Config.get("DawnProtocol").modifiers
	local week = (os.time() // DAY) // 7
	return mods[week % #mods + 1]
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function push(run: Run)
	for _, p in run.players do
		if p.Parent then
			Net.fire(
				p,
				"DawnState",
				{
					wave = run.wave,
					nextIn = math.max(0, run.nextWave - os.clock()),
					modifier = run.modifier.locKey,
				}
			)
		end
	end
end

local function finish(run: Run, extracted: boolean)
	runs[run.squadId] = nil
	local cfg = Config.get("DawnProtocol")
	local done = math.max(0, run.wave - 1) -- waves fully survived
	local mult = extracted and 1 or cfg.wipePayout
	for _, p in run.players do
		if p.Parent and done > 0 then
			economy.add(p, "credits", math.floor(cfg.creditsPerWave * done * mult), "dawn")
			progression.addXp(p, math.floor(cfg.xpPerWave * done * mult), "dawn")
			local tokens = done // cfg.tokensEvery
			if tokens > 0 then
				economy.add(p, "tokens", tokens, "dawn")
			end
			local prof = data.get(p)
			if prof then
				prof.stats.dawnBest = math.max(prof.stats.dawnBest or 0, done)
			end
		end
		if p.Parent then
			Net.fire(p, "DawnState", nil)
			Net.fire(p, "Notify", extracted and "dawn.extracted" or "dawn.wiped", { n = done })
		end
	end
	if run.modifier.weather then
		weather.set("Clear")
	end
	Dawn.Ended:Fire(run.players, done, extracted)
	log:info("dawn run ended at wave %d (extracted=%s)", done, tostring(extracted))
end

local function spawnWave(run: Run)
	local cfg = Config.get("DawnProtocol")
	local balance = Config.get("Balance")
	local mod = run.modifier
	run.wave += 1
	local size = math.min(
		cfg.maxWaveSize,
		math.floor((cfg.baseSize + cfg.sizePerWave * (run.wave - 1)) * (mod.sizeMult or 1))
	)
	local rng = Random.new()
	local rosterN = math.min(#cfg.roster, 2 + run.wave)
	for i = 1, size do
		if zs.activeCount() >= balance.maxActiveZombies then
			break
		end
		local a = rng:NextNumber(0, math.pi * 2)
		local pos = run.centre
			+ Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(
				cfg.spawnRadius[1],
				cfg.spawnRadius[2]
			)
			+ Vector3.new(0, 3, 0)
		local z = zs.spawn(cfg.roster[rng:NextInteger(1, rosterN)], pos)
		if z then
			z.noisePos, z.noiseT = run.centre, os.clock()
		end
	end
	if run.wave % (mod.eliteEvery or cfg.eliteEvery) == 0 then
		zs.spawn(
			cfg.elites[rng:NextInteger(1, #cfg.elites)],
			run.centre + Vector3.new(0, 3, cfg.spawnRadius[2])
		)
	end
	if run.wave == cfg.bossWave and not run.bossDone then
		run.bossDone = true
		boss.spawn(cfg.boss, run.centre + Vector3.new(0, 3, -cfg.spawnRadius[2]))
	end
	for _, p in run.players do
		Net.fire(p, "Notify", "dawn.wave", { n = run.wave })
	end
	run.nextWave = os.clock() + cfg.waveSeconds
	push(run)
end

function Dawn:Start()
	interact.Interacted:Connect(function(player: Player, id: string, part: BasePart)
		if id ~= "DawnBeacon" then
			return
		end
		local sid = squad.idOf(player)
		local run = runs[sid]
		if run then
			finish(run, true) -- beacon again = extract
			return
		end
		local members = squad.members(player)
		local eligible = false
		for _, p in members do
			local prof = data.get(p)
			if prof and prof.story.ending ~= "" then
				eligible = true
			end
		end
		if not eligible then
			Net.fire(player, "Notify", "dawn.locked")
			return
		end
		if missions.runOf(player) then
			Net.fire(player, "Notify", "dawn.busy")
			return
		end
		local mod = Dawn.modifier()
		local new: Run = {
			squadId = sid,
			players = members,
			wave = 0,
			nextWave = os.clock() + 8,
			centre = Pois.get("DamControl") or part.Position,
			modifier = mod,
			bossDone = false,
		}
		runs[sid] = new
		if mod.weather then
			weather.set(mod.weather)
		end
		if mod.night and not daynight.isNight() then
			daynight.skipTo(22)
		end
		local dominant = game:GetService("Workspace"):GetAttribute("DominantEnding") :: string?
		local flavour = (dominant and dominant ~= "") and dominant or "none"
		for _, p in members do
			Net.fire(p, "Radio", "radio.voss", "r.dawn.start." .. flavour)
		end
		push(new)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, run in runs do
				-- wipe: everyone downed, dead or gone
				local alive = false
				for _, p in run.players do
					local r = rootOf(p)
					local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
					if p.Parent and r and hum and hum.Health > 0 and not p:GetAttribute("Downed") then
						alive = true
					end
				end
				if not alive then
					finish(run, false)
				elseif os.clock() >= run.nextWave then
					spawnWave(run)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		for _, run in runs do
			local i = table.find(run.players, p)
			if i then
				table.remove(run.players, i)
			end
		end
	end)
end

return Dawn
