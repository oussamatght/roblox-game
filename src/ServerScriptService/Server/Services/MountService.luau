--!strict
-- Phase E71: riding a tamed animal (Config/Animals.ride). The player keeps their own character: the animal hangs under
-- it, the legs of the Humanoid become as long as the animal is high, and VitalsService gives it the animal's speed, so
-- walking controls, shooting and the movement check all keep working. Galloping runs the infected down.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Animals)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local Factory = require(ServerStorage.ModelFactory.Animals)

local log = Logger.new("Mount")
local MS = {}
MS.Deps = {
	"DataService",
	"VitalsService",
	"AntiExploitService",
	"StanceService",
	"CombatService",
	"ZombieService",
	"NoiseService",
}
MS.Mounted = Signal.new() -- (player, kind)

type Ride = {
	kind: string,
	model: Model,
	char: Model,
	hum: Humanoid,
	root: BasePart,
	hip: number,
	jump: { any },
	last: Vector3,
	hits: { [number]: number },
	noiseAt: number,
}
local data, vitals, anti, stance, combat, zs, noise: any
local rides: { [Player]: Ride } = {}
local calledAt: { [Player]: number } = {}
local conns: { any } = {}
local running = false

function MS:Init(all)
	data, vitals, anti, stance = all.DataService, all.VitalsService, all.AntiExploitService, all.StanceService
	combat, zs, noise = all.CombatService, all.ZombieService, all.NoiseService
end

local function cfg(): any
	return Config.get("Animals")
end

-- anything else that carries or holds the player
local function busy(p: Player, hum: Humanoid): boolean
	return hum.Health <= 0
		or hum.SeatPart ~= nil
		or p:GetAttribute("Downed") == true
		or p:GetAttribute("VehicleRole") ~= nil
		or p:GetAttribute("Zip") ~= nil
		or p:GetAttribute("Chute") ~= nil
end

function MS.off(p: Player)
	local r = rides[p]
	if not r then
		return
	end
	rides[p] = nil
	r.model:Destroy()
	p:SetAttribute("Mount", nil)
	p:SetAttribute("MountSpeed", nil)
	if r.hum.Parent then
		r.hum.HipHeight = r.hip
		r.hum.UseJumpPower, r.hum.JumpHeight, r.hum.JumpPower = r.jump[1], r.jump[2], r.jump[3]
		anti.exempt(p, 1.5)
		vitals.recalc(p)
	end
end

-- sit on an animal of this kind; the caller has checked that the player may
local function sit(p: Player, kind: string): boolean
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or not root or busy(p, hum) then
		return false
	end
	local c = cfg()
	local m = Factory.build(kind, false)
	local seat = m:GetAttribute("Saddle") :: number
	-- a roof, a cave or a train: the rider would stand in the ceiling
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char }
	params.RespectCanCollide = true
	if Workspace:Raycast(root.Position, Vector3.new(0, seat + c.ride.room, 0), params) then
		m:Destroy()
		Net.fire(p, "Notify", "animal.noroom")
		return false
	end
	stance.setCrouch(p, false)
	anti.exempt(p, 2)
	local base = m.PrimaryPart :: BasePart
	-- the Root of the model stands half a stud over the ground, the rider's root `seat` + half its height
	local w = Instance.new("Weld")
	w.Name = "Saddle"
	w.Part0, w.Part1 = root, base
	-- saddles lie a little behind the middle of the body
	w.C0 = CFrame.new(0, -(seat + root.Size.Y / 2) + 0.5, -c.kinds[kind].length * c.ride.back)
	w.Parent = base
	rides[p] = {
		kind = kind,
		model = m,
		char = char,
		hum = hum,
		root = root,
		hip = hum.HipHeight,
		jump = { hum.UseJumpPower, hum.JumpHeight, hum.JumpPower },
		last = root.Position,
		hits = {},
		noiseAt = 0,
	}
	root.CFrame += Vector3.new(0, seat, 0)
	hum.HipHeight = seat
	hum.UseJumpPower, hum.JumpHeight = false, c.kinds[kind].jump
	m.Parent = char
	p:SetAttribute("Mount", kind)
	p:SetAttribute("MountSpeed", c.kinds[kind].speed)
	vitals.recalc(p)
	MS.Mounted:Fire(p, kind)
	Net.fireAll("AdventureFx", "saddle", root.Position)
	return true
end

-- call one of your own animals ("" = the one you rode last)
function MS.call(p: Player, kind: string): boolean
	local prof, c = data.get(p), cfg()
	if not prof then
		return false
	end
	local story = prof.story
	if kind == "" then
		kind = story.mount or ""
		if not Logic.owns(c, story, kind) then
			kind = ""
			for _, id in c.order do
				if kind == "" and Logic.owns(c, story, id) then
					kind = id
				end
			end
		end
	end
	if not Logic.owns(c, story, kind) then
		Net.fire(p, "Notify", "animal.none")
		return false
	end
	if os.clock() - (calledAt[p] or -1e6) < c.ride.again then
		return false
	end
	calledAt[p] = os.clock()
	MS.off(p)
	if not sit(p, kind) then
		return false
	end
	story.mount = kind
	return true
end

function MS.of(p: Player): string?
	return rides[p] and rides[p].kind
end

local function step(p: Player, r: Ride, dt: number)
	if p.Character ~= r.char or not r.root.Parent or busy(p, r.hum) then
		MS.off(p)
		return
	end
	local c = cfg()
	local moved = (r.root.Position - r.last) * Vector3.new(1, 0, 1)
	r.last = r.root.Position
	local speed = moved.Magnitude / dt
	-- faster than it can run = a teleport, not a ram
	if speed < c.ram.speed or speed > c.kinds[r.kind].speed * c.ride.gallop * 1.6 then
		return
	end
	local now = os.clock()
	if now - r.noiseAt > 0.6 then
		r.noiseAt = now
		noise.emit(r.root.Position, c.ram.noise, r.char)
	end
	local len = c.kinds[r.kind].length
	local ground = r.root.Position - Vector3.new(0, r.hum.HipHeight, 0)
	local dmg = Logic.ram(c, r.kind, speed)
	for _, e in combat.nearby(ground + moved.Unit * len * 0.4, len * 0.3 + c.ram.reach) do
		if e.kind == "zombie" and (r.hits[e.id] or 0) < now then
			r.hits[e.id] = now + c.ram.again
			combat.damage(e, dmg, { player = p, weapon = "crush", pos = ground })
			local z = zs.all()[e.id]
			if z and z.cfg.tier ~= "boss" then
				zs.stun(z, c.ram.stun)
			end
		end
	end
end

function MS:Start()
	Net.on("Mount", function(p: Player, kind: any)
		if kind == false then
			MS.off(p)
		elseif type(kind) == "string" then
			MS.call(p, kind)
		end
	end)
	Net.on("AnimalBook", function(p: Player)
		local prof, out = data.get(p), {}
		if prof then
			for _, id in cfg().order do
				out[id] = Logic.owns(cfg(), prof.story, id) or nil
			end
		end
		return out
	end)
	table.insert(
		conns,
		vitals.Damaged:Connect(function(p: Player, amount: number)
			if rides[p] and amount >= cfg().ride.thrown then
				MS.off(p)
				Net.fire(p, "Notify", "animal.thrown")
			end
		end)
	)
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			MS.off(p)
			calledAt[p] = nil
		end)
	)
	running = true
	task.spawn(function()
		while running do
			local dt = task.wait(cfg().ram.every)
			for p, r in table.clone(rides) do
				local ok, err = pcall(step, p, r, dt)
				if not ok then
					log:error("%s", tostring(err))
					MS.off(p)
				end
			end
		end
	end)
end

function MS:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	for p in table.clone(rides) do
		MS.off(p)
	end
end

return MS
