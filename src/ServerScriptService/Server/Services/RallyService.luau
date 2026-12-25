--!strict
-- Phase E69: the race of every frontier (Config/Thrills.rally): read the board, pass the first gate on foot or with any
-- car, then all others in order. The clock starts at the first gate. The server knows every position, so it counts the
-- gates and the time itself; the runner's screen only draws them (RallyController). Medals are kept in story.runs.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Thrills)
local Frontiers = require(Shared.Logic.Frontiers)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Rally")
local RS = {}
RS.Deps = { "EconomyService", "ProgressionService", "DataService", "WorldService" }
RS.Finished = Signal.new() -- (player, siteId, medal, seconds)

type Run = {
	site: any,
	gates: { Vector2 }, -- world x, z
	length: number,
	next: number,
	began: number, -- os.clock() of the board
	t0: number?, -- os.clock() at the first gate
	last: Vector2,
	wheels: boolean,
}
local economy, progression, data: any
local runs: { [Player]: Run } = {}
local conns: { RBXScriptConnection } = {}
local running = false
local STEP = 0.1

function RS:Init(all)
	economy, progression, data = all.EconomyService, all.ProgressionService, all.DataService
end

local function cfg(): any
	return Config.get("Thrills").rally
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- height over the ground, vehicles and players do not count as ground
local function height(root: BasePart): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain, Workspace:FindFirstChild("World") or Workspace }
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -200, 0), params)
	return if hit then hit.Distance else 200
end

function RS.gates(site: any): { Vector2 }
	local out = {}
	for _, g in Logic.gates(cfg(), Config.get("Frontiers"), Config.get("Ruins").radius) do
		local x, z = Frontiers.toWorld(site, g.X, g.Y)
		table.insert(out, Vector2.new(x, z))
	end
	return out
end

local function stop(p: Player, key: string?)
	if runs[p] then
		runs[p] = nil
		Net.fire(p, "RallyState", nil)
		if key then
			Net.fire(p, "Notify", key)
		end
	end
end

function RS.start(p: Player, id: string): boolean
	local root = rootOf(p)
	local site
	for _, s in Config.get("Frontiers").sites do
		site = if s.id == id then s else site
	end
	if not site or not root or p:GetAttribute("Downed") then
		return false
	end
	if runs[p] and runs[p].site == site then
		stop(p, "thrill.rally.off") -- the board again = give up
		return false
	end
	local gates = RS.gates(site)
	runs[p] = {
		site = site,
		gates = gates,
		length = Logic.length(gates),
		next = 1,
		began = os.clock(),
		t0 = nil,
		last = Vector2.new(root.Position.X, root.Position.Z),
		wheels = false,
	}
	Net.fire(p, "RallyState", site.id, 1, nil, nil)
	Net.fire(p, "Notify", "thrill.rally.ready", { n = #gates })
	return true
end

local function finish(p: Player, r: Run, seconds: number)
	local c, prof = cfg(), data.get(p)
	local medal = Logic.medal(c, r.length, seconds, r.wheels)
	runs[p] = nil
	if r.length / seconds > c.tooFast then
		Net.fire(p, "RallyState", nil)
		return
	end
	local mine: any = {}
	if prof then
		prof.story.runs = prof.story.runs or {}
		mine = prof.story.runs[r.site.id] or {}
		prof.story.runs[r.site.id] = mine
	end
	local pay = Logic.pay(c, r.site.world, medal, mine.medal)
	economy.add(p, "credits", pay, "rally")
	progression.addXp(p, pay, "rally")
	local before = mine.medal
	if
		not before
		or (table.find(Logic.MEDALS, medal) :: number) < (table.find(Logic.MEDALS, before) or 9)
	then
		mine.medal = medal
	end
	local kind = if r.wheels then "wheels" else "foot"
	local best = mine[kind]
	local rounded = math.floor(seconds * 100 + 0.5) / 100
	if not best or rounded < best then
		mine[kind] = rounded
	end
	Net.fire(p, "RallyState", r.site.id, #r.gates + 1, nil, {
		medal = medal,
		seconds = rounded,
		best = if best and best < rounded then best else rounded,
		credits = pay,
	})
	log:info("%s: %s in %.1f s (%s, %s)", r.site.id, p.Name, seconds, medal, kind)
	if prof and medal == "gold" and before ~= "gold" then
		local n, all = 0, #Config.get("Frontiers").sites
		for _, run in prof.story.runs do
			n += if run.medal == "gold" then 1 else 0
		end
		if n == all then
			economy.add(p, "credits", c.every.credits, "rally_all")
			economy.add(p, "tokens", c.every.tokens, "rally_all")
			Net.fire(p, "Notify", "thrill.rally.all", { credits = c.every.credits })
		end
	end
	RS.Finished:Fire(p, r.site.id, medal, seconds)
end

local function step(p: Player, r: Run)
	local root, c, now = rootOf(p), cfg(), os.clock()
	if not root or p:GetAttribute("Downed") then
		stop(p, "thrill.rally.off")
		return
	end
	if (not r.t0 and now - r.began > c.wait) or (r.t0 and now - r.t0 > c.longest) then
		stop(p, "thrill.rally.late")
		return
	end
	local at = Vector2.new(root.Position.X, root.Position.Z)
	local passed = Logic.passes(r.gates[r.next], r.last, at, c.radius)
	r.last = at
	local wheels = p:GetAttribute("VehicleRole") ~= nil or p:GetAttribute("Mount") ~= nil -- E71: four legs count too
	if wheels and r.t0 then
		r.wheels = true -- once in a car, it is a race for cars
	end
	if not passed or height(root) > c.height then
		return
	end
	if r.next == 1 then
		r.t0 = now
		r.wheels = wheels
	end
	r.next += 1
	if r.next > #r.gates then
		finish(p, r, now - (r.t0 :: number))
	else
		Net.fire(
			p,
			"RallyState",
			r.site.id,
			r.next,
			Workspace:GetServerTimeNow() - (now - (r.t0 :: number)),
			nil,
			r.wheels
		)
	end
end

function RS.run(p: Player): Run?
	return runs[p]
end

function RS:Start()
	local world = Workspace:FindFirstChild("World")
	local folder = world and world:FindFirstChild("Frontiers")
	if not folder then
		return
	end
	for _, site in Config.get("Frontiers").sites do
		local f = folder:FindFirstChild(site.id)
		local board = f and f:FindFirstChild("RallyBoard")
		local call = board and board:FindFirstChild("Call") :: BasePart?
		if not call then
			continue
		end
		call:SetAttribute("LocKey", "thrill.rally")
		call:SetAttribute("ActionKey", "thrill.rally.do")
		local pp = Instance.new("ProximityPrompt")
		pp.ObjectText, pp.ActionText = "", ""
		pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = 0.3, 10, false
		pp.Parent = call
		CollectionService:AddTag(call, "Interactable")
		table.insert(
			conns,
			pp.Triggered:Connect(function(p: Player)
				RS.start(p, site.id)
			end)
		)
	end
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			runs[p] = nil
		end)
	)
	running = true
	task.spawn(function()
		while running do
			task.wait(STEP)
			for p, r in table.clone(runs) do
				step(p, r)
			end
		end
	end)
	log:info("races ready")
end

function RS:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	table.clear(runs)
end

return RS
