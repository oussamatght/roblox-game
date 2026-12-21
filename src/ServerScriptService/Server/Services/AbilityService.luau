--!strict
-- Class abilities on Q / LB / touch (Config.Skills.abilities). Server-authoritative: the client only sends intent; the
-- server checks class, cooldown, downed state and targets. Cooldown is published as the player attribute
-- "AbilityReadyAt" (Workspace:GetServerTimeNow() clock) so the HUD can show it.
--   Assault rush: speed boost.        Medic triage: heals nearby players (not the downed: they need a revive).
--   Engineer fieldRepair: patches the nearest vehicle.   Pilot refuel: fuels the nearest vehicle.
--   Marksman mark: highlights nearby infected for everyone.   Heavy resupply: refills nearby players' reserve ammo.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Server)
local Config = require(Shared.Config)
local Perks = require(Shared.Logic.Perks)

local Ability = {}
Ability.Deps = { "VitalsService", "VehicleService", "ZombieService", "AmmoService", "InventoryService" }

local vitals, vehicles, zs, ammo, inv: any

function Ability:Init(all)
	vitals, vehicles, zs, ammo, inv =
		all.VitalsService, all.VehicleService, all.ZombieService, all.AmmoService, all.InventoryService
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function playersNear(pos: Vector3, r: number): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if root and (root.Position - pos).Magnitude <= r then
			table.insert(out, p)
		end
	end
	return out
end

-- each returns true when it actually did something (no cooldown is spent on a wasted press)
local RUN: { [string]: (Player, any, BasePart) -> boolean } = {
	rush = function(player, a)
		player:SetAttribute("AbilitySpeed", a.speedMult)
		vitals.recalc(player)
		task.delay(a.duration, function()
			if player.Parent then
				player:SetAttribute("AbilitySpeed", nil)
				vitals.recalc(player)
			end
		end)
		return true
	end,
	triage = function(player, a, root)
		local any = false
		for _, p in playersNear(root.Position, a.radius) do
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 and hum.Health < hum.MaxHealth and not p:GetAttribute("Downed") then
				vitals.heal(p, a.heal * Perks.mult(player, "HealMult"))
				any = true
			end
		end
		return any
	end,
	fieldRepair = function(player, a)
		return vehicles.restore(player, a.radius, a.hpFrac * Perks.mult(player, "RepairMult"), a.fuelFrac)
	end,
	refuel = function(player, a)
		return vehicles.restore(player, a.radius, a.hpFrac, a.fuelFrac)
	end,
	mark = function(_player, a, root)
		local n = 0
		for _, z in zs.all() do
			if n >= a.maxMarks then
				break
			end
			if
				z.state ~= "Dead"
				and (z.root.Position - root.Position).Magnitude <= a.radius
				and not z.model:FindFirstChild("Marked")
			then
				local h = Instance.new("Highlight")
				h.Name = "Marked"
				h.FillTransparency, h.OutlineTransparency = 0.85, 0
				h.OutlineColor = Color3.fromRGB(235, 160, 30)
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.Parent = z.model
				task.delay(a.duration, function()
					h:Destroy()
				end)
				n += 1
			end
		end
		return n > 0
	end,
	resupply = function(_player, a, root)
		local any = false
		local ammoCfg = Config.get("Ammo")
		for _, p in playersNear(root.Position, a.radius) do
			for ammoType, def in ammoCfg do
				if
					type(def) == "table"
					and def.maxReserve
					and ammoType ~= "fuel"
					and ammoType ~= "rocket"
					and ammoType ~= "flare"
				then
					if ammo.add(p, ammoType, math.floor(def.maxReserve * a.ammoFrac)) > 0 then
						any = true
					end
				end
			end
			local held = inv.equippedId(p)
			if held then
				ammo.push(p, held)
			end
		end
		return any
	end,
}

function Ability.use(player: Player): (string, string?)
	local cls = player:GetAttribute("Class")
	local a = type(cls) == "string" and Config.get("Skills").abilities[cls] or nil
	local root = rootOf(player)
	if not a or not root or player:GetAttribute("Downed") then
		return "nothing", nil
	end
	local now = Workspace:GetServerTimeNow()
	if now < (player:GetAttribute("AbilityReadyAt") or 0) then
		return "cooldown", a.id
	end
	local fn = RUN[a.id]
	if not fn or not fn(player, a, root) then
		return "nothing", a.id
	end
	player:SetAttribute("AbilityReadyAt", now + a.cooldown)
	return "ok", a.id
end

function Ability:Start()
	Net.on("UseAbility", function(player: Player)
		local result, id = Ability.use(player)
		Net.fire(player, "AbilityResult", result, id, player:GetAttribute("AbilityReadyAt"))
	end)
end

return Ability
