--!strict
-- Per-type behaviours that extend the generic AI: scream, pounce, spit, toxic, bloat, legs, knockback, ambush, conduct, mimic.
-- Each hook gets a context table: { z, now, ai (service refs), nearest = { player, root, dist, lit, look } }.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Server)

local S = {}

local svc: any = {}
function S.init(services: any)
	svc = services
end

-- Damage over time on a player. Stacks are refreshed, not multiplied.
local dots: { [Player]: { dps: number, untilT: number } } = {}
function S.applyDot(player: Player, dps: number, seconds: number)
	local cur = dots[player]
	local untilT = os.clock() + seconds
	if cur then
		cur.dps, cur.untilT = math.max(cur.dps, dps), math.max(cur.untilT, untilT)
		return
	end
	dots[player] = { dps = dps, untilT = untilT }
	task.spawn(function()
		while dots[player] and os.clock() < dots[player].untilT and player.Parent do
			task.wait(0.5)
			svc.vitals.damage(player, dots[player].dps * 0.5, nil, "dot")
		end
		dots[player] = nil
	end)
end

local function slow(player: Player, mult: number, seconds: number)
	player:SetAttribute("SpeedMult", mult)
	svc.vitals.recalc(player)
	task.delay(seconds, function()
		if player:GetAttribute("SpeedMult") == mult then
			player:SetAttribute("SpeedMult", 1)
			svc.vitals.recalc(player)
		end
	end)
end

-- Area-denial puddle/cloud: damages players inside every 0.5s; cosmetic particles.
function S.hazard(pos: Vector3, radius: number, dps: number, seconds: number, color: Color3)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.3, radius * 2, radius * 2)
	p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	p.Color, p.Material, p.Transparency = color, Enum.Material.Neon, 0.6
	p.Parent = Workspace:FindFirstChild("Projectiles") or Workspace
	local e = Instance.new("ParticleEmitter")
	e.Rate, e.Lifetime, e.Speed, e.Color =
		12, NumberRange.new(2, 3), NumberRange.new(1, 2), ColorSequence.new(color)
	e.Size = NumberSequence.new(radius * 0.6, radius)
	e.Transparency = NumberSequence.new(0.5, 1)
	e.Parent = p
	task.spawn(function()
		local t = 0
		while t < seconds and p.Parent do
			task.wait(0.5)
			t += 0.5
			for _, pl in game:GetService("Players"):GetPlayers() do
				local root = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and (root.Position - pos).Magnitude <= radius then
					svc.vitals.damage(pl, dps * 0.5, pos, "hazard")
				end
			end
		end
		p:Destroy()
	end)
end

-- Called when a zombie lands an attack on `player`. Returns extra damage multiplier.
function S.onHit(z: any, player: Player, root: BasePart)
	local sp = z.cfg.special
	if sp == "toxic" then
		S.applyDot(player, 5, 5)
	elseif sp == "legs" then
		slow(player, 0.55, 3)
	elseif sp == "knockback" then
		local dir = (root.Position - z.root.Position) * Vector3.new(1, 0, 1)
		if dir.Magnitude > 0.1 then
			root.AssemblyLinearVelocity = dir.Unit * 55 + Vector3.new(0, 25, 0)
		end
	end
end

function S.onDeath(z: any)
	local sp = z.cfg.special
	local pos = z.root.Position
	if sp == "bloat" then
		S.hazard(pos, z.cfg.cloudRadius, z.cfg.cloudDps, 8, Color3.fromRGB(110, 170, 60))
		-- chain reaction: damages nearby infected (other Bloaters will burst in turn)
		svc.combat.area(pos, z.cfg.cloudRadius, 140, { ignoreLos = true, pos = pos, weapon = "BLOAT" })
	elseif sp == "toxic" then
		S.hazard(pos, 6, 4, 5, Color3.fromRGB(110, 170, 60))
	end
end

-- Returns true if the special hook took control of the zombie this tick (generic AI skips movement/attack).
function S.update(z: any, ctx: any): boolean
	local sp = z.cfg.special
	local now = ctx.now
	local near = ctx.nearest
	if sp == "scream" then
		if near and ctx.sees and now >= (z.extra.screamReady or 0) and near.dist < 90 then
			z.extra.screamReady = now + 12
			z.busyUntil = now + 1.1
			z.model:SetAttribute("Telegraph", "scream")
			svc.noise.emit(z.root.Position, 140, z.model)
			for _, other in svc.zombies.all() do
				if
					other ~= z
					and other.state ~= "Dead"
					and (other.root.Position - z.root.Position).Magnitude < 120
				then
					other.noisePos, other.noiseT = near.root.Position, now
					if other.state == "Idle" or other.state == "Wander" then
						other.target = near.player
						other.lastSeenT = now
					end
				end
			end
			task.delay(1.1, function()
				z.model:SetAttribute("Telegraph", nil)
			end)
			return true
		end
		z.fleeing = near ~= nil and near.dist < 18 and ctx.sees
	elseif sp == "pounce" then
		if
			near
			and ctx.sees
			and near.dist > 9
			and near.dist < 30
			and now >= (z.extra.pounceReady or 0)
			and z.state == "Chase"
		then
			z.extra.pounceReady = now + z.cfg.pounceCd
			z.busyUntil = now + 1.3
			z.hum:MoveTo(z.root.Position)
			z.model:SetAttribute("Telegraph", "pounce")
			local target = near
			task.delay(0.7, function()
				z.model:SetAttribute("Telegraph", nil)
				if z.state == "Dead" then
					return
				end
				local dir = (target.root.Position + Vector3.new(0, 2, 0) - z.root.Position)
				z.root.AssemblyLinearVelocity = dir.Unit * math.min(dir.Magnitude * 2.2, 70)
					+ Vector3.new(0, 28, 0)
				task.delay(0.55, function()
					if
						z.state ~= "Dead"
						and target.root.Parent
						and (target.root.Position - z.root.Position).Magnitude < 7
					then
						svc.vitals.damage(target.player, z.cfg.damage * 1.2, z.root.Position, "zombie")
					end
				end)
			end)
			return true
		end
	elseif sp == "spit" then
		if
			near
			and ctx.sees
			and near.dist < z.cfg.attackRange
			and near.dist > 8
			and now >= z.attackReadyT
		then
			z.attackReadyT = now + z.cfg.attackCd
			z.busyUntil = now + 0.9
			z.hum:MoveTo(z.root.Position)
			z.model:SetAttribute("Telegraph", "spit")
			local aim = near.root.Position
			task.delay(0.5, function()
				z.model:SetAttribute("Telegraph", nil)
				if z.state ~= "Dead" then
					S.hazard(
						Vector3.new(aim.X, aim.Y - 2.8, aim.Z),
						5,
						z.cfg.poolDps,
						7,
						Color3.fromRGB(150, 220, 60)
					)
				end
			end)
			return true
		end
	elseif sp == "ambush" then
		if not near then
			return false
		end
		local toZ = (z.root.Position - near.root.Position)
		local facing = near.look and near.look:Dot(toZ.Unit) or 0
		if near.lit and near.dist < 22 then
			z.fleeing = true
			return false
		end
		z.fleeing = false
		if facing > 0.35 and near.dist > 10 and near.dist < 50 then
			-- being watched: circle at the edge instead of charging
			local side = Vector3.new(-toZ.Z, 0, toZ.X).Unit
			z.hum.WalkSpeed = z.cfg.speed * 0.35
			z.hum:MoveTo(z.root.Position + side * 8)
			return true
		end
		z.hum.WalkSpeed = z.cfg.speed
	elseif sp == "conduct" then
		if now >= (z.extra.auraT or 0) then
			z.extra.auraT = now + 1
			for _, other in svc.zombies.all() do
				if
					other ~= z
					and other.state ~= "Dead"
					and (other.root.Position - z.root.Position).Magnitude < z.cfg.auraRadius
				then
					other.buffUntil = now + 2.2
					other.model:SetAttribute("Coordinated", true)
					if other.state == "Idle" or other.state == "Wander" then
						other.noisePos, other.noiseT = z.targetPos or z.root.Position, now
					end
				end
			end
		end
	elseif sp == "mimic" then
		if not z.extra.revealed then
			if near and near.dist < 11 then
				z.extra.revealed = true
				z.model:SetAttribute("Revealed", true)
				z.attackReadyT = now
				return false
			end
			if near and near.dist < 80 and now >= (z.extra.cryReady or 0) then
				z.extra.cryReady = now + 8
				Net.fire(near.player, "MimicCry", z.root.Position)
			end
			z.hum:MoveTo(z.root.Position)
			return true -- stays put pretending to be a survivor
		end
	end
	return false
end

function S.tickBuffs(z: any, now: number)
	if now > z.buffUntil and z.model:GetAttribute("Coordinated") then
		z.model:SetAttribute("Coordinated", nil)
	end
end

return S
