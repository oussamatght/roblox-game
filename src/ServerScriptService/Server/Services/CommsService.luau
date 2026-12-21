--!strict
-- Fort communications room (Phase E4). The Radio upgrade (best tier among players present, like the rest of the fort)
-- unlocks intel at the RadioRoom: tier 1 infected activity per zone + current world event + gate status,
-- tier 2 live boss locations, tier 3 a supply beacon (RADIO_BEACON item) on a per-player cooldown.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local FortLogic = require(Shared.Logic.Fort)

local Comms = {}
Comms.Deps = { "ZombieService", "ZoneService", "EventService", "InventoryService" }

local zs, zones, events, inv: any
local lastDrop: { [Player]: number } = {}

function Comms:Init(all)
	zs, zones, events, inv = all.ZombieService, all.ZoneService, all.EventService, all.InventoryService
end

local function radioTier(): number
	local list = {}
	for _, p in Players:GetPlayers() do
		table.insert(list, p:GetAttribute("Base_radio") or 0)
	end
	return FortLogic.sharedTier(list)
end

local function near(p: Player): boolean
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, part in CollectionService:GetTagged("Interactable") do
		if
			part:IsA("BasePart")
			and part:GetAttribute("InteractId") == "RadioRoom"
			and (part.Position - root.Position).Magnitude <= Config.get("Shops").maxDistance
		then
			return true
		end
	end
	return false
end

function Comms.intel(p: Player): any
	local c = Config.get("FortDefense").comms
	local tier = radioTier()
	local out: any = { tier = tier, intelTier = c.intelTier, bossTier = c.bossTier, dropTier = c.dropTier }
	if tier >= c.intelTier then
		local counts = {}
		for _, z in zs.all() do
			if z.state ~= "Dead" then
				local id = zones.zoneAt(z.root.Position)
				if id then
					counts[id] = (counts[id] or 0) + 1
				end
			end
		end
		out.zones = counts
		local ev = events.current()
		out.event = ev and { nameKey = ev.def.nameKey, zone = zones.zoneAt(ev.pos) } or nil
		out.siege = Workspace:GetAttribute("SiegeState") or ""
	end
	if tier >= c.bossTier then
		local bosses = {}
		for _, z in zs.all() do
			if z.state ~= "Dead" and z.cfg.tier == "boss" then
				table.insert(bosses, {
					nameKey = z.cfg.nameKey,
					zone = zones.zoneAt(z.root.Position),
					hp = math.floor(100 * math.max(0, z.hp) / z.maxHp),
				})
			end
		end
		out.bosses = bosses
	end
	if tier >= c.dropTier then
		local left = (lastDrop[p] or -math.huge) + c.dropCooldown - os.clock()
		out.dropIn = math.max(0, math.ceil(left))
	end
	return out
end

function Comms.requestDrop(p: Player): (boolean, string?)
	local c = Config.get("FortDefense").comms
	if radioTier() < c.dropTier then
		return false, "tier"
	end
	if not FortLogic.rewardDue(lastDrop[p], os.clock(), c.dropCooldown) then
		return false, "cooldown"
	end
	if not inv.addItem(p, "RADIO_BEACON", 1) then
		return false, "full"
	end
	lastDrop[p] = os.clock()
	return true, nil
end

function Comms:Start()
	Net.on("CommsIntel", function(p)
		if not near(p) then
			return nil
		end
		return Comms.intel(p)
	end)
	Net.on("CommsDrop", function(p)
		if not near(p) then
			return { ok = false, reason = "range" }
		end
		local ok, why = Comms.requestDrop(p)
		return { ok = ok, reason = why }
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastDrop[p] = nil
	end)
end

return Comms
