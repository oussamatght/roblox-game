--!strict
-- Phase E69: the parachute (Config/Thrills.chute). The player's own machine flies it (ChuteController); this service
-- decides whether it may open (real height over the ground), shows the canopy to everybody, keeps the movement check
-- quiet while it hangs in the air, and pays a landing inside the painted target of a frontier.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Thrills)
local Frontiers = require(Shared.Logic.Frontiers)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Factory = require(ServerStorage.ModelFactory.Thrills)

local CS = {}
CS.Deps = { "EconomyService", "ProgressionService", "AntiExploitService" }
CS.Landed = Signal.new() -- (player, siteId, ring): a real descent into the painted target

type Flight = { model: Model, at: number, top: number, last: Vector3 }
local economy, progression, anti: any
local flights: { [Player]: Flight } = {}
local paid: { [Player]: number } = {}
local conns: { RBXScriptConnection } = {}
local running = false
local STEP = 0.25

function CS:Init(all)
	economy, progression, anti = all.EconomyService, all.ProgressionService, all.AntiExploitService
end

local function cfg(): any
	return Config.get("Thrills")
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- free air under the player
local function height(p: Player, root: BasePart): number
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { p.Character :: Instance }
	params.IgnoreWater = false
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -500, 0), params)
	return if hit then hit.Distance - 3 else 500
end

local function busy(p: Player): boolean
	return p:GetAttribute("Downed") == true
		or p:GetAttribute("VehicleRole") ~= nil
		or p:GetAttribute("Zip") ~= nil
end

local function fold(p: Player)
	local f = flights[p]
	if f then
		flights[p] = nil
		f.model:Destroy()
		p:SetAttribute("Chute", nil)
		anti.exempt(p, 1.5)
	end
end

function CS.open(p: Player): boolean
	local root, c = rootOf(p), cfg()
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or flights[p] or busy(p) then
		return false
	end
	-- the server sees the body a little later than its player: a small margin
	if height(p, root) < c.chute.minHeight * 0.75 then
		return false
	end
	local world = Frontiers.siteAt(Config.get("Frontiers"), root.Position.X, root.Position.Z)
	local tint = world and world.light or { 214, 74, 52 }
	local m = Factory.chute(Color3.fromRGB(tint[1], tint[2], tint[3]), root)
	m.Parent = p.Character
	flights[p] = { model = m, at = os.clock(), top = root.Position.Y, last = root.Position }
	anti.exempt(p, 2)
	p:SetAttribute("Chute", true)
	Net.fireAll("AdventureFx", "chute", root.Position)
	return true
end

-- the painted circle: only a real descent counts, and not again and again
local function reward(p: Player, f: Flight, root: BasePart)
	local c = cfg()
	local site = Frontiers.siteAt(Config.get("Frontiers"), root.Position.X, root.Position.Z)
	if not site then
		return
	end
	local x, z = Frontiers.toWorld(site, c.target.spot[1], c.target.spot[2])
	local off = (Vector2.new(root.Position.X, root.Position.Z) - Vector2.new(x, z)).Magnitude
	local ring = Logic.ring(c.target, off)
	if not ring or f.top - root.Position.Y < c.target.drop then
		return
	end
	CS.Landed:Fire(p, site.id, ring)
	if os.clock() - (paid[p] or -1e6) < c.target.rest then
		Net.fire(p, "Notify", "thrill.target.rest")
		return
	end
	paid[p] = os.clock()
	local pay = c.target.rings[ring].credits
	economy.add(p, "credits", pay, "chute")
	progression.addXp(p, pay, "chute")
	Net.fire(p, "Notify", if ring == 1 then "thrill.target.bull" else "thrill.target.hit", { credits = pay })
	Net.fireAll("EcoFx", "burst", root.Position, 10, Color3.fromRGB(240, 190, 70))
end

local function step(p: Player, f: Flight)
	local root, c = rootOf(p), cfg().chute
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or busy(p) or os.clock() - f.at > c.longest then
		fold(p)
		return
	end
	local moved = (root.Position - f.last) * Vector3.new(1, 0, 1)
	f.last = root.Position
	if moved.Magnitude > c.glide * STEP * 3 + 12 then
		fold(p) -- faster than any canopy flies
		return
	end
	anti.exempt(p, 1.2)
	if height(p, root) <= c.land * 0.6 then
		reward(p, f, root)
		fold(p)
	end
end

function CS:Start()
	Net.on("Chute", function(p: Player, open: boolean)
		if open then
			CS.open(p)
		else
			fold(p)
		end
	end)
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			fold(p)
			paid[p] = nil
		end)
	)
	running = true
	task.spawn(function()
		while running do
			task.wait(STEP)
			for p, f in table.clone(flights) do
				step(p, f)
			end
		end
	end)
end

function CS:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	for p in table.clone(flights) do
		fold(p)
	end
end

return CS
