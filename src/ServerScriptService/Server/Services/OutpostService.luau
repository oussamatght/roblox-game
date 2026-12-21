--!strict
-- Forward outposts: unlocked by missions, fast travel between Fort Sentinel and unlocked outposts (validated: safe
-- origin, not in combat, not in a vehicle, not downed), timed ammo resupply, flag colours.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local Net = require(Shared.Net.Server)

local Outposts = {}
Outposts.Deps =
	{ "DataService", "MissionService", "VitalsService", "ZoneService", "AmmoService", "InteractService" }
local data, missions, vitals, zones, ammo, interact: any
local lastHurt: { [Player]: number } = {}
local lastSupply: { [Player]: { [string]: number } } = {}
local COMBAT_LOCK = 8
local ORIGIN_RANGE = 45
local RESUPPLY_FRACTION = 0.5

function Outposts:Init(all)
	data, missions, vitals, zones, ammo, interact =
		all.DataService,
		all.MissionService,
		all.VitalsService,
		all.ZoneService,
		all.AmmoService,
		all.InteractService
end

local function unlocked(prof: any, id: string): boolean
	local o = Config.get("Outposts")[id]
	return o ~= nil and (not o.unlockedBy or prof.story.missions[o.unlockedBy] == true)
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function atOrigin(player: Player, prof: any): boolean
	if zones.playerInSafeZone(player) or player:GetAttribute("InShelter") == true then
		return true -- Phase E6a: secured safe houses are fast-travel origins too
	end
	local root = rootOf(player)
	if not root then
		return false
	end
	for id in Config.get("Outposts") do
		local p = Pois.get(Config.get("Outposts")[id].poi)
		if
			p
			and unlocked(prof, id)
			and (Vector3.new(root.Position.X, 0, root.Position.Z) - p).Magnitude <= ORIGIN_RANGE
		then
			return true
		end
	end
	return false
end

local function paintFlags()
	-- a flag turns green once anyone on the server has secured that outpost
	local secured: { [string]: boolean } = {}
	for _, p in Players:GetPlayers() do
		local prof = data.get(p)
		if prof then
			for id in Config.get("Outposts") do
				if unlocked(prof, id) then
					secured[id] = true
				end
			end
		end
	end
	for _, f in CollectionService:GetTagged("OutpostFlag") do
		if f:IsA("BasePart") then
			f.Color = secured[f:GetAttribute("OutpostId") :: string] and Color3.fromRGB(70, 160, 80)
				or Color3.fromRGB(190, 38, 38)
		end
	end
end

function Outposts:Start()
	vitals.Damaged:Connect(function(p: Player)
		lastHurt[p] = os.clock()
	end)
	Net.on("OutpostList", function(player)
		local prof = data.get(player)
		if not prof then
			return nil
		end
		local out = {}
		for id, o in Config.get("Outposts") do
			table.insert(out, { id = id, locKey = o.locKey, unlocked = unlocked(prof, id) })
		end
		table.sort(out, function(a, b)
			return a.id < b.id
		end)
		return out
	end)
	Net.on("Travel", function(player, id: string)
		local prof = data.get(player)
		local o = Config.get("Outposts")[id]
		local root = rootOf(player)
		if not prof or not o or not root or not unlocked(prof, id) then
			return false, "locked"
		end
		if player:GetAttribute("VehicleId") or player:GetAttribute("Downed") then
			return false, "busy"
		end
		if os.clock() - (lastHurt[player] or 0) < COMBAT_LOCK then
			return false, "combat"
		end
		if not atOrigin(player, prof) then
			return false, "range"
		end
		local dest = Pois.get(o.poi) :: Vector3
		local hit = Workspace:Raycast(dest + Vector3.new(4, 200, 4), Vector3.new(0, -400, 0))
		root.CFrame = CFrame.new((hit and hit.Position or dest) + Vector3.new(0, 4, 0))
		return true, nil
	end)
	interact.Interacted:Connect(function(player: Player, interactId: string, part: BasePart)
		local cfg = Config.get("Outposts")
		local prof = data.get(player)
		if not prof then
			return
		end
		if interactId == "OutpostSupply" then
			local oid = part:GetAttribute("OutpostId") :: string
			local o = cfg[oid]
			if not o or not unlocked(prof, oid) then
				Net.fire(player, "Notify", "outpost.locked")
				return
			end
			lastSupply[player] = lastSupply[player] or {}
			if (lastSupply[player][oid] or 0) > os.clock() then
				Net.fire(player, "Notify", "outpost.cooldown")
				return
			end
			lastSupply[player][oid] = os.clock() + o.resupplySeconds
			for ammoType, a in Config.get("Ammo") do
				ammo.add(player, ammoType, math.floor(a.maxReserve * RESUPPLY_FRACTION))
			end
			Net.fire(player, "Notify", "outpost.resupplied")
		elseif cfg[interactId] and unlocked(prof, interactId) then
			-- the flagpole of a secured outpost opens the travel board
			Net.fire(player, "OpenScreen", "Travel")
		end
	end)
	missions.Completed:Connect(function()
		paintFlags()
	end)
	Players.PlayerAdded:Connect(function()
		task.delay(8, paintFlags)
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastHurt[p], lastSupply[p] = nil, nil
	end)
	task.delay(5, paintFlags)
end

return Outposts
