--!strict
-- Per-player instanced loot containers on LootSpawn markers. The server rolls loot per opener; a container opened by one
-- player stays lootable for others (no loot toxicity). Re-lootable after a cooldown per player.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Perks = require(Shared.Logic.Perks)
local LootLogic = require(Shared.Logic.Loot)
local Drops = require(Shared.Logic.KillDrops)
local Net = require(Shared.Net.Server)
local Kits = require(ServerStorage.ModelFactory.Kits)
local Signal = require(Shared.Util.Signal)

local Loot = {}
Loot.Deps = { "WorldService", "InventoryService", "AmmoService", "EconomyService", "DataService" }
Loot.Opened = Signal.new() -- (player, container, drops)

local inv, ammo, econ, data: any
local opened: { [Player]: { [Instance]: number } } = {}
local COOLDOWN = 420
local rng = Random.new()

function Loot:Init(all)
	inv, ammo, econ, data = all.InventoryService, all.AmmoService, all.EconomyService, all.DataService
end

local function give(player: Player, drop: any): string
	if drop.kind == "credits" then
		econ.add(player, "credits", drop.amount, "loot")
		return "credits:" .. drop.amount
	elseif drop.kind == "scrap" then
		local n = math.floor(drop.amount * Perks.mult(player, "ScrapMult") + 0.5)
		econ.add(player, "scrap", n, "loot")
		return "scrap:" .. n
	elseif drop.kind == "ammo" then
		-- Phase E27: ammo for a gun you don't carry becomes ammo for the one you do (same number of packs)
		local id, amount = drop.id, drop.amount
		local s = inv.get(player)
		if s and Config.get("KillDrops").crateAmmoFits then
			local weapons = Config.get("Weapons")
			id, amount = Drops.fitAmmo(
				Config.get("Ammo"),
				id,
				amount,
				Drops.ammoTypes(inv.equippedId(player), s.slots, weapons)
			)
		end
		local added = ammo.add(player, id, amount)
		local held = inv.equippedId(player)
		local hw = held and Config.get("Weapons")[held]
		if added > 0 and hw and hw.kind ~= "melee" then
			ammo.push(player, held)
		end
		return "ammo:" .. id .. ":" .. added
	elseif drop.kind == "item" then
		local ok = inv.addItem(player, drop.id, drop.amount)
		return "item:" .. drop.id .. ":" .. (if ok then drop.amount else 0)
	elseif drop.kind == "unlock" then
		local p = data.get(player)
		if p then
			p.unlocks[drop.id] = true
		end
		return "unlock:" .. drop.id
	end
	return ""
end

Loot.give = give -- Phase E20: creature drops (TrialService)

function Loot.open(player: Player, container: Instance): { string }?
	local per = opened[player]
	if not per then
		per = {}
		opened[player] = per
	end
	local now = os.clock()
	if container:GetAttribute("Locked") then
		Net.fire(player, "Notify", "cache.locked")
		return nil
	end
	if (per[container] or 0) > now then
		if container:GetAttribute("CacheTier") then
			Net.fire(player, "Notify", "cache.empty", { min = math.ceil((per[container] - now) / 60) })
		end
		return nil
	end
	local cd = container:GetAttribute("Cooldown")
	per[container] = now + (if typeof(cd) == "number" then cd else COOLDOWN)
	local tables = Config.get("LootTables")
	local zone: string? = container:GetAttribute("Zone")
	local count = rng:NextInteger(2, 3) + (container:GetAttribute("Rich") and 2 or 0)
	local extra = tables[container:GetAttribute("LootTable") or ""] or (zone and tables[zone])
	local drops = LootLogic.roll(tables.base, extra, count, function()
		return rng:NextNumber()
	end)
	local summary = {}
	for _, d in drops do
		table.insert(summary, give(player, d))
	end
	Net.fire(player, "LootOpened", container, summary)
	Loot.Opened:Fire(player, container, drops)
	return summary
end

local function setup(marker: BasePart)
	if marker:GetAttribute("LootReady") then
		return
	end
	marker:SetAttribute("LootReady", true)
	local variant = rng:NextInteger(1, 3)
	local cf = marker.CFrame * CFrame.new(0, -0.5, 0)
	local parent = marker.Parent :: Instance
	local model: Model
	if variant == 1 then
		model = Kits.crate(parent, cf)
	elseif variant == 2 then
		model = Kits.militaryCrate(parent, cf)
		marker:SetAttribute("Rich", true)
	else
		model = Kits.dumpster(parent, cf)
	end
	model:SetAttribute("Zone", marker:GetAttribute("Zone"))
	model:SetAttribute("Rich", marker:GetAttribute("Rich"))
	model:SetAttribute("LootTable", marker:GetAttribute("LootTable")) -- Phase E6b: landmark loot tables
	CollectionService:AddTag(model, "LootContainer")
	local prim = model.PrimaryPart :: BasePart
	local pp = Instance.new("ProximityPrompt")
	pp.ObjectText, pp.ActionText, pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight =
		"", "", 0.6, 9, false
	pp.Parent = prim
	prim:SetAttribute("LocKey", "loot.search")
	CollectionService:AddTag(prim, "Interactable")
	pp.Triggered:Connect(function(player)
		Loot.open(player, model)
	end)
end

-- Phase E6a supply cache: a sturdier container with its own loot table, cooldown and prompt label (Config.Shelter).
local function setupCache(marker: BasePart)
	if marker:GetAttribute("LootReady") then
		return
	end
	marker:SetAttribute("LootReady", true)
	local tierId = marker:GetAttribute("CacheTier")
	local tier = Config.get("Shelter").cacheTiers[tierId]
	if not tier then
		return
	end
	local cf = marker.CFrame * CFrame.new(0, -0.5, 0)
	local model = if tier.rich
		then Kits.militaryCrate(marker.Parent :: Instance, cf)
		else Kits.crate(marker.Parent :: Instance, cf, 3.2)
	model.Name = "SupplyCache"
	model:SetAttribute("Zone", marker:GetAttribute("Zone"))
	model:SetAttribute("Rich", tier.rich)
	model:SetAttribute("LootTable", tier.lootTable)
	model:SetAttribute("Cooldown", tier.cooldown)
	model:SetAttribute("CacheTier", tierId)
	local sh = marker:GetAttribute("Safehouse")
	if sh then
		model:SetAttribute("Safehouse", sh)
		model:SetAttribute("Locked", true) -- ShelterService unlocks it when the house is secured
	end
	CollectionService:AddTag(model, "LootContainer")
	CollectionService:AddTag(model, "SupplyCacheModel")
	local prim = model.PrimaryPart :: BasePart
	-- amber stencil stripe so caches read differently from ordinary crates
	local stripe = Instance.new("Part")
	stripe.Name, stripe.Anchored, stripe.CanCollide, stripe.CanQuery, stripe.CanTouch =
		"CacheStripe", true, false, false, false
	stripe.Size = Vector3.new(prim.Size.X + 0.06, 0.35, prim.Size.Z + 0.06)
	stripe.CFrame = prim.CFrame
	stripe.Color, stripe.Material = Color3.fromRGB(235, 160, 30), Enum.Material.SmoothPlastic
	stripe.Parent = model
	local pp = Instance.new("ProximityPrompt")
	pp.ObjectText, pp.ActionText, pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight =
		"", "", 1.2, 9, false
	pp.Parent = prim
	prim:SetAttribute("LocKey", tier.locKey)
	prim:SetAttribute("ActionKey", "cache.open")
	CollectionService:AddTag(prim, "Interactable")
	pp.Triggered:Connect(function(player)
		Loot.open(player, model)
	end)
end

function Loot:Start()
	for _, m in CollectionService:GetTagged("LootSpawn") do
		if m:IsA("BasePart") and m.Parent then
			setup(m)
		end
	end
	for _, m in CollectionService:GetTagged("SupplyCache") do
		if m:IsA("BasePart") and m.Parent then
			setupCache(m)
		end
	end
	Players.PlayerRemoving:Connect(function(p)
		opened[p] = nil
	end)
end

return Loot
