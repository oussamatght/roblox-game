--!strict
-- Phase E68: fishing from the pier of every frontier (Config/Adventures.fishing). Three places on each pier: throw the
-- line, wait for the float to dive, pull in time. The server decides when and what bites; the prompt changes its text
-- with the state. Every land has one fish that lives nowhere else (profile.story.fish keeps the catch).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Adventures)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local OpenGround = require(script.Parent.Parent.Lib.OpenGround)
local Factory = require(ServerStorage.ModelFactory.Adventures)

local log = Logger.new("Fishing")
local Fish = {}
Fish.Deps = { "ZombieService", "EconomyService", "ProgressionService", "DataService", "WorldService" }
Fish.Caught = Signal.new() -- (player, fishId, world)

type Spot = {
	world: number,
	call: BasePart,
	prompt: ProximityPrompt,
	water: Vector3,
	state: string, -- "idle" | "wait" | "bite"
	owner: Player?,
	token: number,
	float: BasePart?,
}
local zs, economy, progression, data: any
local spots: { Spot } = {}
local conns: { RBXScriptConnection } = {}
local rng = Random.new()

function Fish:Init(all)
	zs, economy, progression, data =
		all.ZombieService, all.EconomyService, all.ProgressionService, all.DataService
end

local function cfg(): any
	return Config.get("Adventures").fishing
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function set(s: Spot, state: string)
	s.state = state
	s.call:SetAttribute("State", state)
	s.call:SetAttribute(
		"ActionKey",
		if state == "idle"
			then "adv.fish.cast"
			elseif state == "bite" then "adv.fish.pull"
			else "adv.fish.wait"
	)
end

local function reset(s: Spot)
	s.token += 1
	s.owner = nil
	if s.float then
		s.float:Destroy()
		s.float = nil
	end
	set(s, "idle")
end

local function close(s: Spot, p: Player): boolean
	local r = rootOf(p)
	return r ~= nil and (r.Position - s.call.Position).Magnitude <= cfg().range + 5
end

-- the catch flies out of the water to the angler
local function show(s: Spot, p: Player, kind: string)
	local f = cfg().fish[kind]
	local m = Factory.fish(f, kind == "boot")
	m:PivotTo(CFrame.new(s.water))
	m.Parent = Workspace:FindFirstChild("World") or Workspace
	local drive = Instance.new("CFrameValue")
	drive.Value = CFrame.new(s.water)
	drive.Changed:Connect(function(cf)
		m:PivotTo(cf)
	end)
	local root = rootOf(p)
	local to = if root then root.Position + root.CFrame.LookVector * 3 else s.call.Position
	local top = s.water:Lerp(to, 0.5) + Vector3.new(0, 8, 0)
	task.spawn(function()
		local a = TweenService:Create(
			drive,
			TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Value = CFrame.new(top) * CFrame.Angles(0.8, 1.6, 0) }
		)
		a:Play()
		a.Completed:Wait()
		local b = TweenService:Create(
			drive,
			TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Value = CFrame.new(to) * CFrame.Angles(0, 3, 1.4) }
		)
		b:Play()
		b.Completed:Wait()
		task.wait(2.2)
		m:Destroy()
		drive:Destroy()
	end)
end

local function catch(s: Spot, p: Player, kind: string)
	local c = cfg()
	if kind == "dead" then
		local at = OpenGround.near(s.call.Position + Vector3.new(0, 0, 0), 14)
		zs.spawn(c.dead, at + Vector3.new(0, 1, 0), { world = s.world })
		Net.fire(p, "Notify", "adv.fish.dead")
		return
	end
	local f, prof = c.fish[kind], data.get(p)
	show(s, p, kind)
	economy.add(p, "credits", f.credits, "fish")
	progression.addXp(p, f.xp, "fish")
	local id = Logic.fishId(kind, s.world)
	Net.fire(p, "Notify", "adv.fish.caught", { name = "fish." .. id, credits = f.credits })
	if prof then
		prof.story.fish = prof.story.fish or {}
		local mine = prof.story.fish
		mine[id] = (mine[id] or 0) + 1
		if kind == "world" and mine[id] == 1 then
			economy.add(p, "tokens", f.tokens, "fish")
			local n, all = 0, Config.get("Campaign").finalWorld
			for w = 1, all do
				n += if mine["w" .. w] then 1 else 0
			end
			Net.fire(p, "Notify", "adv.fish.rare", { n = n, total = all })
			if n == all then
				economy.add(p, "credits", c.every.credits, "fish_all")
				economy.add(p, "tokens", c.every.tokens, "fish_all")
				Net.fire(p, "Notify", "adv.fish.all", { credits = c.every.credits })
			end
		end
	end
	Fish.Caught:Fire(p, id, s.world)
end

-- `roll` (0..1) is only given by the specs and the admin test
function Fish.use(p: Player, s: Spot, roll: number?): boolean
	if not close(s, p) or p:GetAttribute("Downed") then
		return false
	end
	local c = cfg()
	if s.state == "idle" then
		s.owner = p
		s.token += 1
		local token = s.token
		local float = Factory.float()
		float.CFrame = CFrame.new(s.call.Position)
		float.Parent = Workspace:FindFirstChild("World") or Workspace
		s.float = float
		-- the line, from the rod's end over the pier
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = s.call, float
		local line = Instance.new("Beam")
		line.Attachment0, line.Attachment1 = a0, a1
		line.Width0, line.Width1, line.FaceCamera = 0.05, 0.05, true
		line.CurveSize0, line.CurveSize1 = 1.5, -1.5
		line.Color = ColorSequence.new(Color3.fromRGB(235, 235, 235))
		line.Parent = float
		TweenService
			:Create(float, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { CFrame = CFrame.new(s.water) })
			:Play()
		set(s, "wait")
		task.delay(0.5, function()
			Net.fireAll("AdventureFx", "splash", s.water)
		end)
		task.delay(rng:NextNumber(c.wait[1], c.wait[2]), function()
			if s.token ~= token then
				return
			end
			if not p.Parent or not close(s, p) then
				reset(s)
				return
			end
			set(s, "bite")
			float.Color = Color3.fromRGB(255, 230, 80)
			TweenService:Create(
				float,
				TweenInfo.new(0.16, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 12, true),
				{ CFrame = CFrame.new(s.water - Vector3.new(0, 0.9, 0)) }
			):Play()
			Net.fireAll("AdventureFx", "bite", s.water)
			Net.fire(p, "Notify", "adv.fish.bite")
			task.wait(c.bite)
			if s.token == token then
				Net.fire(p, "Notify", "adv.fish.lost")
				reset(s)
			end
		end)
		return true
	end
	if s.owner ~= p then
		return false
	end
	if s.state == "bite" then
		reset(s)
		Net.fireAll("AdventureFx", "splash", s.water)
		catch(s, p, Logic.bite(c, roll or rng:NextNumber()))
		return true
	end
	-- pulled too early
	reset(s)
	Net.fire(p, "Notify", "adv.fish.early")
	return true
end

function Fish.spots(): { Spot }
	return spots
end

function Fish:Start()
	local world = Workspace:FindFirstChild("World")
	local folder = world and world:FindFirstChild("Frontiers")
	if not folder then
		return
	end
	local c, level = cfg(), Config.get("Frontiers").lake.level
	for _, site in Config.get("Frontiers").sites do
		local f = folder:FindFirstChild(site.id)
		local pier = f and f:FindFirstChild("Pier") :: Model?
		if not pier then
			continue
		end
		for i, q in c.spots do
			local at = pier:GetPivot() * CFrame.new(q[1], 2.4, q[2]) * CFrame.Angles(0, math.rad(q[3]), 0)
			local call = Instance.new("Part")
			call.Name, call.Size, call.Transparency = "FishingSpot", Vector3.new(2, 3, 2), 1
			call.Anchored, call.CanCollide, call.CanQuery, call.CanTouch = true, false, false, false
			call.CFrame = at
			call:SetAttribute("LocKey", "adv.fish")
			call.Parent = pier
			-- a rod in its holder
			local rod = Instance.new("Part")
			rod.Name, rod.Size = "Rod", Vector3.new(0.14, 0.14, 6)
			rod.Color, rod.Material = Color3.fromRGB(96, 66, 40), Enum.Material.Wood
			rod.Anchored, rod.CanCollide, rod.CanQuery, rod.CanTouch = true, false, false, false
			rod.CFrame = at * CFrame.new(0, 0.2, -2.4) * CFrame.Angles(math.rad(32), 0, 0)
			rod.Parent = pier
			local pp = Instance.new("ProximityPrompt")
			pp.ObjectText, pp.ActionText = "", ""
			pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = 0, c.range, false
			pp.Parent = call
			local out = at * CFrame.new(0, 0, -c.cast)
			local s: Spot = {
				world = site.world,
				call = call,
				prompt = pp,
				water = Vector3.new(out.X, level + 0.15, out.Z),
				state = "idle",
				owner = nil,
				token = 0,
				float = nil,
			}
			call:SetAttribute("Spot", i)
			set(s, "idle")
			CollectionService:AddTag(call, "Interactable")
			table.insert(spots, s)
			table.insert(
				conns,
				pp.Triggered:Connect(function(p: Player)
					Fish.use(p, s)
				end)
			)
		end
	end
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			for _, s in spots do
				if s.owner == p then
					reset(s)
				end
			end
		end)
	)
	log:info("%d fishing places", #spots)
end

function Fish:Destroy()
	for _, k in conns do
		k:Disconnect()
	end
	table.clear(conns)
	for _, s in spots do
		reset(s)
	end
	table.clear(spots)
end

return Fish
