--!strict
-- Server-authoritative firing: admission (rate/ammo/reload), server-side spread, wall-checked + lag-compensated hits,
-- damage with falloff/headshots/armor, melee and cone weapons, kills -> rewards/mastery. Client sends intent only.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Perks = require(Shared.Logic.Perks)
local CombatLogic = require(Shared.Logic.Combat)
local HitScan = require(Shared.Logic.HitScan)
local Recoil = require(Shared.Logic.Recoil)
local Net = require(Shared.Net.Server)
local WeakPoints = require(script.Parent.Parent.Lib.WeakPoints)

local Weapon = {}
Weapon.Deps = {
	"CombatService",
	"InventoryService",
	"AmmoService",
	"NoiseService",
	"VitalsService",
	"AntiExploitService",
	"ItemService",
	"DataService",
	"ProgressionService",
	"EconomyService",
}
local combat, inv, ammo, noise, vitals, anti, items, data, prog, econ: any
local rng = Random.new()

function Weapon:Init(all)
	combat, inv, ammo, noise, vitals, anti, items =
		all.CombatService,
		all.InventoryService,
		all.AmmoService,
		all.NoiseService,
		all.VitalsService,
		all.AntiExploitService,
		all.ItemService
	data, prog, econ = all.DataService, all.ProgressionService, all.EconomyService
end

local function eyePos(player: Player): (Vector3?, Humanoid?)
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if head and hum and hum.Health > 0 then
		return head.Position, hum
	end
	return nil, nil
end

local function rewindTime(clientTime: number): number
	local now = Workspace:GetServerTimeNow()
	local window = Config.get("Balance").lagCompWindow
	return math.clamp(clientTime, now - window, now)
end

-- Conical query for melee/cone weapons. Returns entities in front within range, sorted nearest-first.
local function inCone(
	origin: Vector3,
	dir: Vector3,
	range: number,
	cosHalf: number,
	params: RaycastParams
): { any }
	local out = {}
	for _, e in combat.nearby(origin, range + 3) do
		local to = e.root.Position - origin
		local d = to.Magnitude
		if d > 0.1 and to.Unit:Dot(dir) >= cosHalf and d <= range + e.radius then
			local hit = Workspace:Raycast(origin, to.Unit * d, params)
			if not hit then
				table.insert(out, { e = e, d = d })
			end
		end
	end
	table.sort(out, function(a, b)
		return a.d < b.d
	end)
	return out
end

local function onKill(player: Player, e: any, weaponId: string)
	local p = data.get(player)
	if not p then
		return
	end
	p.stats.kills += 1
	p.mastery[weaponId] = (p.mastery[weaponId] or 0) + 1
	if e.rewards then
		prog.addXp(player, e.rewards.xp, "kill")
		econ.add(player, "credits", e.rewards.credits, "kill")
	end
end

local function fire(player: Player, dir: Vector3, clientTime: number, aiming: boolean)
	local origin, hum = eyePos(player)
	local st = inv.get(player)
	if not origin or not hum or not st then
		return
	end
	local slotName = st.equipped
	if player:GetAttribute("Downed") and slotName ~= "secondary" then
		return
	end
	local id = st.slots[slotName]
	local cfg = inv.effective(player, id)
	local now = os.clock()
	local isMelee = cfg.kind == "melee"
	-- E16: rate check against a schedule (not the last arrival time) so shots bunched by the network are not
	-- dropped; each admitted shot pushes the schedule one full interval, which caps the average rate
	local slack = Config.get("Balance").fireJitterSlack
	local ok, reason = CombatLogic.admit({
		lastShot = st.shot.sched,
		ammo = isMelee and 1 or (ammo.get(player).mags[id] or 0),
		reloadingUntil = st.shot.reloadingUntil,
	}, cfg, now, 1 - slack)
	if not ok then
		if reason == "rate" then
			anti.report(player, "firerate", 0.3)
		end
		return
	end
	local dt = now - st.shot.lastShot
	st.shot.lastShot = now
	local interval = CombatLogic.interval(cfg.rpm)
	st.shot.sched = math.max(st.shot.sched + interval, now - interval * slack)
	st.shot.index = dt > 0.6 and 1 or st.shot.index + 1
	st.shot.heat = Recoil.heat(st.shot.heat, dt, 1.4, true, 0.35)

	local params = combat.rayParams()
	local rewind = rewindTime(clientTime)
	local confirm = { damage = 0, head = false, kill = false, hit = false }
	local fxEnds: { Vector3 } = {}
	local fxMaterial = ""

	local function apply(e: any, dist: number, head: boolean, ray: { origin: Vector3, dir: Vector3 }?)
		local dmg = CombatLogic.damage(cfg, dist, head, e.armor)
			* (head and Perks.mult(player, "HeadshotMult") or 1)
		-- E25: ray = the shot's line (boss weak points); info.weak is set when it struck one
		local info = { player = player, headshot = head, weapon = id, pos = origin, ray = ray }
		local dealt, killed = combat.damage(e, dmg, info)
		if dealt > 0 then
			confirm.damage += dealt
			confirm.head = confirm.head or head or info.weak == true
			confirm.hit = true
			if killed then
				confirm.kill = true
				onKill(player, e, id)
				if head then
					local p = data.get(player)
					if p then
						p.stats.headshots += 1
					end
				end
			end
		end
	end

	if cfg.kind == "hitscan" then
		if not ammo.consume(player, id, 1) then
			return
		end
		local moving = hum.MoveDirection.Magnitude > 0.1
		local air = hum.FloorMaterial == Enum.Material.Air
		local angle = CombatLogic.spread(cfg, aiming, moving, air, st.shot.heat)
			* Perks.mult(player, "SpreadMult")
		for _ = 1, cfg.pellets do
			local d = HitScan.conePerturb(dir, angle, rng:NextNumber(), rng:NextNumber())
			local wr = Workspace:Raycast(origin, d * cfg.range, params)
			local worldDist = wr and wr.Distance or cfg.range
			local e, t, head = combat.rayEntities(origin, d, worldDist, rewind)
			if not e then
				-- E25: a boss weak point outside the body capsule (a crown, a wing) is still a target
				local we, wt = WeakPoints.rayHit(origin, d, worldDist)
				if we then
					e, t, head = we, wt, false
				end
			end
			if e then
				apply(e, t, head, { origin = origin, dir = d })
				table.insert(fxEnds, origin + d * t)
			else
				table.insert(fxEnds, wr and wr.Position or origin + d * cfg.range)
				if wr and fxMaterial == "" then
					fxMaterial = wr.Material.Name
				end
			end
		end
		noise.emit(origin, cfg.noise * Perks.mult(player, "NoiseMult"), player.Character)
	elseif cfg.kind == "melee" then
		local list = inCone(origin, dir, cfg.range, 0.5, params)
		local stam: number = player:GetAttribute("Stamina") or 0
		if Config.get("Balance").staminaEnabled then
			if stam < 8 then
				return
			end
			player:SetAttribute("Stamina", stam - 8)
		end
		local first = list[1]
		if first then
			-- finisher bonus on downed/stunned targets handled by entity.takeDamage via info.melee
			local dmg = CombatLogic.damage(cfg, first.d, false, first.e.armor)
			local dealt, killed =
				combat.damage(first.e, dmg, { player = player, weapon = id, melee = true, pos = origin })
			if dealt > 0 then
				confirm.damage, confirm.hit, confirm.kill = dealt, true, killed
				if killed then
					onKill(player, first.e, id)
				end
				if id == "BATON" and first.e.stun then
					first.e.stun(1.2)
				end
			end
		end
		noise.emit(origin, cfg.noise * Perks.mult(player, "NoiseMult"), player.Character)
		table.insert(fxEnds, origin + dir * cfg.range)
	elseif cfg.kind == "cone" then
		if not ammo.consume(player, id, 1) then
			return
		end
		local list = inCone(origin, dir, cfg.range, math.cos(math.rad(24)), params)
		local limit = id == "ARCCOIL" and 4 or #list -- arc chains to a few targets
		for i = 1, math.min(limit, #list) do
			local dmg = CombatLogic.damage(cfg, list[i].d, false, id == "ARCCOIL" and 0 or list[i].e.armor)
			local dealt, killed = combat.damage(
				list[i].e,
				dmg,
				{ player = player, weapon = id, pos = origin, burn = id == "FIREBREAK" }
			)
			if dealt > 0 then
				confirm.damage += dealt
				confirm.hit = true
				if killed then
					confirm.kill = true
					onKill(player, list[i].e, id)
				end
			end
		end
		table.insert(fxEnds, origin + dir * cfg.range)
		noise.emit(origin, cfg.noise * Perks.mult(player, "NoiseMult"), player.Character)
	elseif cfg.kind == "projectile" then
		if not ammo.consume(player, id, 1) then
			return
		end
		items.launch(player, id, cfg, origin, dir)
		noise.emit(origin, cfg.noise * Perks.mult(player, "NoiseMult"), player.Character)
		table.insert(fxEnds, origin + dir * 30)
	end

	ammo.push(player, id)
	if confirm.hit then
		Net.fire(player, "HitConfirm", confirm.damage, confirm.head, confirm.kill)
	end
	-- cosmetic broadcast (cap pellet tracers)
	local ends = {}
	for i = 1, math.min(#fxEnds, 3) do
		ends[i] = fxEnds[i]
	end
	Net.fireAll("ShotFx", player.UserId, id, origin, ends, fxMaterial, cfg.suppressed == true)
end

local function reload(player: Player)
	local st = inv.get(player)
	if not st then
		return
	end
	local id = st.slots[st.equipped]
	local cfg = inv.effective(player, id)
	if cfg.kind == "melee" then
		return
	end
	local now = os.clock()
	local a = ammo.get(player)
	local mag, reserve = a.mags[id] or 0, a.reserve[cfg.ammoType] or 0
	if now < st.shot.reloadingUntil or not require(Shared.Logic.Ammo).canReload(mag, reserve, cfg.mag) then
		return
	end
	local dur = require(Shared.Logic.Ammo).reloadTime(cfg, mag, reserve) * Perks.mult(player, "ReloadMult")
	st.shot.reloadingUntil = now + dur
	st.reloadId += 1
	local rid = st.reloadId
	task.delay(dur, function()
		local cur = inv.get(player)
		if cur and cur.reloadId == rid and cur.slots[cur.equipped] == id then
			ammo.finishReload(player, id, cfg.mag)
			ammo.push(player, id)
		end
	end)
end

function Weapon:Start()
	Net.on("Fire", function(player, dir, clientTime, aiming)
		-- vehicle crew (other than passengers firing from ports) use the vehicle's weapons instead
		local role = player:GetAttribute("VehicleRole")
		if role and role ~= "Passenger" then
			return
		end
		if player:GetAttribute("Carrying") then
			return -- E41: both hands on a supply crate
		end
		fire(player, dir, clientTime, aiming)
	end)
	Net.on("Reload", reload)
end

return Weapon
