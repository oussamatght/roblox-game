--!strict
-- Phase E7 regional hazards (Config.Environment, rules in Logic/Environment), server-authoritative.
--  * Cold (Frostbite): player attribute "Warmth" drains outdoors and recovers near a HeatSource, indoors, in a
--    secured safe house or in a vehicle seat. At 0 "Freezing" = damage over time + slower walk.
--  * Toxic water (Deadwater): parts tagged HazardWater; "Wading" players are slowed and take damage.
--  Speed effects go through the "HazardSpeed" attribute that VitalsService.recalc multiplies in.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Environment)

local Env = {}
Env.Deps = { "VitalsService", "ItemService", "WorldService" }

local vitals, items: any
local warmth: { [Player]: number } = {}

function Env:Init(all)
	vitals, items = all.VitalsService, all.ItemService
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function nearHeat(pos: Vector3, range: number): boolean
	for _, h in CollectionService:GetTagged("HeatSource") do
		if h:IsA("BasePart") and (h.Position - pos).Magnitude <= range then
			return true
		end
	end
	return false
end

local function wading(pos: Vector3, tag: string): boolean
	for _, w in CollectionService:GetTagged(tag) do
		-- the volume is the water body; the player's root sits ~3 studs above the bed, so pad vertically
		if w:IsA("BasePart") and Logic.inBox(w.CFrame, w.Size + Vector3.new(0, 6, 0), pos) then
			return true
		end
	end
	return false
end

function Env.warmth(player: Player): number?
	return warmth[player]
end

function Env.addWarmth(player: Player, amount: number)
	local max = Config.get("Environment").cold.max
	warmth[player] = math.clamp((warmth[player] or max) + amount, 0, max)
	player:SetAttribute("Warmth", math.floor(warmth[player]))
end

local function setFlag(p: Player, name: string, on: boolean): boolean
	local cur = p:GetAttribute(name) == true
	if cur ~= on then
		p:SetAttribute(name, if on then true else nil)
		return true
	end
	return false
end

local function reset(p: Player)
	warmth[p] = nil
	p:SetAttribute("Warmth", nil)
	p:SetAttribute("Freezing", nil)
	p:SetAttribute("Wading", nil)
	p:SetAttribute("HazardSpeed", nil)
end

local function tick(p: Player, dt: number)
	local env = Config.get("Environment")
	local cold, water = env.cold, env.water
	local root = rootOf(p)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end
	local changed = false
	-- cold
	local zone = p:GetAttribute("Zone")
	if typeof(zone) == "string" and table.find(cold.zones, zone) then
		local warm = hum.SeatPart ~= nil
			or p:GetAttribute("Indoors") == true
			or p:GetAttribute("InShelter") == true
			or nearHeat(root.Position, cold.heatRange)
		local w = Logic.warmth(cold, warmth[p] or cold.max, {
			warm = warm,
			night = Workspace:GetAttribute("IsNight") == true,
			weather = Workspace:GetAttribute("Weather") or "Clear",
		}, dt)
		warmth[p] = w
		if p:GetAttribute("Warmth") ~= math.floor(w) then
			p:SetAttribute("Warmth", math.floor(w))
		end
		local freezing = Logic.freezing(w)
		changed = setFlag(p, "Freezing", freezing) or changed
		if freezing and not p:GetAttribute("Downed") then
			vitals.damage(p, cold.damage * dt, nil, "cold")
		end
	elseif warmth[p] then
		-- left the cold: warm back up, then drop the meter from the HUD
		local w = math.min(cold.max, warmth[p] + cold.regen * dt)
		if w >= cold.max then
			warmth[p] = nil
			p:SetAttribute("Warmth", nil)
		else
			warmth[p] = w
			p:SetAttribute("Warmth", math.floor(w))
		end
		changed = setFlag(p, "Freezing", false) or changed
	end
	-- toxic water
	local wet = wading(root.Position, water.tag)
	changed = setFlag(p, "Wading", wet) or changed
	if wet and not p:GetAttribute("Downed") then
		vitals.damage(p, water.damage * dt, nil, "toxic")
	end
	if changed then
		local mult = Logic.speedMult(env, p:GetAttribute("Freezing") == true, wet)
		p:SetAttribute("HazardSpeed", if mult < 1 then mult else nil)
		vitals.recalc(p)
	end
end

function Env:Start()
	items.Used:Connect(function(player: Player, itemId: string)
		local it = Config.get("Items")[itemId]
		if it and it.kind == "warmth" then
			Env.addWarmth(player, it.amount)
		end
	end)
	local function hook(p: Player)
		p.CharacterAdded:Connect(function()
			reset(p)
		end)
	end
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerAdded:Connect(hook)
	Players.PlayerRemoving:Connect(function(p)
		warmth[p] = nil
	end)
	task.spawn(function()
		local dt = Config.get("Environment").cold.tick
		while true do
			task.wait(dt)
			for _, p in Players:GetPlayers() do
				tick(p, dt)
			end
		end
	end)
end

return Env
