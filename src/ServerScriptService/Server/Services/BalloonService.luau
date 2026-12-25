--!strict
-- Phase E68: the hot-air balloon of every frontier (Config/Adventures.balloon). Hold its prompt to climb in; it leaves a
-- few seconds after the first passenger, flies a circle around the giant and lands where it started. Sky lanterns hang
-- beside its way: shooting them pays. The server moves a floating body (AlignPosition), passengers simply stand in the
-- basket and can fight from it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Adventures)
local Frontiers = require(Shared.Logic.Frontiers)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local Factory = require(ServerStorage.ModelFactory.Adventures)

local log = Logger.new("Balloon")
local BS = {}
BS.Deps = { "CombatService", "EconomyService", "ProgressionService", "AntiExploitService", "WorldService" }
BS.Landed = Signal.new() -- (siteId, passengers)

type Ride = {
	site: any,
	frame: CFrame, -- the land's frame, on the ground
	model: Model,
	base: BasePart,
	align: AlignPosition,
	state: string, -- "ground" | "board" | "fly" | "rest"
	t: number, -- when the state began
	lanterns: { any },
	hit: number,
	nextGuard: number,
}
local combat, economy, progression, anti: any
local rides: { [string]: Ride } = {}
local conns: { RBXScriptConnection } = {}

function BS:Init(all)
	combat, economy, progression, anti =
		all.CombatService, all.EconomyService, all.ProgressionService, all.AntiExploitService
end

local function cfg(): any
	return Config.get("Adventures").balloon
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function aboard(r: Ride): { Player }
	local c, out = cfg(), {}
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if root then
			local at = r.base.CFrame:PointToObjectSpace(root.Position)
			if
				math.abs(at.X) < c.basket + 0.6
				and math.abs(at.Z) < c.basket + 0.6
				and at.Y > 0
				and at.Y < 12
			then
				table.insert(out, p)
			end
		end
	end
	return out
end

local function look(r: Ride)
	local burner = r.model:FindFirstChild("Burner")
	local fire = burner and burner:FindFirstChild("Flame")
	if fire then
		(fire :: Fire).Enabled = r.state == "fly" or r.state == "board"
	end
	local call = r.model:FindFirstChild("Call")
	local pp = call and call:FindFirstChildWhichIsA("ProximityPrompt")
	if pp then
		pp.Enabled = r.state == "ground" or r.state == "board"
	end
	r.model:SetAttribute("State", r.state)
end

local function anchor(r: Ride, on: boolean)
	r.base.Anchored = on
	if not on then
		r.base:SetNetworkOwner(nil)
	end
end

local function clearLanterns(r: Ride)
	for _, l in r.lanterns do
		combat.unregister(l.entity)
		l.model:Destroy()
	end
	table.clear(r.lanterns)
end

local function hang(r: Ride)
	clearLanterns(r)
	r.hit = 0
	local s, c = r.site, cfg()
	local tint = Color3.fromRGB(s.light[1], s.light[2], s.light[3])
	for i, at in Logic.lanterns(c, math.random(1, 1e6)) do
		local m = Factory.lantern(tint)
		m:PivotTo(CFrame.new(r.frame:PointToWorldSpace(at)))
		m.Parent = r.model.Parent
		local l = { model = m, alive = true, entity = nil :: any }
		l.entity = combat.register({
			model = m,
			root = m.PrimaryPart,
			kind = "prop",
			radius = c.lanterns.radius,
			height = 5,
			headY = 0,
			alive = function()
				return l.alive
			end,
			takeDamage = function(_: number, info: any): boolean
				if not l.alive then
					return false
				end
				l.alive = false
				r.hit += 1
				Net.fireAll("EcoFx", "burst", m:GetPivot().Position, 8, tint)
				Net.fireAll("AdventureFx", "pop", m:GetPivot().Position)
				local p = info and info.player
				if typeof(p) == "Instance" and p:IsA("Player") then
					economy.add(p, "credits", c.lanterns.pay, "balloon")
				end
				if r.hit == c.lanterns.count then
					for _, q in aboard(r) do
						economy.add(q, "credits", c.lanterns.all, "balloon")
						progression.addXp(q, c.lanterns.all, "balloon")
						Net.fire(q, "Notify", "adv.balloon.all", { credits = c.lanterns.all })
					end
				end
				task.defer(function()
					combat.unregister(l.entity)
					m.Parent = nil
				end)
				return true
			end,
		})
		m:SetAttribute("N", i)
		table.insert(r.lanterns, l)
	end
end

function BS.board(p: Player, id: string): boolean
	local r, root, c = rides[id], rootOf(p), cfg()
	if not r or not root or p:GetAttribute("Downed") or p:GetAttribute("VehicleRole") then
		return false
	end
	if r.state ~= "ground" and r.state ~= "board" then
		return false
	end
	if (root.Position - r.base.Position).Magnitude > c.range + 8 then
		return false
	end
	local n = #aboard(r)
	if n >= c.seats then
		Net.fire(p, "Notify", "adv.balloon.full")
		return false
	end
	anti.exempt(p, 4)
	root.AssemblyLinearVelocity = Vector3.zero
	local a = n / c.seats * 2 * math.pi
	root.CFrame = r.base.CFrame * CFrame.new(math.cos(a) * 1.8, 3.4, math.sin(a) * 1.8)
	if r.state == "ground" then
		r.state, r.t = "board", os.clock()
		look(r)
		Net.fire(p, "Notify", "adv.balloon.soon", { n = c.board })
	end
	return true
end

local function fly(r: Ride)
	r.state, r.t = "fly", os.clock()
	r.align.Position = r.base.Position
	anchor(r, false)
	hang(r)
	look(r)
	Net.fireAll("AdventureFx", "burner", r.base.Position)
	for _, p in aboard(r) do
		Net.fire(p, "Notify", "adv.balloon.go", { n = cfg().lanterns.count })
	end
	log:info("%s: balloon up with %d", r.site.id, #aboard(r))
end

local function land(r: Ride)
	local c = cfg()
	local who = aboard(r)
	anchor(r, true)
	local home = r.frame * CFrame.new(c.spot[1], 0.6, c.spot[2])
	local off = r.base.CFrame:ToObjectSpace(home * CFrame.new(0, c.floor - 0.3, 0))
	r.model:PivotTo(home)
	r.base.AssemblyLinearVelocity = Vector3.zero
	for i, p in who do
		local root = rootOf(p)
		if root then
			anti.exempt(p, 3)
			root.CFrame = home * CFrame.new(-10, 3.5, (i - 1) * 3 - 3)
		end
	end
	clearLanterns(r)
	r.state, r.t = "rest", os.clock()
	look(r)
	BS.Landed:Fire(r.site.id, who)
	log:info("%s: balloon down (%.1f studs off, %d lanterns)", r.site.id, off.Position.Magnitude, r.hit)
end

function BS.ride(id: string): Ride?
	return rides[id]
end

function BS:Start()
	local world = Workspace:FindFirstChild("World")
	local folder = world and world:FindFirstChild("Frontiers")
	if not folder then
		return
	end
	local c = cfg()
	for _, site in Config.get("Frontiers").sites do
		local f = folder:FindFirstChild(site.id)
		if not f then
			continue
		end
		local x, z = Frontiers.toWorld(site, 0, 0)
		local frame = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(Frontiers.yaw(site)), 0)
		local m = Factory.balloon(c)
		m:PivotTo(frame * CFrame.new(c.spot[1], 0.6, c.spot[2]))
		local base = m.PrimaryPart :: BasePart
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d ~= base then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = base, d
				w.Parent = d
				d.Anchored, d.Massless = false, true
			end
		end
		base.CustomPhysicalProperties = PhysicalProperties.new(4, 2, 0, 100, 1)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		m.Parent = f
		local a = Instance.new("Attachment")
		a.Parent = base
		local ap = Instance.new("AlignPosition")
		ap.Mode, ap.Attachment0 = Enum.PositionAlignmentMode.OneAttachment, a
		ap.MaxForce, ap.Responsiveness, ap.MaxVelocity = math.huge, 14, 60
		ap.Position = base.Position
		ap.Parent = base
		local ao = Instance.new("AlignOrientation")
		ao.Mode, ao.Attachment0 = Enum.OrientationAlignmentMode.OneAttachment, a
		ao.MaxTorque, ao.Responsiveness, ao.CFrame = math.huge, 20, base.CFrame.Rotation
		ao.Parent = base
		local r: Ride = {
			site = site,
			frame = frame,
			model = m,
			base = base,
			align = ap,
			state = "ground",
			t = 0,
			lanterns = {},
			hit = 0,
			nextGuard = 0,
		}
		rides[site.id] = r
		local call = m:FindFirstChild("Call") :: BasePart
		call:SetAttribute("LocKey", "adv.balloon")
		call:SetAttribute("ActionKey", "adv.balloon.do")
		local pp = Instance.new("ProximityPrompt")
		pp.ObjectText, pp.ActionText = "", ""
		pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = 0.4, c.range, false
		pp.Parent = call
		CollectionService:AddTag(call, "Interactable")
		table.insert(
			conns,
			pp.Triggered:Connect(function(p: Player)
				BS.board(p, site.id)
			end)
		)
		look(r)
	end
	local total = Logic.flightTime(c)
	table.insert(
		conns,
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			for _, r in rides do
				if r.state == "ground" then
					continue
				end
				local t = now - r.t
				if r.state == "board" and t >= c.board then
					if #aboard(r) > 0 then
						fly(r)
					else
						r.state = "ground"
						look(r)
					end
				elseif r.state == "fly" then
					if t >= total + 1 then
						land(r)
					else
						local at = Logic.balloonAt(c, t)
						r.align.Position =
							r.frame:PointToWorldSpace(at + Vector3.new(0, 0.6 + c.floor - 0.3, 0))
						if now >= r.nextGuard then
							r.nextGuard = now + 1
							for _, p in aboard(r) do
								anti.exempt(p, 3) -- carried by the server, not a speed hack
							end
						end
					end
				elseif r.state == "rest" and t >= c.rest then
					r.state = "ground"
					look(r)
				end
			end
		end)
	)
	log:info("balloons ready (a flight takes %.0f s)", total)
end

function BS:Destroy()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	for _, r in rides do
		clearLanterns(r)
		r.model:Destroy()
	end
	table.clear(rides)
end

return BS
