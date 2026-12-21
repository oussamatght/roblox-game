--!strict
-- Phase E16 "more fun" (Config.Mayhem): exploding fuel barrels with chain reactions, kill streaks and multi-kills with
-- bonus credits, power-up drops (ammo / bounty / airstrike / medic), the rare golden runner that flees and escapes,
-- silly hats on some infected, and bodies flung by explosions. Server authoritative: clients only get "Mayhem"
-- events to draw banners and effects (MayhemController); pick-ups are proximity checks on the server.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Mayhem")
local Mayhem = {}
Mayhem.Deps = {
	"CombatService",
	"ZombieService",
	"EconomyService",
	"ProgressionService",
	"AmmoService",
	"InventoryService",
	"VitalsService",
	"SurvivalService",
	"ZoneService",
	"DataService",
	"WorldService",
}

local combat, zs, econ, prog, ammo, inv, vitals, survival, zones, data: any
local rng = Random.new()
local folder: Folder

function Mayhem:Init(all)
	combat, zs, econ, prog, ammo, inv, vitals, survival, zones, data =
		all.CombatService,
		all.ZombieService,
		all.EconomyService,
		all.ProgressionService,
		all.AmmoService,
		all.InventoryService,
		all.VitalsService,
		all.SurvivalService,
		all.ZoneService,
		all.DataService
end

local function cfg(): any
	return Config.get("Mayhem")
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function groundAt(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { folder }
	local zf = Workspace:FindFirstChild("Zombies")
	if zf then
		table.insert(ignore, zf)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -60, 0), params)
	return hit and hit.Position or Vector3.new(pos.X, 0, pos.Z)
end

-- pays a kill that no weapon service pays (barrels, airstrikes)
local function payKill(player: Player, e: any)
	local p = data.get(player)
	if not p or not e.rewards then
		return
	end
	p.stats.kills += 1
	prog.addXp(player, e.rewards.xp, "kill")
	econ.add(player, "credits", e.rewards.credits, "kill")
end

-- explosion: infected + barrels take area damage, players nearby get hurt (falls off with distance)
local function blast(pos: Vector3, radius: number, damage: number, playerDamage: number, info: any)
	Net.fireAll("Mayhem", "boom", pos, radius)
	combat.area(pos, radius, damage, info)
	if playerDamage > 0 then
		for _, p in Players:GetPlayers() do
			local r = rootOf(p)
			if r then
				local d = (r.Position - pos).Magnitude
				if d < radius then
					vitals.damage(p, playerDamage * (1 - 0.6 * d / radius), pos, "explosion")
				end
			end
		end
	end
end

---------------------------------------------------------------------------------------------------- barrels
local function setupBarrel(m: Model)
	local root = m.PrimaryPart
	if not root or m:GetAttribute("BarrelReady") then
		return
	end
	m:SetAttribute("BarrelReady", true)
	local bc = cfg().barrels
	local parts: { [BasePart]: number } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			parts[d] = d.Transparency
		end
	end
	local hp = bc.health
	local dead = false
	local entity: any
	local function restore()
		for p, t in parts do
			p.Transparency, p.CanCollide, p.CanQuery = t, true, true
		end
		hp, dead = bc.health, false
	end
	local function explode(info: any)
		if not m.Parent then
			return
		end
		for p in parts do
			p.Transparency, p.CanCollide, p.CanQuery = 1, false, false
		end
		local by = info and info.player
		blast(root.Position, bc.radius, bc.damage, bc.playerDamage, {
			player = by,
			weapon = "barrel",
			explosive = true,
			pos = root.Position,
		})
		task.delay(bc.respawn, restore)
	end
	entity = combat.register({
		model = m,
		root = root,
		kind = "barrel",
		radius = 1.3,
		height = 3.2,
		headY = 1,
		alive = function()
			return not dead
		end,
		takeDamage = function(amount: number, info: any)
			if dead then
				return false
			end
			hp -= amount
			if hp <= 0 then
				dead = true
				-- a short delay links chain reactions one barrel after another
				task.delay(if info and info.weapon == "barrel" then bc.chainDelay else 0, explode, info)
				return true
			end
			return false
		end,
	})
	m.Destroying:Connect(function()
		combat.unregister(entity)
	end)
end

---------------------------------------------------------------------------------------------------- streaks
type Run = { streak: number, last: number, multi: number, multiT: number }
local runs: { [Player]: Run } = {}

local function onKillCredit(player: Player)
	local mc = cfg()
	local now = os.clock()
	local r = runs[player] or { streak = 0, last = 0, multi = 0, multiT = 0 }
	runs[player] = r
	if now - r.last > mc.streaks.window or player:GetAttribute("Downed") then
		r.streak = 0
	end
	r.streak += 1
	r.last = now
	for _, t in mc.streaks.tiers do
		if t.n == r.streak then
			econ.add(player, "credits", t.bonus, "streak")
			Net.fire(player, "Mayhem", "streak", t.key, r.streak, t.bonus)
		end
	end
	if now - r.multiT <= mc.multi.window then
		r.multi += 1
	else
		r.multi = 1
	end
	r.multiT = now
	-- double .. the last tier once per chain (no repeat for every kill after it)
	if r.multi >= 2 and r.multi <= #mc.multi.keys then
		local keys = mc.multi.keys
		local key = keys[r.multi]
		econ.add(player, "credits", mc.multi.bonusPerKill, "streak")
		Net.fire(player, "Mayhem", "multi", key, r.multi, mc.multi.bonusPerKill)
	end
	-- everyone in the squad sees the big ones
	if r.streak == mc.streaks.tiers[#mc.streaks.tiers].n then
		Net.fireAll("Mayhem", "shout", player.DisplayName, r.streak)
	end
end

---------------------------------------------------------------------------------------------------- drops
local active: { BasePart } = {}

local function pickKind(): string
	local kinds = cfg().drops.kinds
	local total = 0
	for _, k in kinds do
		total += k.weight
	end
	local roll = rng:NextNumber() * total
	for id, k in kinds do
		roll -= k.weight
		if roll <= 0 then
			return id
		end
	end
	return "ammo"
end

local function refillAmmo(p: Player)
	local st = ammo.get(p)
	local weapons = Config.get("Weapons")
	for ammoType, a in Config.get("Ammo") do
		ammo.add(p, ammoType, a.maxReserve)
	end
	for id in st.mags do
		local w = weapons[id]
		if w and w.mag then
			st.mags[id] = w.mag
		end
	end
	local held = inv.equippedId(p)
	if held and weapons[held] and weapons[held].kind ~= "melee" then
		ammo.push(p, held)
	end
end

local function airstrike(by: Player, pos: Vector3)
	local a = cfg().drops.kinds.airstrike
	Net.fireAll("Mayhem", "flare", pos, a.delay)
	task.delay(a.delay, function()
		for i = 1, a.bombs do
			local ang = rng:NextNumber(0, math.pi * 2)
			local d = if i == 1 then 0 else rng:NextNumber(4, a.radius)
			local p = groundAt(pos + Vector3.new(math.cos(ang) * d, 0, math.sin(ang) * d))
			-- friendly bombs: they never hurt players
			blast(p, 12, a.damage, 0, { player = by, weapon = "airstrike", explosive = true, pos = p })
			task.wait(a.spacing)
		end
	end)
end

local function apply(p: Player, kind: string, pos: Vector3)
	local k = cfg().drops.kinds[kind]
	if kind == "ammo" then
		refillAmmo(p)
	elseif kind == "bounty" then
		p:SetAttribute("BountyUntil", Workspace:GetServerTimeNow() + k.seconds)
	elseif kind == "airstrike" then
		airstrike(p, pos)
	elseif kind == "medic" then
		-- the picker and anyone close by
		for _, q in Players:GetPlayers() do
			local r = rootOf(q)
			if r and (r.Position - pos).Magnitude < 24 then
				vitals.heal(q, k.heal)
				survival.stopBleeding(q)
			end
		end
	end
	Net.fire(p, "Mayhem", "pickup", kind)
end

function Mayhem.drop(kind: string?, at: Vector3): BasePart?
	local dc = cfg().drops
	if #active >= dc.maxActive then
		return nil
	end
	local id = kind or pickKind()
	local pos = groundAt(at) + Vector3.new(0, 2.2, 0)
	local part = Instance.new("Part")
	part.Name = "PowerUp"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(2, 2, 2)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Material = Enum.Material.Neon
	local c = dc.kinds[id].color
	part.Color = Color3.fromRGB(c[1], c[2], c[3])
	part.Position = pos
	part:SetAttribute("Drop", id)
	part:SetAttribute("Expires", Workspace:GetServerTimeNow() + dc.lifetime)
	part.Parent = folder
	table.insert(active, part)
	return part
end

local function tickDrops()
	local dc = cfg().drops
	local now = Workspace:GetServerTimeNow()
	for i = #active, 1, -1 do
		local part = active[i]
		local taken = false
		if part.Parent then
			for _, p in Players:GetPlayers() do
				local r = rootOf(p)
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if
					r
					and hum
					and hum.Health > 0
					and not p:GetAttribute("Downed")
					and (r.Position - part.Position).Magnitude <= dc.pickupRadius
				then
					apply(p, part:GetAttribute("Drop") :: string, part.Position)
					taken = true
					break
				end
			end
		end
		local exp = part:GetAttribute("Expires") :: number
		if taken or not part.Parent or now >= exp then
			part:Destroy()
			table.remove(active, i)
		end
	end
end

---------------------------------------------------------------------------------------------------- hats
local HAT_PARTS: { [string]: { { any } } } = {
	-- { shape, size (x head width), offset y (x head height), color }
	cone = {
		{ "block", { 1.15, 0.12, 1.15 }, 0.56, { 230, 110, 30 } },
		{ "cyl", { 0.8, 0.45, 0.8 }, 0.8, { 235, 120, 35 } },
		{ "cyl", { 0.55, 0.4, 0.55 }, 1.2, { 245, 245, 240 } },
		{ "cyl", { 0.32, 0.45, 0.32 }, 1.6, { 235, 120, 35 } },
	},
	bucket = {
		{ "cyl", { 1.05, 0.75, 1.05 }, 0.82, { 150, 156, 160 } },
		{ "cyl", { 1.12, 0.08, 1.12 }, 0.47, { 120, 124, 128 } },
	},
	party = {
		{ "cyl", { 0.7, 0.4, 0.7 }, 0.7, { 220, 70, 160 } },
		{ "cyl", { 0.48, 0.4, 0.48 }, 1.05, { 70, 140, 230 } },
		{ "cyl", { 0.26, 0.4, 0.26 }, 1.4, { 240, 210, 50 } },
		{ "ball", { 0.3, 0.3, 0.3 }, 1.65, { 250, 250, 250 } },
	},
	chef = {
		{ "cyl", { 0.95, 0.5, 0.95 }, 0.75, { 245, 245, 245 } },
		{ "ball", { 1.25, 0.8, 1.25 }, 1.15, { 250, 250, 250 } },
	},
}

local function headOf(m: Model): BasePart?
	return m:FindFirstChild("Head", true) :: BasePart?
end

local function addHat(z: any)
	local head = headOf(z.model)
	if not head then
		return
	end
	local hc = cfg().hats
	local kind = hc.kinds[rng:NextInteger(1, #hc.kinds)]
	local hat = Instance.new("Model")
	hat.Name = "FunHat"
	local w, h = math.max(head.Size.X, head.Size.Z), head.Size.Y
	for _, spec in HAT_PARTS[kind] do
		local p = Instance.new("Part")
		local sz = spec[2]
		if spec[1] == "cyl" then
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(sz[2] * h, sz[1] * w, sz[3] * w)
			p.CFrame = head.CFrame * CFrame.new(0, spec[3] * h, 0) * CFrame.Angles(0, 0, math.rad(90))
		else
			p.Shape = if spec[1] == "ball" then Enum.PartType.Ball else Enum.PartType.Block
			p.Size = Vector3.new(sz[1] * w, sz[2] * h, sz[3] * w)
			p.CFrame = head.CFrame * CFrame.new(0, spec[3] * h, 0)
		end
		local c = spec[4]
		p.Color = Color3.fromRGB(c[1], c[2], c[3])
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
		p.CollisionGroup = "Zombie"
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = head, p
		weld.Parent = p
		p.Parent = hat
	end
	hat:SetAttribute("Kind", kind)
	hat.Parent = z.model
end

local function knockHat(z: any)
	local hat = z.model:FindFirstChild("FunHat")
	if not hat then
		return
	end
	hat.Parent = folder
	local speed = cfg().hats.knockOffSpeed
	for _, p in hat:GetDescendants() do
		if p:IsA("WeldConstraint") then
			p:Destroy()
		end
	end
	for _, p in hat:GetChildren() do
		if p:IsA("BasePart") then
			p.CanCollide, p.CollisionGroup = true, "Default"
			p.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-8, 8), speed, rng:NextNumber(-8, 8))
			p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-10, 10), 0, rng:NextNumber(-10, 10))
		end
	end
	-- the pieces were welded to each other through the head; keep them as one flying hat
	local parts = hat:GetChildren()
	for i = 2, #parts do
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = parts[1] :: BasePart, parts[i] :: BasePart
		w.Parent = parts[i]
	end
	task.delay(6, function()
		hat:Destroy()
	end)
end

---------------------------------------------------------------------------------------------------- fling
local function fling(z: any, from: Vector3)
	local fc = cfg().fling
	z.model:SetAttribute("NoPool", true) -- physics state changed: never reuse this model
	z.hum.PlatformStand = true
	for _, d in z.model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			d.CanCollide = true
		end
	end
	local away = z.root.Position - from
	away = Vector3.new(away.X, 0, away.Z)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
	z.root.AssemblyLinearVelocity = away * fc.away + Vector3.new(0, fc.up, 0)
	z.root.AssemblyAngularVelocity = Vector3.new(
		rng:NextNumber(-fc.spin, fc.spin),
		rng:NextNumber(-fc.spin, fc.spin),
		rng:NextNumber(-fc.spin, fc.spin)
	)
end

---------------------------------------------------------------------------------------------------- golden runner
local golden: any = nil

local function huntable(p: Player): BasePart?
	local r = rootOf(p)
	if not r or zones.playerInSafeZone(p) or p:GetAttribute("VehicleRole") then
		return nil
	end
	local zid = zones.zoneAt(r.Position)
	if zid and Config.get("Zones")[zid].threat > 0 then
		return r
	end
	local b = Config.get("Outskirts").border
	if
		not zid
		and r.Position.X > b.minX
		and r.Position.X < b.maxX
		and r.Position.Z > b.minZ
		and r.Position.Z < b.maxZ
	then
		return r
	end
	return nil
end

function Mayhem.spawnGolden(near: Player?): boolean
	local gc = cfg().golden
	if golden then
		return false
	end
	local candidates = {}
	for _, p in Players:GetPlayers() do
		if (near == nil or p == near) and huntable(p) then
			table.insert(candidates, p)
		end
	end
	if #candidates == 0 then
		return false
	end
	local p = candidates[rng:NextInteger(1, #candidates)]
	local r = huntable(p) :: BasePart
	local ang = rng:NextNumber(0, math.pi * 2)
	local d = rng:NextNumber(gc.spawnDistance[1], gc.spawnDistance[2])
	local pos = groundAt(r.Position + Vector3.new(math.cos(ang) * d, 0, math.sin(ang) * d))
	if zones.isSafe(pos) then
		return false
	end
	local z = zs.spawn(gc.type, pos, { speedMult = gc.fleeSpeed })
	if not z then
		return false
	end
	golden = z
	local m = z.model
	m:SetAttribute("Golden", true)
	m:SetAttribute("NoPool", true)
	local gold = Color3.fromRGB(gc.color[1], gc.color[2], gc.color[3])
	for _, part in m:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			part.Color = part.Color:Lerp(gold, 0.85)
			part.Material = Enum.Material.Foil
		end
	end
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = gold
	sparkles.Parent = z.root
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = gold, 14, 1.4
	light.Parent = z.root
	z.hp *= gc.healthMult
	z.maxHp *= gc.healthMult
	z.entity.rewards = { xp = gc.xp, credits = gc.credits }
	z.extra.flee = gc.fleeSpeed
	for _, q in Players:GetPlayers() do
		local qr = rootOf(q)
		if qr and (qr.Position - pos).Magnitude < 400 then
			Net.fire(q, "Mayhem", "golden", "spawn", m)
		end
	end
	task.delay(gc.lifetime, function()
		if golden == z then
			golden = nil
			if z.state ~= "Dead" then
				local at = z.root.Position
				zs.despawn(z)
				Net.fireAll("Mayhem", "golden", "escaped", at)
			end
		end
	end)
	log:info("golden runner near %s", p.Name)
	return true
end

---------------------------------------------------------------------------------------------------- lifecycle
function Mayhem:Start()
	folder = Instance.new("Folder")
	folder.Name = "Mayhem"
	folder.Parent = Workspace
	-- barrels: every explosive prop in the world (and any added later)
	local world = Workspace:FindFirstChild("World")
	local barrels = 0
	if world then
		-- a share of the plain barrels outside safe zones become fuel barrels (seeded: the same ones every server)
		local bc = cfg().barrels
		local pick = Random.new(bc.convertSeed)
		local red = Color3.fromRGB(bc.color[1], bc.color[2], bc.color[3])
		for _, d in world:GetDescendants() do
			if
				d:IsA("Model")
				and d.Name == "Barrel"
				and not d:GetAttribute("Explosive")
				and d.PrimaryPart
				and pick:NextNumber() < bc.convert
				and not zones.isSafe(d.PrimaryPart.Position)
			then
				d.PrimaryPart.Color = red
				d:SetAttribute("Explosive", true)
				d:SetAttribute("Health", bc.health)
			end
		end
		for _, d in world:GetDescendants() do
			if d:IsA("Model") and d:GetAttribute("Explosive") then
				setupBarrel(d)
				barrels += 1
			end
		end
		world.DescendantAdded:Connect(function(d)
			if d:IsA("Model") then
				task.defer(function()
					if d:GetAttribute("Explosive") then
						setupBarrel(d)
					end
				end)
			end
		end)
	end
	combat.Killed:Connect(function(e: any, info: any)
		local by = info and info.player
		if typeof(by) ~= "Instance" or not by:IsA("Player") then
			return
		end
		if e.kind == "barrel" or e.kind == "target" then
			return
		end
		if info.weapon == "barrel" or info.weapon == "airstrike" then
			payKill(by, e)
		end
		onKillCredit(by)
	end)
	zs.Spawned:Connect(function(z: any)
		local old = z.model:FindFirstChild("FunHat")
		if old then
			old:Destroy()
		end
		local hc = cfg().hats
		if z.cfg.tier ~= "boss" and z.cfg.tier ~= "miniboss" and rng:NextNumber() < hc.chance then
			addHat(z)
		end
	end)
	zs.Died:Connect(function(z: any, info: any)
		local dc = cfg().drops
		local at = z.root.Position
		if info and info.headshot then
			knockHat(z)
		end
		if info and (info.explosive or info.weapon == "barrel" or info.weapon == "airstrike") then
			fling(z, info.pos or at)
			knockHat(z)
		end
		if z == golden then
			golden = nil
			Mayhem.drop(nil, at)
			Net.fireAll("Mayhem", "golden", "caught", at, info and info.player)
		elseif z.cfg.tier == "boss" or rng:NextNumber() < (z.cfg.lootChance or dc.chance) then
			Mayhem.drop(nil, at) -- bosses always drop one
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		runs[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			tickDrops()
		end
	end)
	task.spawn(function()
		local gc = cfg().golden
		while gc.enabled do
			task.wait(rng:NextNumber(gc.interval[1], gc.interval[2]))
			if rng:NextNumber() < gc.chance then
				Mayhem.spawnGolden(nil)
			end
		end
	end)
	log:info("mayhem ready (%d explosive barrels)", barrels)
end

return Mayhem
