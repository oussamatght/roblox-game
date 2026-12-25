--!strict
-- Phase E68: buried treasure (Config/Adventures.treasure). The board at the square of a frontier shows an old map: read
-- it and you hunt. The clue says how far and which way from the giant; the closer you come, the hotter it gets (player
-- attribute TreasureHeat). The cross shows itself when a hunter is near; digging wakes the guards and pays every hunter
-- standing at the hole, in full the first time (profile.story.treasures).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Adventures)
local Frontiers = require(Shared.Logic.Frontiers)
local MapData = require(Shared.Logic.MapData)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local OpenGround = require(script.Parent.Parent.Lib.OpenGround)
local Factory = require(ServerStorage.ModelFactory.Adventures)

local log = Logger.new("Treasure")
local TS = {}
TS.Deps = { "ZombieService", "EconomyService", "ProgressionService", "DataService", "WorldService" }
TS.Found = Signal.new() -- (siteId, players)

type Hunt = {
	site: any,
	at: Vector3?, -- nil = nothing hidden right now
	hunters: { [Player]: boolean },
	cross: Model?,
	startedAt: number,
	readyAt: number,
	last: number, -- the spot used before
}
local zs, economy, progression, data: any
local hunts: { [string]: Hunt } = {}
local conns: { RBXScriptConnection } = {}
local running = false
local rng = Random.new()

function TS:Init(all)
	zs, economy, progression, data =
		all.ZombieService, all.EconomyService, all.ProgressionService, all.DataService
end

local function cfg(): any
	return Config.get("Adventures").treasure
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function prompt(m: Model, key: string, action: string, hold: number, range: number, fn: (Player) -> ())
	local call = m:FindFirstChild("Call") :: BasePart
	call:SetAttribute("LocKey", key)
	call:SetAttribute("ActionKey", action)
	local pp = Instance.new("ProximityPrompt")
	pp.ObjectText, pp.ActionText = "", ""
	pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = hold, range, false
	pp.Parent = call
	CollectionService:AddTag(call, "Interactable")
	return pp.Triggered:Connect(fn)
end

local function clue(p: Player, h: Hunt)
	local at = h.at :: Vector3
	local cx, cz = h.site.center[1], h.site.center[2]
	Net.fire(p, "Notify", "adv.treasure.clue", {
		name = "frontier." .. h.site.art,
		n = math.floor(flat(at, Vector3.new(cx, 0, cz)) / 5 + 0.5) * 5,
		dir = MapData.dirKey(cx, cz, at.X, at.Z),
	})
end

local function stop(h: Hunt, rest: number)
	for p in h.hunters do
		p:SetAttribute("TreasureHeat", nil)
	end
	table.clear(h.hunters)
	if h.cross then
		h.cross:Destroy()
		h.cross = nil
	end
	h.at, h.readyAt = nil, os.clock() + rest
end

-- a player reads the map
function TS.read(p: Player, id: string): boolean
	local h, root, c = hunts[id], rootOf(p), cfg()
	if not h or not root then
		return false
	end
	if flat(root.Position, TS.boardAt(h.site)) > c.range + 8 then
		return false
	end
	if not h.at then
		if os.clock() < h.readyAt then
			Net.fire(p, "Notify", "adv.treasure.none")
			return false
		end
		local fr = Config.get("Frontiers")
		local spots = Logic.treasureSpots(c, fr, h.site.world, Config.get("Ruins").radius)
		local i = rng:NextInteger(1, #spots)
		if i == h.last then
			i = i % #spots + 1
		end
		h.last = i
		local x, z = Frontiers.toWorld(h.site, spots[i].X, spots[i].Y)
		local hit = Workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -100, 0))
		h.at = Vector3.new(x, hit and hit.Position.Y or 0, z)
		h.startedAt = os.clock()
	end
	h.hunters[p] = true
	clue(p, h)
	return true
end

function TS.boardAt(site: any): Vector3
	local b = cfg().board
	local x, z = Frontiers.toWorld(site, b[1], b[2])
	return Vector3.new(x, 0, z)
end

-- a hunter digs
function TS.dig(p: Player, id: string): boolean
	local h, root, c = hunts[id], rootOf(p), cfg()
	if not h or not h.at or not root or not h.hunters[p] or p:GetAttribute("Downed") then
		if h and h.at and not h.hunters[p] then
			Net.fire(p, "Notify", "adv.treasure.read")
		end
		return false
	end
	local at = h.at
	if flat(root.Position, at) > c.range + 5 then
		return false
	end
	local paid = {}
	for q in h.hunters do
		local r = rootOf(q)
		local prof = r and data.get(q)
		if r and prof and flat(r.Position, at) <= c.share then
			prof.story.treasures = prof.story.treasures or {}
			local n = prof.story.treasures[id] or 0
			prof.story.treasures[id] = n + 1
			local pay = Logic.treasurePay(c, h.site.world, n == 0)
			economy.add(q, "credits", pay.credits, "treasure")
			progression.addXp(q, pay.xp, "treasure")
			if pay.tokens > 0 then
				economy.add(q, "tokens", pay.tokens, "treasure")
			end
			Net.fire(q, "Notify", "adv.treasure.found", { credits = pay.credits })
			table.insert(paid, q)
		end
	end
	stop(h, c.rest)
	local chest = Factory.chest()
	chest:PivotTo(CFrame.lookAt(at, Vector3.new(root.Position.X, at.Y, root.Position.Z)))
	chest.Parent = Workspace:FindFirstChild("World") or Workspace
	task.delay(25, function()
		chest:Destroy()
	end)
	Net.fireAll("EcoFx", "burst", at + Vector3.new(0, 3, 0), 9, Color3.fromRGB(255, 205, 90))
	Net.fireAll("AdventureFx", "chest", at)
	-- whoever hid it left guards
	for i = 1, c.guards.n do
		local a = i / c.guards.n * 6.28 + rng:NextNumber(0, 0.6)
		local r = rng:NextNumber(c.guards.ring[1], c.guards.ring[2])
		local spot = OpenGround.near(at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), 6)
		zs.spawn(
			if i % 2 == 0 then "Runner" else "Walker",
			spot + Vector3.new(0, 1, 0),
			{ world = h.site.world }
		)
	end
	TS.Found:Fire(id, paid)
	log:info("%s: treasure dug up by %s", id, p.Name)
	return true
end

function TS.hunt(id: string): Hunt?
	return hunts[id]
end

local function tick(id: string, h: Hunt)
	local at = h.at
	if not at then
		return
	end
	local c, now = cfg(), os.clock()
	local near = false
	for p in h.hunters do
		local r = p.Parent and rootOf(p)
		if not p.Parent then
			h.hunters[p] = nil
		elseif r then
			local d = flat(r.Position, at)
			near = near or d <= c.see
			-- away from the land the hunt sleeps
			p:SetAttribute("TreasureHeat", if d < 800 then Logic.heat(c, d) else nil)
		end
	end
	if near and not h.cross then
		local m = Factory.cross()
		m:PivotTo(CFrame.new(at))
		m.Parent = Workspace:FindFirstChild("World") or Workspace
		h.cross = m
		prompt(m, "adv.treasure.cross", "adv.treasure.dig", c.dig, c.range, function(p)
			TS.dig(p, id)
		end)
		Net.fireAll("AdventureFx", "cross", at)
	end
	if next(h.hunters) == nil or now - h.startedAt > c.limit then
		for p in h.hunters do
			Net.fire(p, "Notify", "adv.treasure.late")
		end
		stop(h, 5)
	end
end

function TS:Start()
	local world = Workspace:FindFirstChild("World")
	local folder = world and world:FindFirstChild("Frontiers")
	if not folder then
		return
	end
	local c = cfg()
	for _, site in Config.get("Frontiers").sites do
		hunts[site.id] =
			{ site = site, at = nil, hunters = {}, cross = nil, startedAt = 0, readyAt = 0, last = 0 }
		local m = Factory.board()
		local at = TS.boardAt(site)
		local gx, gz = Frontiers.toWorld(site, 0, -300)
		m:PivotTo(CFrame.lookAt(at, Vector3.new((gx + at.X) / 2, 0, (gz + at.Z) / 2)))
		m.Parent = folder:FindFirstChild(site.id) or folder
		table.insert(
			conns,
			prompt(m, "adv.treasure", "adv.treasure.do", 0.4, c.range, function(p)
				TS.read(p, site.id)
			end)
		)
	end
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			for _, h in hunts do
				h.hunters[p] = nil
			end
		end)
	)
	running = true
	task.spawn(function()
		while running do
			task.wait(0.5)
			for id, h in hunts do
				local ok, err = pcall(tick, id, h)
				if not ok then
					log:error("%s: %s", id, tostring(err))
				end
			end
		end
	end)
	log:info("treasure boards ready")
end

function TS:Destroy()
	running = false
	for _, k in conns do
		k:Disconnect()
	end
	table.clear(conns)
	for _, h in hunts do
		stop(h, 0)
	end
	table.clear(hunts)
end

return TS
