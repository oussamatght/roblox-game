--!strict
-- Phase E59: the infected that kills you is remembered (Config/Nemesis). It gets a name, comes back stronger, resists
-- what you hurt it with last time, and each time it wins it grows. Killing it pays well and ends the story.
-- One per player, saved in the profile (story.nemesis). Server only; the client draws its name and announces it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Nemesis)
local LootLogic = require(Shared.Logic.Loot)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)
local OpenGround = require(script.Parent.Parent.Lib.OpenGround)

local log = Logger.new("Nemesis")
local NS = {}
NS.Deps = {
	"ZombieService",
	"CombatService",
	"VitalsService",
	"DeathService",
	"DataService",
	"EconomyService",
	"ProgressionService",
	"LootService",
	"ZoneService",
}

type Hunt = {
	z: any?, -- its body, while it is in the world
	at: number, -- when it comes
	lostSince: number?,
	tally: { [string]: number }, -- damage it took, by kind
	hitBy: any?, -- the infected that struck this player last
	hitT: number,
}
local zs, combat, vitals, death, data, economy, progression, loot, zones: any
local hunts: { [Player]: Hunt } = {}
local conns: { any } = {}
local rng = Random.new()
local running = false

function NS:Init(all)
	zs, combat, vitals, death = all.ZombieService, all.CombatService, all.VitalsService, all.DeathService
	data, economy, progression = all.DataService, all.EconomyService, all.ProgressionService
	loot, zones = all.LootService, all.ZoneService
end

local function cfg(): any
	return Config.get("Nemesis")
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function huntOf(p: Player): Hunt
	local h = hunts[p]
	if not h then
		h = { z = nil, at = math.huge, lostSince = nil, tally = {}, hitBy = nil, hitT = 0 }
		hunts[p] = h
	end
	return h
end

local function record(p: Player): Logic.Record?
	local prof = data.get(p)
	return prof and prof.story.nemesis
end

local function soon(range: { number }): number
	return os.clock() + rng:NextNumber(range[1], range[2])
end

-- where it can find you: on the surface, awake, not in the Fort and not in a horror place
local function reachable(p: Player): BasePart?
	local root = rootOf(p)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if
		not root
		or not hum
		or hum.Health <= 0
		or p:GetAttribute("Downed")
		or p:GetAttribute("HorrorSite")
		or p:GetAttribute("Chapter")
	then
		return nil
	end
	if root.Position.Y < -40 or zones.playerInSafeZone(p) then
		return nil
	end
	return root
end

local function appear(p: Player, root: BasePart): boolean
	local rec = record(p)
	local h = huntOf(p)
	if not rec then
		return false
	end
	local c = cfg()
	-- behind the player, give or take
	local look = root.CFrame.LookVector
	local a = math.atan2(-look.Z, -look.X) + rng:NextNumber(-1, 1)
	local d = rng:NextNumber(c.ring[1], c.ring[2])
	local at = OpenGround.near(root.Position + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d), 8)
	if zones.isSafe(at) or (at - root.Position).Magnitude > c.lost.distance then
		return false
	end
	local z = zs.spawn(rec.type, at, {
		exact = true,
		hpMult = Logic.factor(c.rank.hp, rec.rank),
		sizeMult = Logic.factor(c.rank.size, rec.rank),
	})
	if not z then
		return false
	end
	h.z, h.lostSince, h.tally = z, nil, {}
	z.extra.nemesis = p
	z.extra.speedMult = Logic.factor(c.rank.speed, rec.rank)
	z.extra.damageMult = Logic.factor(c.rank.damage, rec.rank)
	z.extra.braced = rec.trait == "legs"
	z.extra.resist = function(amount: number, info: any): number
		return Logic.resist(c, rec.trait, info, amount)
	end
	z.model:SetAttribute("NemesisTrait", rec.trait)
	z.model:SetAttribute("NemesisRank", rec.rank)
	z.model:SetAttribute("NemesisOwner", p.UserId)
	z.model:SetAttribute("Nemesis", rec.name)
	Net.fire(p, "Nemesis", "found", rec.name, rec.rank, rec.trait)
	log:info("%s: %s (rank %d, %s) is here", p.Name, rec.type, rec.rank, rec.trait)
	return true
end

-- it lost you: next time it knows what hurt it
local function withdraw(p: Player, quiet: boolean?)
	local h = hunts[p]
	local z = h and h.z
	if not h or not z then
		return
	end
	h.z = nil
	h.at = soon(cfg().returns.again)
	if z.state ~= "Dead" then
		zs.despawn(z)
	end
	local rec = record(p)
	if rec then
		rec.trait = Logic.learn(h.tally, rec.trait)
		if not quiet then
			Net.fire(p, "Nemesis", "gone", rec.name, rec.rank, rec.trait)
		end
	end
end

local function onDeath(p: Player)
	local h = huntOf(p)
	local prof = data.get(p)
	local z = h.hitBy
	if not prof or not z or z.state == "Dead" or os.clock() - h.hitT > cfg().memory then
		return
	end
	h.hitBy = nil
	local rec = prof.story.nemesis
	if rec and h.z == z then
		-- it did it again
		rec.rank = math.min(rec.rank + 1, cfg().rank.max)
		rec.trait = Logic.learn(h.tally, rec.trait)
		h.z = nil
		h.at = soon(cfg().returns.first)
		Net.fire(p, "Nemesis", "again", rec.name, rec.rank, rec.trait)
		task.delay(4, function()
			if z.state ~= "Dead" then
				zs.despawn(z)
			end
		end)
		return
	end
	if rec or z.extra.nemesis or z.extra.trial or not cfg().tiers[z.cfg.tier] then
		return -- one enemy at a time; a trial fighter or somebody else's enemy stays what it is
	end
	local fresh: Logic.Record =
		{ type = z.type, name = rng:NextInteger(1, cfg().names), rank = 1, trait = "" }
	prof.story.nemesis = fresh
	h.at = soon(cfg().returns.first)
	Net.fire(p, "Nemesis", "born", fresh.name, 1, "")
	log:info("%s has an enemy now: %s", p.Name, z.type)
end

local function slain(p: Player, z: any)
	local h, prof = hunts[p], data.get(p)
	if not h or not prof or h.z ~= z then
		return
	end
	local rec = prof.story.nemesis
	h.z, h.at = nil, math.huge
	prof.story.nemesis = nil
	if not rec then
		return
	end
	prof.story.nemesisKills = (prof.story.nemesisKills or 0) + 1
	local r = cfg().reward
	local credits = Logic.factor(r.credits, rec.rank)
	local xp = Logic.factor(r.xp, rec.rank)
	economy.add(p, "credits", credits, "nemesis")
	progression.addXp(p, xp, "nemesis")
	local drops = LootLogic.roll(Config.get("LootTables").base, nil, r.loot, function()
		return rng:NextNumber()
	end)
	for _, d in drops do
		loot.give(p, d)
	end
	Net.fire(p, "Nemesis", "slain", rec.name, rec.rank, rec.trait, credits)
	-- friends who stood by
	for _, o in Players:GetPlayers() do
		local root = rootOf(o)
		if o ~= p and root and (root.Position - z.root.Position).Magnitude <= r.range then
			economy.add(o, "credits", math.floor(credits * r.share), "nemesis")
			progression.addXp(o, math.floor(xp * r.share), "nemesis")
		end
	end
end

local function step()
	local now = os.clock()
	local c = cfg()
	for _, p in Players:GetPlayers() do
		local h = hunts[p]
		if not h then
			continue
		end
		local z = h.z
		local root = reachable(p)
		if z then
			if z.state == "Dead" or not z.root.Parent then
				if h.z == z and not z.model.Parent then
					h.z, h.at = nil, soon(c.returns.again) -- fell out of the world
				end
			elseif root and (root.Position - z.root.Position).Magnitude < c.lost.distance then
				h.lostSince = nil
				-- it always knows where you are
				if z.state ~= "Attack" and z.state ~= "Chase" then
					z.noisePos, z.noiseT = root.Position, now
				end
			else
				h.lostSince = h.lostSince or now
				if now - (h.lostSince :: number) >= c.lost.seconds then
					withdraw(p)
				end
			end
		elseif now >= h.at and root and not p:GetAttribute("UIOpen") then
			if not appear(p, root) then
				h.at = now + 10
			end
		end
	end
end

-- TEST: an enemy right now (makes one when there is none); trait = what it has learned already
function NS.summon(p: Player, trait: string?): string
	local prof = data.get(p)
	local root = reachable(p)
	if not prof or not root then
		return "not here"
	end
	withdraw(p, true)
	local c = cfg()
	local rec = prof.story.nemesis
		or { type = "Walker", name = rng:NextInteger(1, c.names), rank = 1, trait = "" }
	if trait and c.traits[trait] then
		rec.trait = trait
	end
	prof.story.nemesis = rec
	return if appear(p, root) then "ok" else "no room"
end

local function join(p: Player)
	local h = huntOf(p)
	local prof = data.get(p)
	if prof and prof.story.nemesis then
		prof.story.nemesis = Logic.clean(cfg(), Config.get("Zombies"), prof.story.nemesis)
		if prof.story.nemesis then
			h.at = soon(cfg().returns.join)
		end
	end
end

function NS:Start()
	table.insert(conns, data.Loaded:Connect(join))
	table.insert(
		conns,
		vitals.Damaged:Connect(function(p: Player, _amount: number, from: Vector3?, cause: string)
			if cause ~= "zombie" or not from then
				return
			end
			local best, bestD = nil, 8
			for _, z in zs.all() do
				local d = (z.root.Position - from).Magnitude
				if z.state ~= "Dead" and d < bestD then
					best, bestD = z, d
				end
			end
			if best then
				local h = huntOf(p)
				h.hitBy, h.hitT = best, os.clock()
			end
		end)
	)
	table.insert(conns, death.Died:Connect(onDeath))
	table.insert(
		conns,
		combat.Damaged:Connect(function(e: any, amount: number, info: any)
			local id = e.model:GetAttribute("NemesisOwner")
			local p = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
			local h = p and hunts[p]
			if h and h.z and h.z.entity == e then
				local k = Logic.kind(info)
				h.tally[k] = (h.tally[k] or 0) + amount
			end
		end)
	)
	table.insert(
		conns,
		zs.Died:Connect(function(z: any)
			if z.extra.nemesis then
				slain(z.extra.nemesis, z)
			end
		end)
	)
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			withdraw(p, true)
			hunts[p] = nil
		end)
	)
	running = true
	task.spawn(function()
		while running do
			task.wait(cfg().tick)
			local ok, err = pcall(step)
			if not ok then
				log:error("step: %s", tostring(err))
			end
		end
	end)
	log:info("the dead have a memory")
end

function NS:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	for p in hunts do
		withdraw(p, true)
	end
end

return NS
