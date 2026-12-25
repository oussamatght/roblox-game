--!strict
-- Phase E67: the beacon of every frontier (Config/Frontiers.beacon). Whoever lights it calls the infected of that land:
-- the square has to be held against the waves, a champion walks with the last one. Holding it pays everybody who stood
-- there (in full once per player and land, saved in profile.story.frontiers), and the beam burns until the land rests.
-- First visit to a frontier pays a little too. All decisions are made here; clients only hold a prompt.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Frontiers)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local OpenGround = require(script.Parent.Parent.Lib.OpenGround)

local log = Logger.new("Frontier")
local FS = {}
FS.Deps = {
	"ZombieService",
	"EconomyService",
	"ProgressionService",
	"DataService",
	"WorldService",
}
FS.Seen = Signal.new() -- (player, siteId): first visit
FS.Held = Signal.new() -- (siteId, players)

type Stand = {
	def: any,
	at: Vector3, -- the beacon
	model: Model,
	state: string, -- "idle" | "fight" | "held"
	wave: number,
	nextWave: number,
	empty: number,
	mobs: { any },
	readyAt: number,
}
local zs, economy, progression, data: any
local stands: { [string]: Stand } = {}
local conns: { RBXScriptConnection } = {}
local running = false
local rng = Random.new()
local KINDS = { "Walker", "Walker", "Runner", "Walker", "Runner", "Crawler", "Bloater" }

function FS:Init(all)
	zs, economy, progression, data =
		all.ZombieService, all.EconomyService, all.ProgressionService, all.DataService
end

local function cfg(): any
	return Config.get("Frontiers")
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function defenders(s: Stand): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		local r = rootOf(p)
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if r and hum and hum.Health > 0 and (r.Position - s.at).Magnitude <= cfg().beacon.area then
			table.insert(out, p)
		end
	end
	return out
end

local function tell(list: { Player }, key: string, args: any?)
	for _, p in list do
		Net.fire(p, "Notify", key, args)
	end
end

-- the look of the beacon follows its state (replicated properties, no client code needed)
local function show(s: Stand)
	s.model:SetAttribute("State", s.state)
	local bowl = s.model:FindFirstChild("Bowl")
	if bowl then
		local on = s.state ~= "idle"
		local flame, glow = bowl:FindFirstChild("Flame"), bowl:FindFirstChild("Glow")
		if flame then
			(flame :: Fire).Enabled = on
		end
		if glow then
			(glow :: PointLight).Enabled = on
		end
	end
	local beam = s.model:FindFirstChild("Beam") :: BasePart?
	if beam then
		beam.Transparency = if s.state == "held" then 0.35 elseif s.state == "fight" then 0.75 else 1
	end
	local call = s.model:FindFirstChild("Call")
	local pp = call and call:FindFirstChildWhichIsA("ProximityPrompt")
	if pp then
		pp.Enabled = s.state == "idle"
	end
end

local function drop(s: Stand)
	for _, z in s.mobs do
		if z.state ~= "Dead" then
			zs.despawn(z)
		end
	end
	table.clear(s.mobs)
end

local function fireworks(at: Vector3)
	task.spawn(function()
		for _ = 1, 9 do
			local up = Vector3.new(rng:NextNumber(-45, 45), rng:NextNumber(35, 70), rng:NextNumber(-45, 45))
			Net.fireAll(
				"EcoFx",
				"burst",
				at + up,
				rng:NextNumber(9, 18),
				Color3.fromHSV(rng:NextNumber(), 0.75, 1)
			)
			task.wait(0.35)
		end
	end)
end

local function held(s: Stand, players: { Player })
	local c = cfg()
	s.state, s.readyAt = "held", os.clock() + c.beacon.rest
	drop(s)
	show(s)
	fireworks(s.at)
	for _, p in players do
		local prof = data.get(p)
		if not prof then
			continue
		end
		prof.story.frontiers = prof.story.frontiers or {}
		local mine = prof.story.frontiers
		local first = not mine[s.def.id]
		mine[s.def.id] = true
		local pay = Logic.pay(c, s.def.world, first)
		economy.add(p, "credits", pay.credits, "frontier")
		progression.addXp(p, pay.xp, "frontier")
		if pay.tokens > 0 then
			economy.add(p, "tokens", pay.tokens, "frontier")
		end
		local n = 0
		for _, site in c.sites do
			n += if mine[site.id] then 1 else 0
		end
		Net.fire(p, "Notify", "frontier.held", {
			name = "frontier." .. s.def.art,
			credits = pay.credits,
			n = n,
			total = #c.sites,
		})
		if first and n == #c.sites then
			economy.add(p, "credits", c.reward.every.credits, "frontier_all")
			economy.add(p, "tokens", c.reward.every.tokens, "frontier_all")
			Net.fire(p, "Notify", "frontier.all", { credits = c.reward.every.credits })
		end
		data.saveSoon(p)
	end
	FS.Held:Fire(s.def.id, players)
	log:info("%s held by %d", s.def.id, #players)
end

local function rise(s: Stand, n: number, last: boolean)
	local b = cfg().beacon
	local function put(kind: string, opts: any)
		local a, r = rng:NextNumber(0, 6.28), rng:NextNumber(b.ring[1], b.ring[2])
		local at = OpenGround.near(s.at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), 8)
		opts.world = s.def.world
		local z = zs.spawn(kind, at + Vector3.new(0, 1, 0), opts)
		if z then
			table.insert(s.mobs, z)
		end
	end
	for _ = 1, n do
		put(KINDS[rng:NextInteger(1, #KINDS)], {})
	end
	if last then
		put(b.champion.kind, { hpMult = b.champion.hpMult })
	end
end

-- a player holds the prompt of the beacon
function FS.light(player: Player, id: string): boolean
	local s, root = stands[id], rootOf(player)
	if not s or s.state ~= "idle" or not root or player:GetAttribute("Downed") then
		return false
	end
	if (root.Position - s.at).Magnitude > cfg().beacon.range + 6 then
		return false
	end
	local b = cfg().beacon
	s.state, s.wave, s.empty, s.nextWave = "fight", 0, 0, os.clock() + b.first
	show(s)
	tell(defenders(s), "frontier.lit", { name = "frontier." .. s.def.art, n = #b.waves })
	log:info("%s lit the beacon of %s", player.Name, id)
	return true
end

local function fight(s: Stand, now: number)
	local b = cfg().beacon
	local here = defenders(s)
	s.empty = if #here == 0 then s.empty + 1 else 0
	if s.empty >= b.leave then
		s.state = "idle"
		drop(s)
		show(s)
		log:info("%s left alone", s.def.id)
		return
	end
	local alive = 0
	for i = #s.mobs, 1, -1 do
		local z = s.mobs[i]
		if z.state == "Dead" or not z.model.Parent then
			table.remove(s.mobs, i)
		else
			alive += 1
		end
	end
	if s.wave >= #b.waves and alive == 0 then
		if #here > 0 then
			held(s, here)
		end
		return
	end
	if s.wave < #b.waves and now >= (if alive == 0 and s.wave > 0 then 0 else s.nextWave) then
		s.wave += 1
		s.nextWave = now + b.waveTime
		local n = math.min(Logic.wave(cfg(), s.wave, #here), math.max(0, b.alive - alive))
		rise(s, n, s.wave == #b.waves)
		tell(here, "frontier.wave", { n = s.wave, total = #b.waves })
	end
end

-- first visit
local function discover(s: Stand)
	for _, p in Players:GetPlayers() do
		local r = rootOf(p)
		local prof = r and data.get(p)
		if r and prof and Logic.siteAt(cfg(), r.Position.X, r.Position.Z) == s.def and r.Position.Y < 200 then
			prof.story.frontiers = prof.story.frontiers or {}
			local key = "seen:" .. s.def.id
			if not prof.story.frontiers[key] then
				prof.story.frontiers[key] = true
				local f = cfg().reward.found
				economy.add(p, "credits", f.credits, "frontier")
				progression.addXp(p, f.xp, "frontier")
				Net.fire(
					p,
					"Notify",
					"frontier.found",
					{ name = "frontier." .. s.def.art, credits = f.credits }
				)
				Net.fire(p, "Notify", "frontier." .. s.def.art .. ".d")
				FS.Seen:Fire(p, s.def.id)
			end
		end
	end
end

function FS.state(id: string): (string?, number?, number?)
	local s = stands[id]
	if not s then
		return nil
	end
	return s.state, s.wave, #s.mobs
end

function FS:Start()
	local world = Workspace:FindFirstChild("World")
	local folder = world and world:FindFirstChild("Frontiers")
	if not folder then
		log:warn("no frontiers in the world")
		return
	end
	local c = cfg()
	for _, def in c.sites do
		local f = folder:FindFirstChild(def.id)
		local m = f and f:FindFirstChild("FrontierBeacon") :: Model?
		local call = m and m.PrimaryPart
		if not m or not call then
			continue
		end
		local s: Stand = {
			def = def,
			at = Vector3.new(call.Position.X, 0, call.Position.Z),
			model = m,
			state = "idle",
			wave = 0,
			nextWave = 0,
			empty = 0,
			mobs = {},
			readyAt = 0,
		}
		stands[def.id] = s
		call:SetAttribute("LocKey", "frontier.beacon")
		call:SetAttribute("ActionKey", "frontier.beacon.do")
		local pp = Instance.new("ProximityPrompt")
		pp.ObjectText, pp.ActionText = "", ""
		pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight =
			c.beacon.hold, c.beacon.range, false
		pp.Parent = call
		CollectionService:AddTag(call, "Interactable")
		table.insert(
			conns,
			pp.Triggered:Connect(function(p: Player)
				FS.light(p, def.id)
			end)
		)
	end
	running = true
	task.spawn(function()
		while running do
			task.wait(1)
			local now = os.clock()
			for id, s in stands do
				local ok, err = pcall(function()
					discover(s)
					if s.state == "fight" then
						fight(s, now)
					elseif s.state == "held" and now >= s.readyAt then
						s.state = "idle"
						show(s)
					end
				end)
				if not ok then
					log:error("%s: %s", id, tostring(err))
				end
			end
		end
	end)
	log:info("%d frontiers", #c.sites)
end

function FS:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	for _, s in stands do
		drop(s)
	end
	table.clear(stands)
end

return FS
