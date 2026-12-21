--!strict
-- Boss encounters. Generic 3-phase machine driven by Config.Zombies[boss].phases (HP thresholds).
-- Abomination (Greywood Mall): charge -> ground slam shockwave -> summon horde, falling-debris arena hazard, weak point (Sac).
-- Iron Juggernaut (Ironworks steel mill): plated tank; charge/slam, furnace vents that erupt around players, calls
-- Brutes in phase 3; plates only break to heavy rounds / vehicles efficiently.
-- Prototype (Choir Chamber, Sub5): blink strikes, Choir pulse (hits anyone with line of sight: use the pillars), Mimic
-- clones, phase 4 overload. Tidecaller (Dawn Protocol, wave 10): slam/charge/vents with falling debris.
-- The Stalker (Blackpine): cloak + ambush on isolated players; flashlights reveal/stun it. The Screamer (Raven Airfield):
-- sonic cone (LOS, disorients + jams compass), glass rain, infected flight crews. Frozen Beast (Frostbite): ice shards,
-- lingering freeze zones (slow), blizzard hazard countered by HeatSource barrels; weak to fire. Leviathan (Deadwater):
-- submerges (near-immune) and resurfaces under a player, tentacle lines, tidal surge (jump to dodge).
-- Quarry Colossus (Ashfall Quarry, E15): charge/slam, telegraphed rockfall on every player in range, calls Brutes.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local PartyLogic = require(Shared.Logic.Party)
local MapData = require(Shared.Logic.MapData)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local EcoBosses = require(script.Parent.Parent.Lib.EcoBosses)
local WeakPoints = require(script.Parent.Parent.Lib.WeakPoints)

local log = Logger.new("Boss")
local Boss = {}
Boss.Deps = {
	"ZombieService",
	"CombatService",
	"VitalsService",
	"NoiseService",
	"InteractService",
	"WorldService",
	"VehicleService",
}
Boss.Defeated = Signal.new() -- (bossId, participants: {Player}, position: Vector3)
Boss.PhaseChanged = Signal.new() -- (bossId, phase)
Boss.Spawned = Signal.new() -- (bossId, zombie) E16: boss reveal scenes (CinematicService)

local zs, combat, vitals, noise, interact, vehicles: any
local active: { [string]: any } = {}

function Boss:Init(all)
	vehicles = all.VehicleService
	zs, combat, vitals, noise, interact =
		all.ZombieService, all.CombatService, all.VitalsService, all.NoiseService, all.InteractService
end

local function playersNear(pos: Vector3, r: number): { { player: Player, root: BasePart } }
	local out = {}
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude <= r then
			table.insert(out, { player = p, root = root })
		end
	end
	return out
end

local function telegraphCircle(pos: Vector3, radius: number, seconds: number)
	local c = Instance.new("Part")
	c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch, c.Shape =
		true, false, false, false, Enum.PartType.Cylinder
	c.Size = Vector3.new(0.2, radius * 2, radius * 2)
	c.CFrame = CFrame.new(pos.X, pos.Y, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	c.Color, c.Material, c.Transparency = Color3.fromRGB(190, 38, 38), Enum.Material.Neon, 0.55
	c.Parent = Workspace:FindFirstChild("Projectiles") or Workspace
	task.delay(seconds, function()
		c:Destroy()
	end)
end

local function ground(pos: Vector3): Vector3
	local hit = Workspace:Raycast(pos + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), combat.rayParams())
	return hit and hit.Position or pos
end

-- Phase E20: bosses call the infected of their own world, also inside a trial arena
local function minion(z: any, typeId: string, pos: Vector3)
	zs.spawn(typeId, pos, { world = z.cfg.world, trial = z.extra.trial })
end

local abilities: { [string]: (any) -> () } = {}

abilities.charge = function(b)
	local z = b.z
	local target = playersNear(z.root.Position, 120)[1]
	if not target then
		return
	end
	z.model:SetAttribute("Telegraph", "charge")
	z.busyUntil = os.clock() + 2.2
	z.hum:MoveTo(z.root.Position)
	task.delay(0.9, function()
		if z.state == "Dead" then
			return
		end
		z.model:SetAttribute("Telegraph", nil)
		local dir = (target.root.Position - z.root.Position) * Vector3.new(1, 0, 1)
		dir = dir.Magnitude > 0.1 and dir.Unit or z.root.CFrame.LookVector
		z.hum.WalkSpeed = 48
		local t = 0
		while t < 1.1 and z.state ~= "Dead" do
			z.hum:MoveTo(z.root.Position + dir * 30)
			for _, p in playersNear(z.root.Position, 7) do
				vitals.damage(p.player, 55, z.root.Position, "boss")
				p.root.AssemblyLinearVelocity = dir * 60 + Vector3.new(0, 30, 0)
			end
			t += 0.1
			task.wait(0.1)
		end
		z.hum.WalkSpeed = z.cfg.speed
	end)
end

abilities.slam = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 2.4
	z.hum:MoveTo(z.root.Position)
	z.model:SetAttribute("Telegraph", "slam")
	local pos = ground(z.root.Position)
	telegraphCircle(pos, 26, 1.2)
	task.delay(1.2, function()
		if z.state == "Dead" then
			return
		end
		z.model:SetAttribute("Telegraph", nil)
		noise.emit(pos, 200, z.model)
		-- shockwave: damage falls off with distance; jumping reduces it (airborne players dodge the ring)
		for _, p in playersNear(pos, 26) do
			local hum = p.player.Character and p.player.Character:FindFirstChildOfClass("Humanoid")
			local air = hum and hum.FloorMaterial == Enum.Material.Air
			vitals.damage(
				p.player,
				(air and 15 or 50) * (1 - (p.root.Position - pos).Magnitude / 40),
				pos,
				"boss"
			)
		end
		Net.fireAll("BossState", "slam", pos)
	end)
end

abilities.summon = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 2
	z.hum:MoveTo(z.root.Position)
	z.model:SetAttribute("Telegraph", "summon")
	noise.emit(z.root.Position, 250, z.model)
	task.delay(1, function()
		z.model:SetAttribute("Telegraph", nil)
		for i = 1, 4 + b.phase * 2 do
			local a = (i / 8) * math.pi * 2
			minion(
				z,
				i % 3 == 0 and "Runner" or "Walker",
				z.root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * 16
			)
		end
	end)
end

-- Arena hazard: debris rings crash down at random player positions (telegraphed).
local function debris(b)
	for _, p in playersNear(b.z.root.Position, 90) do
		local pos = ground(p.root.Position + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6)))
		telegraphCircle(pos, 6, 1.4)
		task.delay(1.4, function()
			for _, q in playersNear(pos, 6) do
				vitals.damage(q.player, 35, pos, "hazard")
			end
		end)
	end
end

-- Furnace vents: telegraphed eruptions under every player in range (Ironworks hazard).
abilities.vents = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 1.6
	z.model:SetAttribute("Telegraph", "vents")
	for _, p in playersNear(z.root.Position, 100) do
		local pos = ground(p.root.Position)
		telegraphCircle(pos, 8, 1.5)
		task.delay(1.5, function()
			Net.fireAll("BossState", "vent", pos)
			for _, q in playersNear(pos, 8) do
				vitals.damage(q.player, 40, pos, "hazard")
			end
		end)
	end
	task.delay(1.5, function()
		z.model:SetAttribute("Telegraph", nil)
	end)
end

abilities.brutes = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 1.5
	noise.emit(z.root.Position, 250, z.model)
	for i = 1, 2 do
		minion(z, "Brute", z.root.Position + Vector3.new(i == 1 and -18 or 18, 0, 0))
	end
end

-- Prototype: blinks behind a player (telegraphed by a flicker), then strikes.
abilities.blink = function(b)
	local z = b.z
	local list = playersNear(z.root.Position, 140)
	if #list == 0 then
		return
	end
	local target = list[math.random(1, #list)]
	z.busyUntil = os.clock() + 1.6
	z.model:SetAttribute("Telegraph", "blink")
	task.delay(0.7, function()
		if z.state == "Dead" or not target.root.Parent then
			return
		end
		z.model:SetAttribute("Telegraph", nil)
		local behind = target.root.CFrame * CFrame.new(0, 0, 6)
		z.root.CFrame = CFrame.lookAt(behind.Position, target.root.Position)
		Net.fireAll("BossState", "blink", behind.Position)
		task.wait(0.35)
		for _, p in playersNear(z.root.Position, 8) do
			vitals.damage(p.player, 40, z.root.Position, "boss")
		end
	end)
end

-- Choir pulse: damages every player with line of sight to the boss. Break LOS behind pillars to survive.
abilities.pulse = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 2.4
	z.hum:MoveTo(z.root.Position)
	z.model:SetAttribute("Telegraph", "pulse")
	Net.fireAll("BossState", "pulseWarn", z.root.Position)
	task.delay(1.8, function()
		if z.state == "Dead" then
			return
		end
		z.model:SetAttribute("Telegraph", nil)
		local origin = z.root.Position + Vector3.new(0, 2, 0)
		local params = combat.rayParams({ z.model })
		for _, p in playersNear(origin, 120) do
			local hit = Workspace:Raycast(origin, p.root.Position - origin, params)
			local exposed = not hit or (hit.Instance:IsDescendantOf(p.player.Character :: Model))
			if exposed then
				vitals.damage(p.player, 45, origin, "boss")
			end
		end
		Net.fireAll("BossState", "pulse", origin)
	end)
end

abilities.clones = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 1.4
	z.model:SetAttribute("Telegraph", "summon")
	task.delay(0.8, function()
		if z.state == "Dead" then
			return
		end
		z.model:SetAttribute("Telegraph", nil)
		for i = 1, 1 + b.phase do
			local a = i / (1 + b.phase) * math.pi * 2
			minion(z, "Mimic", z.root.Position + Vector3.new(math.cos(a) * 12, 0, math.sin(a) * 12))
		end
	end)
end

-- ===== The Stalker (Blackpine): cloaks, ambushes isolated players; flashlights reveal and repel it =====
local function setCloak(z: any, on: boolean)
	z.model:SetAttribute("Cloaked", on)
	for _, d in z.model:GetDescendants() do
		-- E20: the hidden rig boxes under a textured body stay hidden
		local hidden = d:IsA("BasePart") and d.Transparency >= 1 and not d:GetAttribute("BaseTransparency")
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and not hidden then
			if on then
				d:SetAttribute("BaseTransparency", d:GetAttribute("BaseTransparency") or d.Transparency)
				d.Transparency = 0.93
			else
				d.Transparency = d:GetAttribute("BaseTransparency") or 0
			end
		end
	end
	z.entity.armor = on and 0.85 or (z.cfg.armor or 0)
end

-- a lit flashlight pointed at the boss within 45 studs breaks the cloak and staggers it
local function litBy(z: any): Player?
	for _, p in playersNear(z.root.Position, 45) do
		if p.player:GetAttribute("FlashlightOn") == true then
			local to = (z.root.Position - p.root.Position).Unit
			local look = p.root.CFrame.LookVector
			if look:Dot(to) > 0.8 then
				return p.player
			end
		end
	end
	return nil
end

abilities.cloak = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 1
	setCloak(z, true)
	Net.fireAll("BossState", "cloak", z.root.Position)
	b.cloakUntil = os.clock() + 9
end

-- pounces on the player furthest from their squad (isolated players are the prey)
abilities.ambush = function(b)
	local z = b.z
	local list = playersNear(z.root.Position, 150)
	if #list == 0 then
		return
	end
	local prey, best = list[1], -1
	for _, p in list do
		local nearest = math.huge
		for _, q in list do
			if q ~= p then
				nearest = math.min(nearest, (q.root.Position - p.root.Position).Magnitude)
			end
		end
		if nearest > best then
			prey, best = p, nearest
		end
	end
	z.busyUntil = os.clock() + 1.8
	z.model:SetAttribute("Telegraph", "ambush")
	Net.fireAll("BossState", "stalkWarn", prey.root.Position)
	task.delay(0.8, function()
		if z.state == "Dead" or not prey.root.Parent then
			return
		end
		z.model:SetAttribute("Telegraph", nil)
		local side = prey.root.CFrame * CFrame.new(math.random() < 0.5 and -5 or 5, 0, 4)
		z.root.CFrame = CFrame.lookAt(side.Position, prey.root.Position)
		task.wait(0.25)
		setCloak(z, false)
		for _, p in playersNear(z.root.Position, 8) do
			vitals.damage(p.player, best > 30 and 60 or 35, z.root.Position, "boss")
		end
	end)
end

-- phase 2+: the forest howls; Runners close in from the tree line
abilities.howl = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 1.4
	noise.emit(z.root.Position, 300, z.model)
	Net.fireAll("BossState", "howl", z.root.Position)
	for i = 1, 2 + b.phase do
		local a = math.random() * math.pi * 2
		minion(z, "Runner", z.root.Position + Vector3.new(math.cos(a) * 30, 0, math.sin(a) * 30))
	end
end

local function stalkerTick(b)
	local z = b.z
	local lit = litBy(z)
	if z.model:GetAttribute("Cloaked") and (lit or os.clock() > (b.cloakUntil or 0)) then
		setCloak(z, false)
		if lit then
			zs.stun(z, 1.5)
			b.nextAbility = math.max(b.nextAbility, os.clock() + 2.5)
			Net.fireAll("BossState", "revealed", z.root.Position)
		end
	end
end

-- ===== The Screamer (Raven Airfield): sonic cone, shattering glass, infected flight crews =====
local function disorient(player: Player, seconds: number)
	player:SetAttribute("Disoriented", os.clock() + seconds)
	player:SetAttribute("CompassJammed", true)
	task.delay(seconds, function()
		if (player:GetAttribute("Disoriented") or 0) <= os.clock() + 0.05 then
			player:SetAttribute("Disoriented", nil)
			player:SetAttribute("CompassJammed", nil)
		end
	end)
end

-- cone in front of the boss; walls and hard cover block it (raycast LOS)
abilities.sonic = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 2.2
	z.hum:MoveTo(z.root.Position)
	z.model:SetAttribute("Telegraph", "sonic")
	local target = playersNear(z.root.Position, 110)[1]
	local tp = target and target.root.Position
	-- E26: not when the target stands right under it (a zero direction gives a NaN rotation)
	if target and tp and Vector2.new(tp.X - z.root.Position.X, tp.Z - z.root.Position.Z).Magnitude > 0.05 then
		z.root.CFrame = CFrame.lookAt(
			z.root.Position,
			Vector3.new(target.root.Position.X, z.root.Position.Y, target.root.Position.Z)
		)
	end
	Net.fireAll("BossState", "sonicWarn", z.root.Position, z.root.CFrame.LookVector)
	task.delay(1.1, function()
		if z.state == "Dead" then
			return
		end
		z.model:SetAttribute("Telegraph", nil)
		local origin, look = z.root.Position + Vector3.new(0, 3, 0), z.root.CFrame.LookVector
		local params = combat.rayParams({ z.model })
		for _, p in playersNear(origin, 70) do
			local to = p.root.Position - origin
			if look:Dot(to.Unit) > 0.6 then
				local hit = Workspace:Raycast(origin, to, params)
				if not hit or hit.Instance:IsDescendantOf(p.player.Character :: Model) then
					vitals.damage(p.player, 30, origin, "boss")
					disorient(p.player, 4 + b.phase)
				end
			end
		end
		Net.fireAll("BossState", "sonic", origin, look)
	end)
end

-- shattered glass rains down around every player near the boss (telegraphed)
abilities.shatter = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 1.5
	Net.fireAll("BossState", "shatter", z.root.Position)
	for _, p in playersNear(z.root.Position, 90) do
		for _ = 1, 2 do
			local pos = ground(p.root.Position + Vector3.new(math.random(-10, 10), 0, math.random(-10, 10)))
			telegraphCircle(pos, 5, 1.2)
			task.delay(1.2, function()
				for _, q in playersNear(pos, 5) do
					vitals.damage(q.player, 22, pos, "hazard")
				end
			end)
		end
	end
end

abilities.pilots = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 1.6
	z.model:SetAttribute("Telegraph", "summon")
	noise.emit(z.root.Position, 260, z.model)
	task.delay(0.9, function()
		z.model:SetAttribute("Telegraph", nil)
		for i = 1, 3 + b.phase do
			local a = i / (3 + b.phase) * math.pi * 2
			minion(
				z,
				i % 2 == 0 and "Runner" or "Walker",
				z.root.Position + Vector3.new(math.cos(a) * 18, 0, math.sin(a) * 18)
			)
		end
	end)
end

-- ===== The Frozen Beast (Frostbite): ice shards, freeze zones, blizzard; fire melts it =====
local chilled: { [Player]: number } = {}
local function chill(player: Player, seconds: number)
	chilled[player] = math.max(chilled[player] or 0, os.clock() + seconds)
	if not player:GetAttribute("Chilled") then
		player:SetAttribute("Chilled", true)
		vitals.recalc(player)
	end
end

abilities.shards = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 1.8
	z.model:SetAttribute("Telegraph", "shards")
	for _, p in playersNear(z.root.Position, 110) do
		for k = 1, b.phase do
			local lead = p.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1) * (0.4 * k)
			local pos = ground(p.root.Position + lead)
			telegraphCircle(pos, 5, 1.1 + k * 0.25)
			task.delay(1.1 + k * 0.25, function()
				Net.fireAll("BossState", "shard", pos)
				for _, q in playersNear(pos, 5) do
					vitals.damage(q.player, 28, pos, "boss")
					chill(q.player, 3)
				end
			end)
		end
	end
	task.delay(1.2, function()
		z.model:SetAttribute("Telegraph", nil)
	end)
end

-- lingering freeze zones: slow + damage over time while you stand in them
local freezeZones: { { pos: Vector3, r: number, untilT: number } } = {}
abilities.freeze = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 1.6
	local list = playersNear(z.root.Position, 100)
	for i = 1, math.min(#list, 1 + b.phase) do
		local pos = ground(list[i].root.Position)
		telegraphCircle(pos, 12, 1.4)
		task.delay(1.4, function()
			table.insert(freezeZones, { pos = pos, r = 12, untilT = os.clock() + 9 })
			Net.fireAll("BossState", "freezeZone", pos, 12, 9)
		end)
	end
end

-- blizzard: arena-wide cold that hurts anyone not standing near a burning barrel (tag "HeatSource")
local CollectionService = game:GetService("CollectionService")
local function blizzard(b)
	Net.fireAll("BossState", "blizzard", b.z.root.Position, 6)
	for _, p in playersNear(b.z.root.Position, 140) do
		local warm = false
		for _, h in CollectionService:GetTagged("HeatSource") do
			if h:IsA("BasePart") and (h.Position - p.root.Position).Magnitude < 16 then
				warm = true
				break
			end
		end
		if not warm then
			vitals.damage(p.player, 12, b.z.root.Position, "hazard")
			chill(p.player, 4)
		end
	end
end

local function frostTick(_b)
	local now = os.clock()
	for i = #freezeZones, 1, -1 do
		local f = freezeZones[i]
		if now > f.untilT then
			table.remove(freezeZones, i)
		else
			for _, p in playersNear(f.pos, f.r) do
				vitals.damage(p.player, 3, f.pos, "hazard")
				chill(p.player, 1.5)
			end
		end
	end
end

-- ===== Leviathan (Deadwater): submerges (untouchable), tentacle lines, tidal surge =====
abilities.submerge = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 4
	z.model:SetAttribute("Telegraph", "submerge")
	z.model:SetAttribute("Submerged", true)
	z.entity.armor = 0.95
	Net.fireAll("BossState", "submerge", z.root.Position)
	local list = playersNear(z.root.Position, 140)
	task.delay(3, function()
		if z.state == "Dead" then
			return
		end
		local target = list[math.random(1, math.max(#list, 1))]
		if target and target.root.Parent then
			local pos =
				ground(target.root.Position + Vector3.new(math.random(-12, 12), 0, math.random(-12, 12)))
			telegraphCircle(pos, 14, 1)
			task.wait(1)
			z.root.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0))
			for _, p in playersNear(pos, 14) do
				vitals.damage(p.player, 45, pos, "boss")
				p.root.AssemblyLinearVelocity = (p.root.Position - pos).Unit * 50 + Vector3.new(0, 35, 0)
			end
		end
		z.model:SetAttribute("Telegraph", nil)
		z.model:SetAttribute("Submerged", nil)
		z.entity.armor = z.cfg.armor or 0
		Net.fireAll("BossState", "surface", z.root.Position)
	end)
end

-- tentacles erupt in a line toward each player (step sideways to dodge)
abilities.tentacles = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 2
	z.model:SetAttribute("Telegraph", "tentacles")
	for _, p in playersNear(z.root.Position, 110) do
		local from = z.root.Position
		local dir = ((p.root.Position - from) * Vector3.new(1, 0, 1))
		dir = dir.Magnitude > 1 and dir.Unit or Vector3.xAxis
		for k = 1, 6 do
			local pos = ground(from + dir * (k * 9))
			task.delay(0.15 * k, function()
				telegraphCircle(pos, 4, 0.9)
			end)
			task.delay(0.9 + 0.15 * k, function()
				Net.fireAll("BossState", "tentacle", pos)
				for _, q in playersNear(pos, 4.5) do
					vitals.damage(q.player, 30, pos, "boss")
					q.root.AssemblyLinearVelocity = Vector3.new(0, 45, 0)
				end
			end)
		end
	end
	task.delay(1.2, function()
		z.model:SetAttribute("Telegraph", nil)
	end)
end

-- tidal surge: a wave sweeps outward; jump it or take heavy knockback
abilities.surge = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 2.6
	z.hum:MoveTo(z.root.Position)
	local origin = ground(z.root.Position)
	telegraphCircle(origin, 45, 1.5)
	Net.fireAll("BossState", "surgeWarn", origin)
	task.delay(1.5, function()
		if z.state == "Dead" then
			return
		end
		Net.fireAll("BossState", "surge", origin)
		for _, p in playersNear(origin, 45) do
			local hum = p.player.Character and p.player.Character:FindFirstChildOfClass("Humanoid")
			if not (hum and hum.FloorMaterial == Enum.Material.Air) then
				vitals.damage(p.player, 35, origin, "boss")
				p.root.AssemblyLinearVelocity = ((p.root.Position - origin) * Vector3.new(1, 0, 1)).Unit * 70
					+ Vector3.new(0, 20, 0)
			end
		end
	end)
end

-- ===== Prototype phase 4: overload; everything faster, pulses chain =====
-- ===== Phase E15 Quarry Colossus (Ashfall Quarry): rockfall on every player in range (Config.Zombies rockfall) =====
abilities.rockfall = function(b)
	local z = b.z
	local rf = Config.get("Zombies")[b.id].rockfall or Config.get("Zombies").QuarryColossus.rockfall
	z.busyUntil = os.clock() + rf.warn
	z.model:SetAttribute("Telegraph", "rockfall")
	noise.emit(z.root.Position, 220, z.model)
	for _, p in playersNear(z.root.Position, rf.range) do
		local pos = ground(p.root.Position)
		telegraphCircle(pos, rf.radius, rf.warn)
		-- the boulder: visible as it falls so players can read where it lands
		local rock = Instance.new("Part")
		rock.Name = "Boulder"
		rock.Shape = Enum.PartType.Ball
		rock.Size = Vector3.one * rf.boulderSize
		rock.Anchored, rock.CanCollide, rock.CanQuery, rock.CanTouch = true, false, false, false
		rock.Material, rock.Color = Enum.Material.Slate, Color3.fromRGB(110, 100, 90)
		rock.CFrame = CFrame.new(pos + Vector3.new(0, rf.dropHeight, 0))
		rock.Parent = Workspace:FindFirstChild("Projectiles") or Workspace
		TweenService:Create(
			rock,
			TweenInfo.new(rf.warn, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ CFrame = CFrame.new(pos + Vector3.new(0, rf.boulderSize / 2, 0)) }
		):Play()
		task.delay(rf.warn, function()
			Net.fireAll("BossState", "slam", pos)
			for _, q in playersNear(pos, rf.radius) do
				vitals.damage(q.player, rf.damage, pos, "hazard")
			end
			task.delay(3, function()
				rock:Destroy()
			end)
		end)
	end
	task.delay(rf.warn, function()
		z.model:SetAttribute("Telegraph", nil)
	end)
end

abilities.overload = function(b)
	local z = b.z
	z.busyUntil = os.clock() + 3
	Net.fireAll("BossState", "overload", z.root.Position)
	abilities.pulse(b)
	task.delay(2.6, function()
		if z.state ~= "Dead" then
			abilities.slam(b)
		end
	end)
end

-- per-boss ability rotations by phase; hazard = periodic arena hazard from phase 2
local PLANS: { [string]: { plan: { { string } }, hazard: (any) -> (), tick: ((any) -> ())? } } = {
	Abomination = {
		plan = {
			{ "charge", "slam" },
			{ "slam", "charge", "summon" },
			{ "summon", "slam", "charge", "slam" },
		},
		hazard = debris,
	},
	IronJuggernaut = {
		plan = {
			{ "charge", "slam" },
			{ "vents", "charge", "slam" },
			{ "brutes", "vents", "charge", "slam" },
		},
		hazard = abilities.vents,
	},
	Prototype = {
		plan = {
			{ "blink", "slam" },
			{ "pulse", "blink", "clones" },
			{ "pulse", "blink", "slam", "clones", "blink" },
		},
		hazard = abilities.pulse,
	},
	Tidecaller = {
		plan = {
			{ "slam", "charge" },
			{ "summon", "slam", "vents" },
			{ "vents", "charge", "summon", "slam" },
		},
		hazard = debris,
	},
	TheStalker = {
		plan = {
			{ "cloak", "ambush" },
			{ "cloak", "ambush", "howl" },
			{ "cloak", "ambush", "howl", "ambush" },
		},
		hazard = abilities.howl,
		tick = stalkerTick,
	},
	TheScreamer = {
		plan = {
			{ "sonic", "charge" },
			{ "sonic", "shatter", "pilots" },
			{ "sonic", "shatter", "charge", "pilots", "sonic" },
		},
		hazard = abilities.shatter,
	},
	FrozenBeast = {
		plan = {
			{ "shards", "slam" },
			{ "freeze", "shards", "charge" },
			{ "freeze", "shards", "slam", "shards" },
		},
		hazard = blizzard,
		tick = frostTick,
	},
	QuarryColossus = {
		plan = {
			{ "charge", "slam" },
			{ "rockfall", "charge", "slam" },
			{ "rockfall", "brutes", "slam", "rockfall", "charge" },
		},
		hazard = debris,
	},
	Leviathan = {
		plan = {
			{ "tentacles", "surge" },
			{ "submerge", "tentacles", "summon" },
			{ "submerge", "surge", "tentacles", "summon" },
		},
		hazard = abilities.tentacles,
	},
}
-- Prototype phase 4 (overload) at 25% HP
table.insert(PLANS.Prototype.plan, { "overload", "blink", "clones", "pulse", "blink" })
-- interactable id -> boss and spawn offset from the interact part
-- Phase E23: WorldProgressionService decides whether a player may open a final boss's door (the world's other
-- required missions first); open by default
local gate: (Player, string) -> boolean = function(_player: Player, _bossId: string): boolean
	return true
end
function Boss.setGate(fn: (Player, string) -> boolean)
	gate = fn
end

local ARENAS: { [string]: { boss: string, offset: Vector3 } } = {
	BossArena = { boss = "Abomination", offset = Vector3.new(0, 0, 40) },
	JuggernautArena = { boss = "IronJuggernaut", offset = Vector3.new(0, 0, -40) },
	ChoirChamber = { boss = "Prototype", offset = Vector3.new(0, 1, 40) },
	StalkerDen = { boss = "TheStalker", offset = Vector3.new(0, 0, 35) },
	ScreamerHangar = { boss = "TheScreamer", offset = Vector3.new(0, 0, -45) },
	BeastLair = { boss = "FrozenBeast", offset = Vector3.new(0, 0, 45) },
	LeviathanDock = { boss = "Leviathan", offset = Vector3.new(0, 0, 50) },
	CrusherPit = { boss = "QuarryColossus", offset = Vector3.new(0, 0, 80) }, -- Phase E15
	-- Phase E21: worlds 8-10 in their own regions (the interact sits on the building's north side)
	IronBunker = { boss = "GeneralIronclad", offset = Vector3.new(0, 0, 40) },
	ReactorCore = { boss = "Meltdown", offset = Vector3.new(0, 0, 40) },
	DepotTunnel = { boss = "TunnelMaw", offset = Vector3.new(0, 0, 40) },
	-- Phase E26: worlds 12-14
	ReaperBarn = { boss = "HollowReaper", offset = Vector3.new(0, 0, 40) },
	GenesisVault = { boss = "PatientGenesis", offset = Vector3.new(0, 0, 40) },
	TyrantPerch = { boss = "StormTyrant", offset = Vector3.new(0, 1, 30) },
	-- Phase E28: worlds 15-17
	DynamoCore = { boss = "TheDynamo", offset = Vector3.new(0, 0, 40) },
	SolitaryGate = { boss = "WardenZero", offset = Vector3.new(0, 0, 40) },
	AbyssGate = { boss = "AbyssalKing", offset = Vector3.new(0, 0, 45) },
	-- Phase E29: the final world: Eclipse in the shadow lab, The Origin in the crater behind its spire
	EclipseChamber = { boss = "Eclipse", offset = Vector3.new(0, 0, 40) },
	OriginGate = { boss = "TheOrigin", offset = Vector3.new(0, 0, 60) },
}
Boss.PLANS = PLANS
Boss.ARENAS = ARENAS -- E39: read by the Studio mission test bot (which lair prompt starts which boss)

-- E39: the live boss record of this boss id (nil when it is not up)
function Boss.activeOf(bossId: string): any?
	return active[bossId]
end

-- trial = id of the Proving Ground run that owns this boss (nil in the open world)
function Boss.spawn(bossId: string, position: Vector3, trial: number?): any?
	if active[bossId] then
		return active[bossId]
	end
	local z = zs.spawn(bossId, position, { exact = true, trial = trial })
	if not z then
		return nil
	end
	local b = {
		id = bossId,
		z = z,
		phase = 1,
		nextAbility = os.clock() + 4,
		step = 0,
		nextDebris = os.clock() + 10,
		participants = {} :: { [Player]: boolean },
		expose = nil :: any,
		weak = nil :: any, -- E25 weak points (Lib/WeakPoints)
		lastGround = nil :: Vector3?, -- E25 fall guard
		base = MapData.altitudeAt(position.X, position.Z), -- E26: ground height where it spawned
		slow = 1, -- E25 walk speed multiplier from broken "slow" weak points
		cooldownMult = 1, -- E33 party-size scaling of the rest between attacks
	}
	-- E20: a short weak window in which the boss takes extra damage (Config/Ecosystems.exposed)
	b.expose = function(seconds: number)
		if z.state == "Dead" then
			return
		end
		z.model:SetAttribute("Exposed", true)
		z.busyUntil = math.max(z.busyUntil, os.clock() + seconds)
		z.hum:MoveTo(z.root.Position)
		Net.fireAll("BossState", "exposed", z.root.Position, seconds)
		task.delay(seconds, function()
			z.model:SetAttribute("Exposed", nil)
		end)
	end
	b.weak = WeakPoints.attach(z, bossId)
	-- E33: a boss for a bigger team: more health, shorter rests between attacks, a few extra infected at its side
	-- (Config/Party.scaling; never a straight "x players")
	local team = zs.teamNear(position)
	local sc = PartyLogic.scale(Config.get("Party").scaling, team)
	z.maxHp *= sc.bossHp
	z.hp = z.maxHp
	b.cooldownMult = sc.bossCooldown
	z.model:SetAttribute("TeamScale", team)
	for i = 1, math.floor(sc.bossAdds) do
		local a = (i / math.max(sc.bossAdds, 1)) * math.pi * 2
		zs.spawn("Walker", position + Vector3.new(math.cos(a) * 14, 0, math.sin(a) * 14))
	end
	active[bossId] = b
	z.extra.noAlertHorde = true
	z.model:SetAttribute("Boss", bossId)
	-- E30a: the boss's own colour (Config/BossLook): an outline around its body and a glow from its chest
	local look = Config.get("BossLook")
	local own = look.looks[bossId]
	if own then
		local color = Color3.fromRGB(own.aura[1], own.aura[2], own.aura[3])
		local hl = Instance.new("Highlight")
		hl.Name = "BossAura"
		hl.FillColor, hl.OutlineColor = color, color
		hl.FillTransparency, hl.OutlineTransparency =
			look.outline.fillTransparency, look.outline.outlineTransparency
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = z.model
		local glow = Instance.new("PointLight")
		glow.Name = "BossGlow"
		glow.Color, glow.Range, glow.Brightness = color, look.glow.range, look.glow.brightness
		glow.Parent = z.root
		z.model:SetAttribute("BossAura", color)
	end
	Net.fireAll("BossState", "spawn", bossId)
	Boss.Spawned:Fire(bossId, z)
	log:info("%s spawned", bossId)
	return b
end

-- Removes a boss without a kill (a failed trial).
function Boss.dismiss(bossId: string)
	local b = active[bossId]
	if b then
		active[bossId] = nil
		WeakPoints.release(b.weak)
		zs.despawn(b.z)
		Net.fireAll("BossState", "defeated", bossId)
	end
end

-- E25: a weak point broke: its effect, and the squad is told
local function weakBroken(b: any, node: any)
	local kit = Config.get("BossKit")
	local z = b.z
	local now = os.clock()
	if node.effect == "stagger" then
		zs.stun(z, kit.staggerSeconds)
	elseif node.effect == "silence" then
		z.busyUntil = math.max(z.busyUntil, now + kit.silenceSeconds)
		b.nextAbility = math.max(b.nextAbility, now + kit.silenceSeconds)
	elseif node.effect == "expose" then
		b.expose(Config.get("Ecosystems").exposeSeconds)
	elseif node.effect == "strip" then
		z.entity.armor *= kit.stripArmor
	elseif node.effect == "slow" then
		b.slow *= kit.slowSpeed
		z.hum.WalkSpeed *= kit.slowSpeed
	end
	local left = WeakPoints.left(b.weak)
	z.model:SetAttribute("WeakLeft", left)
	Net.fireAll("BossState", "weak", b.id, node.name, left)
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if b.participants[p] or (root and (root.Position - z.root.Position).Magnitude < 200) then
			Net.fire(
				p,
				"Notify",
				"boss.weakBroken",
				{ boss = "zombie." .. b.id, effect = "boss.effect." .. node.effect, left = left }
			)
		end
	end
end

-- E30a: the body textures of every creature art model, for clients to preload (ArtPreloadController);
-- read from the project's own ArtLibrary, no ids typed here
local function publishArt()
	local lib = game:GetService("ServerStorage"):FindFirstChild("ArtLibrary")
	local folder = lib and lib:FindFirstChild("Creatures")
	if not folder then
		return
	end
	local seen: { [string]: boolean } = {}
	local list: { string } = {}
	for _, d in folder:GetDescendants() do
		if d:IsA("MeshPart") then
			-- textures only: PreloadAsync reads a bare id string as an image, so mesh ids logged
			-- "Asset type does not match" for every mesh (E35 fix); meshes load when the creature spawns
			local id = d.TextureID
			if id ~= "" and not seen[id] then
				seen[id] = true
				table.insert(list, id)
			end
		end
	end
	ReplicatedStorage:SetAttribute("ArtPreload", table.concat(list, ","))
end

function Boss:Start()
	publishArt()
	zs.WeakFilter = function(z: any, amount: number, info: any): number
		local b = active[z.type]
		if not b or b.z ~= z or not b.weak then
			return amount
		end
		local dealt, broke = WeakPoints.filter(b.weak, amount, info)
		if broke then
			weakBroken(b, broke)
		end
		return dealt
	end
	EcoBosses.install(abilities, PLANS, {
		vitals = vitals,
		zombies = zs,
		combat = combat,
		noise = noise,
		vehicles = vehicles,
	})
	-- encounter triggers from arena interactables
	interact.Interacted:Connect(function(player: Player, id: string, part: BasePart)
		local arena = ARENAS[id]
		if arena and not active[arena.boss] and gate(player, arena.boss) then
			Boss.spawn(arena.boss, part.Position + arena.offset)
		end
	end)
	combat.Damaged:Connect(function(entity, _, info)
		for _, b in active do
			if entity.model == b.z.model and info and info.player then
				b.participants[info.player] = true
			end
		end
	end)
	zs.Died:Connect(function(z)
		local b = active[z.type]
		if b and b.z == z then
			active[z.type] = nil
			WeakPoints.release(b.weak)
			local list = {}
			for p in b.participants do
				table.insert(list, p)
			end
			Net.fireAll("BossState", "defeated", z.type)
			Boss.Defeated:Fire(z.type, list, z.root.Position) -- E24: where it fell (boss_down scene)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local now = os.clock()
			for p, t in chilled do
				if now > t or not p.Parent then
					chilled[p] = nil
					if p.Parent then
						p:SetAttribute("Chilled", nil)
						vitals.recalc(p)
					end
				end
			end
			for id, b in active do
				local z = b.z
				if z.state == "Dead" then
					continue
				end
				-- E26 safety net: a boss whose body is gone (removed by the engine) can never be hit again; clear it
				-- so the encounter can be started again instead of blocking it forever
				if not z.root.Parent then
					log:warn("%s lost its body; encounter reset", id)
					active[id] = nil
					WeakPoints.release(b.weak)
					zs.despawn(z)
					Net.fireAll("BossState", "defeated", id)
					continue
				end
				-- E25: a boss knocked or dropped through the floor is put back on its last ground spot before the
				-- engine destroys its parts below the world (that left a living boss with no body, unkillable)
				local guard = Config.get("BossKit").fallGuard
				local y = z.root.Position.Y - b.base -- E26: measured from the ground it spawned on (a sky region's)
				if y > guard.minY and y < guard.maxY then
					b.lastGround = z.root.Position
				elseif b.lastGround and z.root.Parent then
					log:warn("%s fell to y=%.0f; put back", id, y)
					z.root.AssemblyLinearVelocity = Vector3.zero
					z.root.CFrame = CFrame.new(b.lastGround + Vector3.new(0, guard.lift, 0))
						* z.root.CFrame.Rotation
				end
				local frac = z.hp / z.maxHp
				local phases = z.cfg.phases
				local phase = 1
				for i = 2, #phases do
					if frac <= phases[i] then
						phase = i
					end
				end
				if phase ~= b.phase then
					b.phase, b.step = phase, 0
					z.hum.WalkSpeed = z.cfg.speed * (1 + 0.2 * (phase - 1)) * b.slow
					z.model:SetAttribute("Phase", phase)
					Boss.PhaseChanged:Fire(id, phase)
					Net.fireAll("BossState", "phase", id, phase)
					-- E25: the final boss taunts on every phase
					local kit = Config.get("BossKit").kits[id]
					if kit and kit.phaseLines and phase <= kit.phaseLines then
						for p in b.participants do
							Net.fire(p, "Notify", "boss.phase." .. id .. "." .. phase)
						end
					end
				end
				if now >= b.nextAbility and now >= z.busyUntil and #playersNear(z.root.Position, 130) > 0 then
					local plan = (PLANS[id] or PLANS.Abomination).plan[math.min(
						b.phase,
						#(PLANS[id] or PLANS.Abomination).plan
					)]
					b.step = b.step % #plan + 1
					abilities[plan[b.step]](b)
					local rest = math.max(4 - b.phase * 0.7, 1.8) + 2
					-- E20: after a full rotation the boss is spent and open to damage for a moment
					if b.step == #plan and plan[b.step] ~= "cocoon" then
						local eco = Config.get("Ecosystems")
						local secs = eco.exposeSeconds
						rest += secs + eco.exposeDelay
						task.delay(math.max(z.busyUntil - now, 0) + eco.exposeDelay, b.expose, secs)
					end
					b.nextAbility = math.max(now + rest * (b.cooldownMult or 1), z.busyUntil + 0.8)
				end
				local def = PLANS[id] or PLANS.Abomination
				if def.tick then
					def.tick(b)
				end
				if b.phase >= 2 and now >= b.nextDebris then
					b.nextDebris = now + 7
					(PLANS[id] or PLANS.Abomination).hazard(b)
				end
				Net.fireAll("BossState", "hp", id, frac)
			end
		end
	end)
end

return Boss
