--!strict
-- Phase E72: the survivors of the second lands (Config/Folk, Logic/Folk). Each player has their own story with each of
-- them: find a keepsake, make the land safer, carry a letter to a friend in another world. A keepsake lies in the land
-- for everybody who looks for it; whoever stands near when it is taken has found it too. Steps are written before
-- anything is paid, so no step pays twice.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Folk)
local Frontiers = require(Shared.Logic.Frontiers)
local Adventures = require(Shared.Logic.Adventures)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local OpenGround = require(script.Parent.Parent.Lib.OpenGround)
local Factory = require(ServerStorage.ModelFactory.Folk)

local log = Logger.new("Folk")
local FS = {}
FS.Deps = {
	"DataService",
	"EconomyService",
	"ProgressionService",
	"InventoryService",
	"ZombieService",
	"WorldService",
}
FS.Changed = Signal.new() -- (player, world, step)

type Thing = { model: Model, at: Vector3, guarded: boolean }
local data, economy, progression, inv, zs: any
local callAt: { [number]: Vector3 } = {}
local things: { [number]: Thing } = {}
local readyAt: { [number]: number } = {}
local lastSpot: { [number]: number } = {}
local gifts: { [Player]: { [number]: number } } = {}
local conns: { any } = {}
local running = false
local rng = Random.new()

function FS:Init(all)
	data, economy, progression = all.DataService, all.EconomyService, all.ProgressionService
	inv, zs = all.InventoryService, all.ZombieService
end

local function cfg(): any
	return Config.get("Folk")
end

local function siteOf(world: number): any
	return Frontiers.ofWorld(Config.get("Frontiers"), world)
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function push(p: Player)
	local prof = data.get(p)
	if not prof then
		return
	end
	local spots = {}
	for w, t in things do
		spots[Logic.key(w)] = t.at
	end
	Net.fire(p, "FolkState", prof.story.folk or {}, spots)
end

local function set(p: Player, world: number, step: string)
	local story = data.get(p).story
	story.folk = story.folk or {}
	story.folk[Logic.key(world)] = { s = step, h = 0 }
	push(p)
	FS.Changed:Fire(p, world, step)
end

local function pay(p: Player, what: string, world: number, tell: boolean): number
	local r = Logic.pay(cfg(), what, world)
	economy.add(p, "credits", r.credits, "folk")
	progression.addXp(p, r.xp, "folk")
	if r.tokens > 0 then
		economy.add(p, "tokens", r.tokens, "folk")
	end
	if tell then
		Net.fire(p, "Notify", "folk.paid", { name = "folk." .. cfg().people[world].id, credits = r.credits })
	end
	data.saveSoon(p)
	return r.credits
end

-- world = who speaks; args: names are given as text keys
local function say(p: Player, world: number, key: string, args: any?)
	Net.fire(p, "FolkSay", world, key, args)
end

function FS.keepsake(world: number): Vector3?
	return things[world] and things[world].at
end

local function hide(world: number, rest: number)
	local t = things[world]
	if t then
		things[world] = nil
		t.model:Destroy()
	end
	readyAt[world] = os.clock() + rest
end

local function take(p: Player, world: number): boolean
	local t, root, c = things[world], rootOf(p), cfg().keepsake
	local prof = data.get(p)
	if
		not t
		or not root
		or not prof
		or p:GetAttribute("Downed")
		or Logic.step(prof.story, world) ~= "lost"
		or (root.Position - t.at).Magnitude > c.range + 8
	then
		return false
	end
	local at = t.at
	hide(world, c.again)
	for _, q in Players:GetPlayers() do
		local r, other = rootOf(q), data.get(q)
		if
			r
			and other
			and Logic.step(other.story, world) == "lost"
			and (q == p or (r.Position - at).Magnitude <= c.share)
		then
			set(q, world, "found")
		end
	end
	Net.fireAll("EcoFx", "burst", at + Vector3.new(0, 3, 0), 8, Color3.fromRGB(255, 220, 120))
	return true
end

local function lay(world: number)
	local site, c = siteOf(world), cfg().keepsake
	local spots = Adventures.treasureSpots(
		Config.get("Adventures").treasure,
		Config.get("Frontiers"),
		world,
		Config.get("Ruins").radius
	)
	local i = rng:NextInteger(1, #spots)
	if i == lastSpot[world] then
		i = i % #spots + 1
	end
	lastSpot[world] = i
	local x, z = Frontiers.toWorld(site, spots[i].X, spots[i].Y)
	local at = OpenGround.near(Vector3.new(x, 0, z), 6)
	local m = Factory.keepsake(
		cfg().people[world].id,
		c.size,
		Color3.fromRGB(site.light[1], site.light[2], site.light[3])
	)
	m:PivotTo(CFrame.new(at))
	m.Parent = Workspace:FindFirstChild("World") or Workspace
	local call = m:FindFirstChild("Call") :: BasePart
	call:SetAttribute("LocKey", "folk." .. cfg().people[world].id .. ".item")
	call:SetAttribute("ActionKey", "folk.take")
	local pp = Instance.new("ProximityPrompt")
	pp.ObjectText, pp.ActionText = "", ""
	pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = c.hold, c.range, false
	pp.Parent = call
	CollectionService:AddTag(call, "Interactable")
	pp.Triggered:Connect(function(p: Player)
		take(p, world)
	end)
	things[world] = { model = m, at = at, guarded = false }
end

-- a friend's letter, their own story, or a gift
function FS.talk(p: Player, world: number): boolean
	local prof, root, c = data.get(p), rootOf(p), cfg()
	local who = c.people[world]
	if not prof or not root or not who or not callAt[world] or p:GetAttribute("Downed") then
		return false
	end
	if (root.Position - callAt[world]).Magnitude > c.talk + 8 then
		return false
	end
	local story = prof.story
	local sender = Logic.from(c, world)
	if Logic.step(story, sender) == "letter" then
		set(p, sender, "friend")
		local credits = pay(p, "letter", sender, false)
		say(p, world, "folk." .. c.people[sender].id .. ".reads")
		local n = Logic.friends(c, story)
		Net.fire(
			p,
			"Notify",
			"folk.newfriend",
			{ name = "folk." .. c.people[sender].id, n = n, credits = credits }
		)
		if n == #c.people then
			economy.add(p, "credits", c.reward.every.credits, "folk_all")
			economy.add(p, "tokens", c.reward.every.tokens, "folk_all")
			Net.fire(p, "Notify", "folk.all", { credits = c.reward.every.credits })
		end
		return true
	end
	local step = Logic.step(story, world)
	local nextStep = Logic.talk(step)
	local to = Logic.to(c, world)
	if nextStep then
		set(p, world, nextStep)
	end
	if step == "new" then
		say(p, world, "folk." .. who.id .. ".ask")
	elseif step == "lost" then
		say(p, world, "folk.still")
	elseif step == "found" then
		pay(p, "found", world, true)
		say(p, world, "folk.hunt", { n = Logic.hunt(c, world) })
	elseif step == "hunt" then
		say(p, world, "folk.hunting", { n = Logic.hunt(c, world) - (story.folk[Logic.key(world)].h or 0) })
	elseif step == "hunted" then
		pay(p, "hunted", world, true)
		say(p, world, "folk.letter", { name = "folk." .. c.people[to].id, world = to })
	elseif step == "letter" then
		say(p, world, "folk.carry", { name = "folk." .. c.people[to].id, world = to })
	else
		local mine = gifts[p] or {}
		gifts[p] = mine
		if os.clock() - (mine[world] or -1e6) < c.gift.rest then
			say(p, world, "folk.rest")
		else
			mine[world] = os.clock()
			for id, n in c.gift.items do
				inv.addItem(p, id, n)
			end
			say(p, world, "folk.friend")
		end
	end
	return true
end

local function killed(z: any, info: any)
	local p = info and info.player
	if typeof(p) ~= "Instance" or not p:IsA("Player") or not z.root then
		return
	end
	local site = Frontiers.siteAt(Config.get("Frontiers"), z.root.Position.X, z.root.Position.Z)
	local prof = site and data.get(p)
	if not site or not prof or Logic.step(prof.story, site.world) ~= "hunt" then
		return
	end
	local e = prof.story.folk[Logic.key(site.world)]
	e.h = (e.h or 0) + 1
	if e.h >= Logic.hunt(cfg(), site.world) then
		set(p, site.world, "hunted")
	else
		push(p)
	end
end

-- a keepsake lies in a land as long as somebody there looks for it
local function tick()
	local wanted: { [number]: boolean } = {}
	for _, p in Players:GetPlayers() do
		local r, prof = rootOf(p), data.get(p)
		local site = r and Frontiers.siteAt(Config.get("Frontiers"), r.Position.X, r.Position.Z)
		if r and prof and site and Logic.step(prof.story, site.world) == "lost" then
			local w = site.world
			wanted[w] = true
			local t = things[w]
			if not t and os.clock() >= (readyAt[w] or 0) then
				lay(w)
				for _, q in Players:GetPlayers() do
					push(q)
				end
			elseif t and not t.guarded and (r.Position - t.at).Magnitude < 90 then
				t.guarded = true
				local c = cfg().keepsake
				for i = 1, c.guards do
					local a = i / c.guards * 6.28
					local d = rng:NextNumber(c.ring[1], c.ring[2])
					local spot = OpenGround.near(t.at + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d), 6)
					zs.spawn("Walker", spot + Vector3.new(0, 1, 0), { world = w })
				end
			end
		end
	end
	for w in table.clone(things) do
		if not wanted[w] then
			hide(w, 0)
		end
	end
end

-- TEST: jump to a step
function FS.test(p: Player, world: number, step: string): boolean
	if not data.get(p) or not cfg().people[world] or not table.find(Logic.STEPS, step) then
		return false
	end
	set(p, world, step)
	return true
end

function FS:Start()
	local world = Workspace:FindFirstChild("World")
	local folder = world and world:FindFirstChild("Frontiers")
	if not folder then
		return
	end
	local c = cfg()
	for w, who in c.people do
		-- built with the land (WorldChunks/Frontiers), so that the hills keep clear of it
		local home = folder:FindFirstChild(siteOf(w).id)
		local camp = home and home:FindFirstChild("SurvivorCamp")
		local m = camp and camp:FindFirstChild("Survivor")
		if not m then
			log:warn("no camp in world %d", w)
			continue
		end
		callAt[w] = (m:FindFirstChild("Root") :: BasePart).Position + Vector3.new(0, 2.5, 0)
		local call = m:FindFirstChild("Call") :: BasePart
		call:SetAttribute("LocKey", "folk." .. who.id)
		call:SetAttribute("ActionKey", "folk.talk")
		local pp = Instance.new("ProximityPrompt")
		pp.ObjectText, pp.ActionText = "", ""
		pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = 0.15, c.talk, false
		pp.Parent = call
		CollectionService:AddTag(call, "Interactable")
		table.insert(
			conns,
			pp.Triggered:Connect(function(p: Player)
				FS.talk(p, w)
			end)
		)
	end
	table.insert(conns, zs.Died:Connect(killed))
	table.insert(conns, data.Loaded:Connect(push))
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			gifts[p] = nil
		end)
	)
	running = true
	task.spawn(function()
		while running do
			task.wait(1)
			local ok, err = pcall(tick)
			if not ok then
				log:error("%s", tostring(err))
			end
		end
	end)
	log:info("%d survivors", #c.people)
end

function FS:Destroy()
	running = false
	for _, k in conns do
		k:Disconnect()
	end
	table.clear(conns)
	for w in table.clone(things) do
		hide(w, 0)
	end
end

return FS
