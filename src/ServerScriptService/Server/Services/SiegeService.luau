--!strict
-- Phase E49: the armoured giants of Config/Siege. Each field has a sleeping giant and a free tank that is there whenever
-- somebody is near. The giant only takes real damage from shells and vehicle rockets (Zs.ArmorFilter); everyone else
-- is told so. Killing it pays everybody around and moves the siege mission on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Siege = require(Shared.Logic.Siege)
local Pois = require(Shared.Logic.Pois)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)

local SS = {}
SS.Deps = { "ZombieService", "VehicleService", "MissionService", "EconomyService", "ProgressionService" }

type Field = {
	def: any,
	at: Vector3,
	tankAt: Vector3,
	z: any?,
	tank: any?,
	readyAt: number,
	tankAtTime: number,
	lonely: number,
	tankIdle: number,
	seen: { [Player]: boolean },
}

local log = Logger.new("Siege")
local zs, vehicles, missions, economy, progression: any
local fields: { [string]: Field } = {}
local bounced: { [Player]: number } = {}
local running = false
local conns: { RBXScriptConnection } = {}

function SS:Init(all)
	zs, vehicles, missions = all.ZombieService, all.VehicleService, all.MissionService
	economy, progression = all.EconomyService, all.ProgressionService
end

local function cfg(): any
	return Config.get("Siege")
end

local function floor(at: Vector3): Vector3
	local p = RaycastParams.new()
	p.FilterDescendantsInstances = { Workspace:FindFirstChild("Zombies") :: Instance }
	local hit = Workspace:Raycast(at + Vector3.new(0, 40, 0), Vector3.new(0, -70, 0), p)
	return if hit then hit.Position else at
end

local function nearest(at: Vector3): number
	local best = math.huge
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and root.Position.Y > -60 then
			best = math.min(best, (root.Position - at).Magnitude)
		end
	end
	return best
end

local function bar(f: Field, on: boolean)
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local close = on and root ~= nil and (root.Position - f.at).Magnitude < cfg().sleepRange
		if close and not f.seen[p] then
			f.seen[p] = true
			Net.fire(p, "BossState", "spawn", f.def.mob)
			Net.fire(p, "Notify", "siege.awake", { name = "zombie." .. f.def.mob })
		elseif not close and f.seen[p] then
			f.seen[p] = nil
			Net.fire(p, "BossState", "defeated", f.def.mob)
		end
	end
end

local function slain(f: Field, at: Vector3)
	bar(f, false)
	f.z = nil
	f.readyAt = os.clock() + cfg().respawn
	local r = cfg().reward
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - at).Magnitude <= r.range then
			economy.add(p, "credits", r.credits, "siege")
			progression.addXp(p, r.xp, "siege")
			Net.fire(p, "Notify", "siege.slain", { name = "zombie." .. f.def.mob, credits = r.credits })
			local run = missions.runOf(p)
			if run then
				missions.feed(run, { kind = "hunt", id = f.def.mob })
			end
		end
	end
	log:info("%s: %s slain", f.def.id, f.def.mob)
end

-- a mission step "hunt" that starts while the giant is down: it gets up again
local function rouse(site: string)
	local f = fields[site]
	if f and not f.z then
		f.readyAt = 0
	end
end

local function tankStep(f: Field, d: number, now: number)
	local c = cfg().tank
	local v = f.tank
	if v and (v.dead or not v.model.Parent) then
		f.tank, f.tankAtTime = nil, now + c.respawn
		return
	end
	if not v then
		if d < c.showAt and now >= f.tankAtTime then
			local vc = Config.get("Vehicles").vehicles[f.def.tank.id]
			local at = floor(f.tankAt)
			local up = vc.size[2] * 0.25 + vc.ride + 1
			local look = Vector3.new(f.at.X, at.Y, f.at.Z)
			f.tank = vehicles.spawn(f.def.tank.id, CFrame.lookAt(at, look) + Vector3.new(0, up, 0), nil)
			f.tankIdle = 0
		end
		return
	end
	-- driven off and left, or nobody around any more: the field gets a fresh one later
	local used = false
	for _, s in v.seats do
		used = used or s.Occupant ~= nil
	end
	local far = (v.chassis.Position - f.tankAt).Magnitude > 60 or d > c.keepAt
	f.tankIdle = if used or not far then 0 else f.tankIdle + 1
	if f.tankIdle > c.idle then
		vehicles.remove(v)
		f.tank, f.tankAtTime = nil, now + 1
	end
end

local function step()
	local c, now = cfg(), os.clock()
	for _, f in fields do
		local d = nearest(f.at)
		tankStep(f, d, now)
		local z = f.z
		if z and (z.state == "Dead" or not z.model.Parent) then
			f.z = nil -- removed without a kill
			bar(f, false)
			z = nil
		end
		if not z then
			if d < c.wake and now >= f.readyAt then
				z = zs.spawn(f.def.mob, floor(f.at) + Vector3.new(0, 4, 0), {
					exact = true,
					world = f.def.world,
					hpMult = (1 + c.stats.hpPerWorld * (f.def.world - 1))
						* (1 + 0.5 * (zs.teamNear(f.at) - 1)),
				})
				if z then
					z.model:SetAttribute("Boss", f.def.mob)
					z.extra.field = f.def.id
					f.z, f.lonely = z, 0
					log:info("%s: %s gets up", f.def.id, f.def.mob)
				end
			end
		else
			bar(f, true)
			f.lonely = if d > c.sleepRange then f.lonely + 1 else 0
			if f.lonely > c.sleepAfter then
				bar(f, false)
				zs.despawn(z)
				f.z = nil
			end
		end
	end
end

function SS:Start()
	local places = Siege.places(cfg(), Config.get("Zones"))
	for _, s in cfg().sites do
		fields[s.id] = {
			def = s,
			at = places[s.id .. "Field"],
			tankAt = places[s.id .. "Tank"],
			readyAt = 0,
			tankAtTime = 0,
			lonely = 0,
			tankIdle = 0,
			seen = {},
		}
	end
	zs.ArmorFilter = function(z: any, amount: number, info: any): number
		if not z.cfg.siege then
			return amount
		end
		local k = Siege.through(cfg(), info)
		local p = info and info.player
		if k < 1 and p and os.clock() - (bounced[p] or -99) > cfg().bounceEvery then
			bounced[p] = os.clock()
			Net.fire(p, "Notify", "siege.bounce")
		end
		return amount * k
	end
	table.insert(
		conns,
		zs.Died:Connect(function(z: any)
			local f = z.extra.field and fields[z.extra.field]
			if f and f.z == z then
				slain(f, z.root.Position)
			end
		end)
	)
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			bounced[p] = nil
			for _, f in fields do
				f.seen[p] = nil
			end
		end)
	)
	missions.addKind("mount", {
		tick = function(run: any, o: any, _dt: number, players: { Player })
			for _, p in players do
				local v = vehicles.of(p)
				if v and v.cfg.class == "tracked" then
					missions.feed(run, { kind = "mount" })
					return
				end
			end
			-- the tank may have been taken for a drive: point at where it is now
			local f = fields[string.sub(o.poi, 1, -5)]
			run.siegeTank = f and f.tank and f.tank.chassis.Position
		end,
		place = function(run: any)
			return run.siegeTank
		end,
	})
	missions.addKind("hunt", {
		enter = function(_run: any, o: any)
			rouse(string.sub(o.poi, 1, -6))
		end,
		place = function(_run: any, o: any)
			local f = fields[string.sub(o.poi, 1, -6)]
			local z = f and f.z
			return if z and z.root and z.root.Parent then z.root.Position else nil
		end,
	})
	running = true
	task.spawn(function()
		while running do
			task.wait(1)
			local ok, err = pcall(step)
			if not ok then
				log:warn("step: %s", tostring(err))
			end
		end
	end)
	log:info("%d siege fields", #cfg().sites)
end

function SS.spot(world: number, part: string): Vector3?
	for _, s in cfg().sites do
		if s.world == world then
			return Pois.get(s.id .. part)
		end
	end
	return nil
end

function SS.state(world: number): any
	for _, f in fields do
		if f.def.world == world then
			local z = f.z
			return {
				hp = z and z.hp,
				maxHp = z and z.maxHp,
				tank = f.tank and f.tank.id,
				tankUid = f.tank and f.tank.uid,
			}
		end
	end
	return nil
end

function SS:Destroy()
	running = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
end

return SS
