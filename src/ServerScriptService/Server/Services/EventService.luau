--!strict
-- World Event Director: picks a weighted random event every eventMinGap..eventMaxGap seconds near active players,
-- runs it, and rewards everyone who took part (was within the event radius when it ended).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Events")
local Events = {}
Events.Deps = {
	"ZombieService",
	"ZoneService",
	"DayNightService",
	"EconomyService",
	"ProgressionService",
	"LootService",
	"VitalsService",
	"WeatherService",
}
Events.Started = Signal.new() -- (id, pos)
Events.Ended = Signal.new() -- (id, participants)

local zs, zones, daynight, economy, progression, vitals, weather, loot: any
local current: {
	id: string,
	def: any,
	pos: Vector3,
	endsAt: number,
	cleanup: { () -> () },
	participants: { [Player]: boolean },
}? =
	nil
local cooldowns: { [string]: number } = {}
local rng = Random.new()

function Events:Init(all)
	zs, zones, daynight, economy, progression =
		all.ZombieService, all.ZoneService, all.DayNightService, all.EconomyService, all.ProgressionService
	vitals, weather, loot = all.VitalsService, all.WeatherService, all.LootService
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- A spot near a random player who is outside the safe zone.
local function anchor(): Vector3?
	local candidates = {}
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if root and not zones.playerInSafeZone(p) then
			table.insert(candidates, root.Position)
		end
	end
	if #candidates == 0 then
		return nil
	end
	local base = candidates[rng:NextInteger(1, #candidates)]
	local a = rng:NextNumber(0, math.pi * 2)
	local pos = base + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(60, 110)
	local hit = Workspace:Raycast(pos + Vector3.new(0, 80, 0), Vector3.new(0, -200, 0))
	return hit and hit.Position or pos
end

local function horde(pos: Vector3, n: number, roster: { string })
	for i = 1, n do
		local a = rng:NextNumber(0, math.pi * 2)
		local z = zs.spawn(
			roster[rng:NextInteger(1, #roster)],
			pos + Vector3.new(math.cos(a) * rng:NextNumber(10, 40), 3, math.sin(a) * rng:NextNumber(10, 40))
		)
		if z then
			z.noisePos, z.noiseT = pos, os.clock()
		end
		if i % 4 == 0 then
			task.wait(0.2)
		end
	end
end

local function marker(pos: Vector3, color: Color3): BasePart
	local m = Instance.new("Part")
	m.Name = "EventMarker"
	m.Anchored, m.CanCollide, m.CanQuery, m.CanTouch = true, false, false, false
	m.Size = Vector3.new(1.2, 120, 1.2)
	m.Material, m.Color, m.Transparency = Enum.Material.Neon, color, 0.4
	m.CFrame = CFrame.new(pos + Vector3.new(0, 60, 0))
	m.Parent = Workspace
	return m
end

-- Event behaviours: return cleanup.
local run: { [string]: (Vector3, any) -> () -> () } = {}

run.Horde = function(pos)
	task.spawn(horde, pos, 16, { "Walker", "Walker", "Runner", "Crawler", "Brute" })
	local m = marker(pos, Color3.fromRGB(190, 40, 40))
	return function()
		m:Destroy()
	end
end

run.NightOutbreak = function(pos)
	task.spawn(horde, pos, 20, { "Runner", "Stalker", "Walker", "Leaper" })
	local m = marker(pos, Color3.fromRGB(120, 20, 160))
	return function()
		m:Destroy()
	end
end

run.SupplyDrop = function(pos)
	local crate = Instance.new("Part")
	crate.Name = "SupplyDrop"
	crate.Size = Vector3.new(5, 4, 5)
	crate.Color, crate.Material = Color3.fromRGB(70, 82, 50), Enum.Material.Metal
	crate.Anchored = true
	crate.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0))
	crate:SetAttribute("LootTable", "supplyDrop")
	crate:SetAttribute("LocKey", "ev.supply")
	local pp = Instance.new("ProximityPrompt")
	pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = 1, 10, false
	pp.Parent = crate
	crate:SetAttribute("Rich", true)
	crate.Parent = Workspace
	pp.Triggered:Connect(function(player)
		loot.open(player, crate)
	end)
	local m = marker(pos, Color3.fromRGB(80, 200, 120))
	-- the drop is contested: a small group of infected converges on it
	task.spawn(horde, pos, 8, { "Walker", "Runner" })
	return function()
		m:Destroy()
		crate:Destroy()
	end
end

run.SurvivorDistress = function(pos)
	-- half the time the "survivor" is a Mimic
	local m = marker(pos, Color3.fromRGB(235, 160, 30))
	if rng:NextNumber() < 0.5 then
		zs.spawn("Mimic", pos + Vector3.new(0, 3, 0))
	end
	task.spawn(horde, pos, 8, { "Walker", "Runner", "Crawler" })
	return function()
		m:Destroy()
	end
end

run.ConvoyAttack = function(pos)
	local wrecks = {}
	for i = 1, 3 do
		local w = Instance.new("Part")
		w.Size = Vector3.new(7, 5, 14)
		w.Anchored = true
		w.Color, w.Material = Color3.fromRGB(70, 74, 52), Enum.Material.Metal
		w.CFrame = CFrame.new(pos + Vector3.new(i * 16 - 32, 2.5, 0))
		w.Parent = Workspace
		table.insert(wrecks, w)
	end
	task.spawn(horde, pos, 14, { "Walker", "Runner", "Armored", "Brute" })
	return function()
		for _, w in wrecks do
			w:Destroy()
		end
	end
end

run.ResearchAlert = function(pos)
	task.spawn(horde, pos, 10, { "Toxic", "Spitter", "Bloater", "Walker" })
	local m = marker(pos, Color3.fromRGB(120, 200, 60))
	return function()
		m:Destroy()
	end
end

run.RadioInterference = function()
	for _, p in Players:GetPlayers() do
		p:SetAttribute("CompassJammed", true)
	end
	return function()
		for _, p in Players:GetPlayers() do
			p:SetAttribute("CompassJammed", nil)
		end
	end
end

run.ToxicFog = function(_, def)
	local previous = weather.get()
	weather.set("ToxicFog")
	local alive = true
	task.spawn(function()
		while alive do
			task.wait(2)
			for _, p in Players:GetPlayers() do
				if not zones.playerInSafeZone(p) and not p:GetAttribute("Indoors") then
					vitals.damage(p, 3, nil, "toxic")
				end
			end
		end
	end)
	return function()
		alive = false
		weather.set(previous)
	end
end

run.Blackout = function()
	local before = Lighting.Brightness
	Lighting.Brightness = math.max(0, before * 0.3)
	for _, l in Workspace:GetDescendants() do
		if l:IsA("PointLight") or l:IsA("SpotLight") then
			l:SetAttribute("BlackoutWas", l.Enabled)
			l.Enabled = false
		end
	end
	return function()
		Lighting.Brightness = before
		for _, l in Workspace:GetDescendants() do
			if (l:IsA("PointLight") or l:IsA("SpotLight")) and l:GetAttribute("BlackoutWas") ~= nil then
				l.Enabled = l:GetAttribute("BlackoutWas")
				l:SetAttribute("BlackoutWas", nil)
			end
		end
	end
end

run.BossRoaming = function(pos)
	-- a roaming Juggernaut (the scripted boss fights live in BossService)
	zs.spawn("Juggernaut", pos + Vector3.new(0, 4, 0))
	task.spawn(horde, pos, 8, { "Walker", "Runner" })
	local m = marker(pos, Color3.fromRGB(190, 40, 40))
	return function()
		m:Destroy()
	end
end

run.DamBreach = function(pos)
	task.spawn(horde, pos, 26, { "Walker", "Runner", "Brute", "Armored", "Toxic", "Leaper" })
	local m = marker(pos, Color3.fromRGB(60, 120, 220))
	return function()
		m:Destroy()
	end
end

local function finish()
	local ev = current
	if not ev then
		return
	end
	current = nil
	for _, c in ev.cleanup do
		pcall(c)
	end
	local list = {}
	for p in ev.participants do
		if p.Parent then
			table.insert(list, p)
			if ev.def.reward.credits > 0 then
				economy.add(p, "credits", ev.def.reward.credits, "event:" .. ev.id)
			end
			progression.addXp(p, ev.def.reward.xp, "event")
			if not p:GetAttribute("Chapter") then -- H2: nothing from the worlds outside while a story is played
				Net.fire(p, "Notify", "ev.ended", { credits = ev.def.reward.credits })
			end
		end
	end
	Net.fireAll("EventState", nil)
	cooldowns[ev.id] = os.clock() + ev.def.cooldown
	log:info("event ended", ev.id, #list)
	Events.Ended:Fire(ev.id, list)
end

function Events.trigger(id: string): boolean
	local def = Config.get("Events")[id]
	if not def or current or not run[id] then
		return false
	end
	local pos = anchor()
	if not pos then
		return false
	end
	local ev =
		{ id = id, def = def, pos = pos, endsAt = os.clock() + def.duration, cleanup = {}, participants = {} }
	current = ev
	table.insert(ev.cleanup, run[id](pos, def))
	Net.fireAll("EventState", {
		id = id,
		nameKey = def.nameKey,
		pos = def.radius and pos or nil,
		endsAt = Workspace:GetServerTimeNow() + def.duration,
	})
	Events.Started:Fire(id, pos)
	return true
end

local function pick(): string?
	local night = daynight.isNight()
	local total, pool = 0, {}
	for id, def in Config.get("Events") do
		if (not def.nightOnly or night) and not def.postGame and (cooldowns[id] or 0) < os.clock() then
			total += def.weight
			table.insert(pool, { id = id, w = def.weight })
		end
	end
	if total <= 0 then
		return nil
	end
	local r = rng:NextNumber(0, total)
	for _, e in pool do
		r -= e.w
		if r <= 0 then
			return e.id
		end
	end
	return pool[#pool].id
end

function Events.current(): any
	return current
end

function Events:Start()
	local balance = Config.get("Balance")
	task.spawn(function()
		local nextAt = os.clock() + balance.eventMinGap
		while true do
			task.wait(1)
			local ev = current
			if ev then
				-- participants: anyone inside the radius at any point (global events: anyone outside the fort)
				for _, p in Players:GetPlayers() do
					local root = rootOf(p)
					if
						root
						and (
							(ev.def.radius and (root.Position - ev.pos).Magnitude <= ev.def.radius * 1.5)
							or (not ev.def.radius and not zones.playerInSafeZone(p))
						)
					then
						ev.participants[p] = true
					end
				end
				if os.clock() >= ev.endsAt then
					finish()
					nextAt = os.clock() + rng:NextNumber(balance.eventMinGap, balance.eventMaxGap)
				end
			elseif os.clock() >= nextAt then
				local id = pick()
				if not id or not Events.trigger(id) then
					nextAt = os.clock() + 30
				end
			end
		end
	end)
end

return Events
