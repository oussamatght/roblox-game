--!strict
-- Throwables, launcher projectiles, consumables and deployables. All server-simulated; client only sends intent.
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local Perks = require(Shared.Logic.Perks)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)

local Items = {}
Items.Deps = { "CombatService", "InventoryService", "NoiseService", "VitalsService" }
Items.BeaconLanded = Signal.new() -- (position, player)
Items.Used = Signal.new() -- (player, itemId)

local combat, inv, noise, vitals: any
local folder: Folder
local projectiles: { any } = {}
local useUntil: { [Player]: number } = {}
local throwCooldown: { [Player]: number } = {}

function Items:Init(all)
	combat, inv, noise, vitals = all.CombatService, all.InventoryService, all.NoiseService, all.VitalsService
	folder = Instance.new("Folder")
	folder.Name = "Projectiles"
	folder.Parent = Workspace
end

local function visualBlast(pos: Vector3, radius: number)
	local ex = Instance.new("Explosion")
	ex.Position, ex.BlastRadius, ex.BlastPressure, ex.DestroyJointRadiusPercent =
		pos, math.min(radius, 12), 0, 0
	ex.ExplosionType = Enum.ExplosionType.NoCraters
	ex.Parent = Workspace
end

local function sphere(pos: Vector3, size: number, color: Color3): Part
	local p = Instance.new("Part")
	p.Shape, p.Size, p.Color, p.Material = Enum.PartType.Ball, Vector3.one * size, color, Enum.Material.Metal
	p.Position, p.CanCollide, p.CanTouch = pos, true, false
	p.Parent = folder
	return p
end

function Items.explode(pos: Vector3, radius: number, damage: number, info: any)
	-- Phase E11 fix: grenades/launcher rounds are explosive (mission nests and Black Ledger units take full/extra damage)
	info.explosive = true
	visualBlast(pos, radius)
	combat.area(pos, radius, damage, info)
	noise.emit(pos, radius * 8, nil)
	-- hurt players in range too (friendly fire is off: only the thrower takes reduced self-damage)
	local thrower: Player? = info.player
	if thrower and thrower.Character then
		local root = thrower.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude < radius * 0.6 then
			vitals.damage(thrower, damage * 0.25, pos, "self")
		end
	end
end

local function detonate(player: Player, itemId: string, cfg: any, pos: Vector3)
	if cfg.kind == "grenade" then
		Items.explode(pos, cfg.radius, cfg.damage, { player = player, weapon = itemId, pos = pos })
	elseif cfg.kind == "stun" then
		visualBlast(pos, 6)
		for _, e in combat.nearby(pos, cfg.radius) do
			if e.stun then
				e.stun(cfg.stun)
			end
		end
		noise.emit(pos, cfg.noise, nil)
	elseif cfg.kind == "smoke" then
		local s = sphere(pos, 1, Color3.fromRGB(180, 180, 180))
		s.Anchored, s.CanCollide, s.Transparency = true, false, 1
		local pe = Instance.new("ParticleEmitter")
		pe.Rate, pe.Lifetime, pe.Speed = 40, NumberRange.new(6, 9), NumberRange.new(2, 5)
		pe.Size = NumberSequence.new(8, 18)
		pe.Transparency = NumberSequence.new(0.2, 1)
		pe.Color = ColorSequence.new(Color3.fromRGB(170, 170, 170))
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Parent = s
		s:SetAttribute("SmokeRadius", cfg.radius)
		game:GetService("CollectionService"):AddTag(s, "Smoke")
		task.delay(cfg.duration, function()
			s:Destroy()
		end)
	elseif cfg.kind == "decoy" then
		local s = sphere(pos, 1, Color3.fromRGB(235, 160, 30))
		s.Anchored = true
		local t = 0
		task.spawn(function()
			while s.Parent and t < cfg.duration do
				noise.emit(s.Position, cfg.radius, s)
				t += 1
				task.wait(1)
			end
			s:Destroy()
		end)
	end
end

-- Phase E56: a flare burns while it flies, bounces and lies there; its hiss draws the infected a few times
local function burn(p: Part, cfg: any)
	local color = Color3.fromRGB(cfg.light.color[1], cfg.light.color[2], cfg.light.color[3])
	p.Name, p.Color, p.Material = "Flare", color, Enum.Material.Neon
	-- a stick, not a ball: it stays about where it lands
	p.Shape, p.Size = Enum.PartType.Block, Vector3.new(0.28, 0.28, 1.2)
	p.CustomPhysicalProperties = PhysicalProperties.new(2, 1.6, 0.15, 10, 10)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, cfg.light.range, cfg.light.brightness, true
	l.Parent = p
	local pe = Instance.new("ParticleEmitter")
	pe.Rate, pe.Lifetime, pe.Speed = 45, NumberRange.new(0.25, 0.7), NumberRange.new(5, 11)
	pe.Size, pe.Transparency = NumberSequence.new(0.35, 0), NumberSequence.new(0, 1)
	pe.Color, pe.LightEmission = ColorSequence.new(Color3.fromRGB(255, 220, 170), color), 1
	pe.Acceleration, pe.SpreadAngle = Vector3.new(0, -14, 0), Vector2.new(50, 50)
	pe.Parent = p
	p:AddTag("Flare")
	task.spawn(function()
		for _ = 1, cfg.calls do
			task.wait(cfg.callEvery / 4)
			if not p.Parent then
				return
			end
			noise.emit(p.Position, cfg.noise, p)
			task.wait(cfg.callEvery * 3 / 4)
		end
	end)
	task.delay(cfg.duration, function()
		pe.Enabled, l.Enabled = false, false
		task.wait(1)
		p:Destroy()
	end)
end

-- Thrown grenade: server physics body + fuse.
local function throw(player: Player, itemId: string, dir: Vector3)
	local cfg = Config.get("Items")[itemId]
	local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
	if not cfg or not head or not cfg.throwSpeed or (throwCooldown[player] or 0) > os.clock() then
		return
	end
	if not inv.takeItem(player, itemId) then
		return
	end
	throwCooldown[player] = os.clock() + 0.8
	local p = sphere(head.Position + dir * 2.5, 0.8, Color3.fromRGB(75, 83, 32))
	p.AssemblyLinearVelocity = dir * cfg.throwSpeed + Vector3.new(0, 14, 0)
	p:SetNetworkOwner(nil)
	if cfg.kind == "flare" then
		burn(p, cfg)
		return
	end
	task.delay(cfg.fuse, function()
		if p.Parent then
			local pos = p.Position
			p:Destroy()
			detonate(player, itemId, cfg, pos)
		end
	end)
end

-- Launcher-class weapon projectile (Thunderclap rocket, Beacon flare): stepped by raycast so it cannot tunnel.
function Items.launch(player: Player, weaponId: string, cfg: any, origin: Vector3, dir: Vector3)
	local part = sphere(
		origin + dir * 3,
		0.9,
		weaponId == "BEACON" and Color3.fromRGB(190, 38, 38) or Color3.fromRGB(235, 160, 30)
	)
	part.Anchored, part.CanCollide = true, false
	table.insert(projectiles, {
		part = part,
		vel = dir * (weaponId == "BEACON" and 90 or 150),
		player = player,
		weaponId = weaponId,
		cfg = cfg,
		life = 6,
	})
end

local function stepProjectiles(dt: number)
	if #projectiles == 0 then
		return -- E38 perf: rayParams() rebuilt its filter every frame with nothing in flight (~9 ms/s idle)
	end
	local params = combat.rayParams()
	for i = #projectiles, 1, -1 do
		local pr = projectiles[i]
		pr.life -= dt
		pr.vel += Vector3.new(0, pr.weaponId == "BEACON" and -35 or -4, 0) * dt
		local from = pr.part.Position
		local step = pr.vel * dt
		local hit = Workspace:Raycast(from, step, params)
		local ent = combat.rayEntities(from, step.Unit, step.Magnitude, Workspace:GetServerTimeNow())
		if hit or ent or pr.life <= 0 then
			local pos = hit and hit.Position or from + step
			pr.part:Destroy()
			table.remove(projectiles, i)
			if pr.weaponId == "BEACON" then
				Items.BeaconLanded:Fire(pos, pr.player)
				local flare = sphere(pos, 1, Color3.fromRGB(190, 38, 38))
				flare.Anchored, flare.Material = true, Enum.Material.Neon
				local l = Instance.new("PointLight")
				l.Color, l.Range, l.Brightness = Color3.fromRGB(255, 60, 60), 40, 3
				l.Parent = flare
				task.delay(30, function()
					flare:Destroy()
				end)
			else
				Items.explode(pos, 14, pr.cfg.damage, { player = pr.player, weapon = pr.weaponId, pos = pos })
			end
		else
			pr.part.Position = from + step
		end
	end
end

-- Consumables and deployables. Duration is enforced server-side; the client only shows the progress bar.
local function useItem(player: Player, itemId: string)
	local cfg = Config.get("Items")[itemId]
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not cfg or not hum or hum.Health <= 0 or (useUntil[player] or 0) > os.clock() then
		return
	end
	local kind = cfg.kind
	if
		kind == "grenade"
		or kind == "stun"
		or kind == "smoke"
		or kind == "decoy"
		or kind == "flare"
		or kind == "selfrevive"
		or kind == "material"
	then
		return -- thrown via Throw / consumed by ReviveService / crafting materials (ShopService)
	end
	local st = inv.get(player)
	if not st or (st.items[itemId] or 0) <= 0 then
		return
	end
	local dur = (cfg.time or 0.5) * (player:GetAttribute("UseTimeMult") or 1)
	useUntil[player] = os.clock() + dur
	task.delay(dur, function()
		if hum.Health <= 0 or not inv.takeItem(player, itemId) then
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if kind == "heal" then
			vitals.heal(player, cfg.heal * Perks.mult(player, "HealMult"))
		elseif kind == "armor" then
			vitals.addArmor(player, cfg.armor)
		elseif kind == "buff" then
			player:SetAttribute("SpeedMult", cfg.speed)
			vitals.recalc(player)
			task.delay(cfg.duration, function()
				player:SetAttribute("SpeedMult", 1)
				vitals.recalc(player)
			end)
		elseif kind == "sentry" and root then
			Items.deploySentry(player, root.CFrame * CFrame.new(0, 0, -4).Position, cfg)
		elseif kind == "barricade" and root then
			local b = Instance.new("Part")
			b.Size, b.Anchored, b.Material, b.Color =
				Vector3.new(10, 6, 1.2), true, Enum.Material.Wood, Color3.fromRGB(110, 80, 52)
			b.CFrame = CFrame.new(
				root.Position + root.CFrame.LookVector * 6 + Vector3.new(0, 2, 0),
				root.Position + root.CFrame.LookVector * 7 + Vector3.new(0, 2, 0)
			)
			b.Parent = folder
			b:SetAttribute("Health", cfg.hp)
			game:GetService("CollectionService"):AddTag(b, "Barricade")
		elseif kind == "beacon" and root then
			Items.BeaconLanded:Fire(root.Position, player)
		end
		Items.Used:Fire(player, itemId)
	end)
end

function Items.deploySentry(owner: Player, pos: Vector3, cfg: any)
	local base = sphere(pos + Vector3.new(0, 1, 0), 2, Color3.fromRGB(50, 55, 60))
	base.Anchored, base.Shape = true, Enum.PartType.Block
	base.Size = Vector3.new(2, 2, 2)
	local sentryMult = Perks.mult(owner, "SentryMult")
	local expire = os.clock() + cfg.duration * sentryMult
	local hp = cfg.hp * sentryMult
	local model = Instance.new("Model")
	model.Name = "Sentry"
	base.Parent = model
	model.PrimaryPart = base
	model.Parent = folder
	local entity = combat.register({
		model = model,
		root = base,
		kind = "deployable",
		radius = 1.2,
		height = 2,
		headY = 1,
		alive = function()
			return hp > 0 and base.Parent ~= nil
		end,
		takeDamage = function(a)
			hp -= a
			return hp <= 0
		end,
		immuneInSafe = false,
	})
	task.spawn(function()
		local params = combat.rayParams()
		while base.Parent and os.clock() < expire and hp > 0 do
			task.wait(60 / cfg.rpm * 3)
			local best, bd = nil, cfg.range
			for _, e in combat.nearby(base.Position, cfg.range) do
				if e.kind ~= "deployable" and e.kind ~= "target" then
					local d = (e.root.Position - base.Position).Magnitude
					if
						d < bd
						and not Workspace:Raycast(base.Position, e.root.Position - base.Position, params)
					then
						best, bd = e, d
					end
				end
			end
			if best then
				combat.damage(
					best,
					cfg.damage * 3,
					{ player = owner, weapon = "SENTRY", pos = base.Position }
				)
				noise.emit(base.Position, 80, base)
			end
		end
		combat.unregister(entity)
		if base.Parent then
			base.Parent:Destroy()
		end
	end)
end

function Items:Start()
	RunService.Heartbeat:Connect(Profile.wrap("S/ItemProjectiles", stepProjectiles))
	Net.on("Throw", function(player, itemId, dir)
		throw(player, itemId, dir)
	end)
	Net.on("UseItem", useItem)
	Players.PlayerRemoving:Connect(function(p)
		useUntil[p], throwCooldown[p] = nil, nil
	end)
end

return Items
