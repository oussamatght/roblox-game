--!strict
-- Survival layer (Phase E2), server-authoritative. Rules live in Logic.Survival, numbers in Balance.survival / Items.
--  * Bleeding: infected/boss hits may start bleeding (attribute "Bleeding" = stacks); it ticks damage until a BANDAGE
--    or MEDKIT is used. Paused while downed; harmless in safe zones (VitalsService ignores damage there).
--  * Food: CANNED_FOOD regenerates health over time (attribute "Regen" = seconds left).
--  * Water: WATER boosts stamina regeneration (attribute "StaminaRegenMult", read by VitalsService).
--  * Battery: the helmet flashlight drains "Battery" (0-100); at 0 the light goes out; BATTERY refills it.
--  * Trading: GiveItem hands one item to a nearby player (taken from the giver first, so it can't duplicate).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Server)
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Survival)

local Survival = {}
Survival.Deps = { "VitalsService", "ItemService", "InventoryService", "StanceService" }

local vitals, items, inv, stance: any
local rng = Random.new()
local regen: { [Player]: { rate: number, left: number } } = {}
local water: { [Player]: number } = {} -- os.clock() when the buff ends

function Survival:Init(all)
	vitals, items, inv, stance = all.VitalsService, all.ItemService, all.InventoryService, all.StanceService
end

local function cfg(): any
	return Config.get("Balance").survival
end

function Survival.stopBleeding(player: Player)
	player:SetAttribute("Bleeding", nil)
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function onUsed(player: Player, itemId: string)
	local it = Config.get("Items")[itemId]
	if not it then
		return
	end
	if it.kind == "bandage" then
		Survival.stopBleeding(player)
		vitals.heal(player, it.heal)
	elseif it.kind == "heal" then
		Survival.stopBleeding(player) -- a medkit also closes wounds
	elseif it.kind == "food" then
		regen[player] = { rate = it.regen, left = it.duration }
		player:SetAttribute("Regen", it.duration)
	elseif it.kind == "water" then
		water[player] = os.clock() + it.duration
		player:SetAttribute("StaminaRegenMult", it.staminaMult)
	elseif it.kind == "battery" then
		player:SetAttribute("Battery", it.charge)
	end
end

local function give(player: Player, target: Instance, itemId: string)
	if typeof(target) ~= "Instance" or not target:IsA("Player") then
		return
	end
	local to = target :: Player
	local it = Config.get("Items")[itemId]
	local a, b = rootOf(player), rootOf(to)
	local sa, sb = inv.get(player), inv.get(to)
	if not it or not a or not b or not sa or not sb then
		return
	end
	-- E64: loaned test items never reach a real save
	if player:GetAttribute("TestMode") and not to:GetAttribute("TestMode") then
		Net.fire(player, "Notify", "give.test")
		return
	end
	local ok, why = Logic.canGive(
		cfg(),
		sa.items[itemId] or 0,
		sb.items[itemId] or 0,
		it.stack,
		1,
		(a.Position - b.Position).Magnitude,
		to == player
	)
	if not ok then
		Net.fire(player, "Notify", "give." .. tostring(why))
		return
	end
	if inv.takeItem(player, itemId) then
		if inv.addItem(to, itemId, 1) then
			Net.fire(player, "Notify", "give.sent", { item = it.nameKey, name = to.DisplayName })
			Net.fire(to, "Notify", "give.received", { item = it.nameKey, name = player.DisplayName })
		else
			inv.addItem(player, itemId, 1) -- receiver filled up in between: hand it back
		end
	end
end

-- E66: when each player was hurt last (anything) and got the last wound; `left` = stacks when that wound came
local hurtAt: { [Player]: number } = {}
local wounds: { [Player]: { at: number, stacks: number } } = {}

local function resetCharacter(p: Player)
	hurtAt[p], wounds[p] = nil, nil
	p:SetAttribute("Bleeding", nil)
	p:SetAttribute("Regen", nil)
	p:SetAttribute("StaminaRegenMult", nil)
	p:SetAttribute("Battery", 100)
	regen[p], water[p] = nil, nil
end

function Survival:Start()
	vitals.Damaged:Connect(function(player: Player, dmg: number, _pos: Vector3?, cause: string)
		if dmg > 0 then
			hurtAt[player] = os.clock()
		end
		if (cause == "zombie" or cause == "boss") and dmg > 0 and not player:GetAttribute("Downed") then
			if rng:NextNumber() < Logic.bleedChance(cfg(), dmg) then
				local stacks = Logic.addBleed(cfg(), player:GetAttribute("Bleeding") or 0)
				wounds[player] = { at = os.clock(), stacks = stacks }
				player:SetAttribute("Bleeding", stacks)
			end
		end
	end)
	items.Used:Connect(onUsed)
	Net.on("GiveItem", give)
	for _, p in Players:GetPlayers() do
		p.CharacterAdded:Connect(function()
			resetCharacter(p)
		end)
		resetCharacter(p)
	end
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			resetCharacter(p)
		end)
	end)
	Players.PlayerRemoving:Connect(function(p)
		regen[p], water[p] = nil, nil
		hurtAt[p], wounds[p] = nil, nil
	end)
	local TICK = 0.5
	task.spawn(function()
		while true do
			task.wait(TICK)
			local c, now = cfg(), os.clock()
			for _, p in Players:GetPlayers() do
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if not hum or hum.Health <= 0 then
					continue
				end
				local ease = Config.get("Balance").ease
				local stacks = p:GetAttribute("Bleeding") or 0
				local wound = wounds[p]
				if stacks > 0 and wound then
					local left =
						math.min(stacks, Logic.woundsLeft(ease.woundCloses, wound.stacks, now - wound.at))
					if left < stacks then
						stacks = left
						p:SetAttribute("Bleeding", left > 0 and left or nil)
					end
				end
				if stacks == 0 and not p:GetAttribute("Downed") then
					local since = now - (hurtAt[p] or 0)
					local back = Logic.recover(ease.recover, hum.Health, hum.MaxHealth, since, TICK)
					if back > 0 then
						vitals.heal(p, back)
					end
				end
				if stacks > 0 and not p:GetAttribute("Downed") then
					vitals.damage(p, Logic.bleedDamage(c, stacks, TICK), nil, "bleed")
				end
				local r = regen[p]
				if r then
					local heal
					heal, r.left = Logic.regenTick(r.rate, r.left, TICK)
					vitals.heal(p, heal)
					p:SetAttribute("Regen", r.left > 0 and r.left or nil)
					if r.left <= 0 then
						regen[p] = nil
					end
				end
				if water[p] and now > water[p] then
					water[p] = nil
					p:SetAttribute("StaminaRegenMult", nil)
				end
				local lit = p:GetAttribute("FlashlightOn") == true
				if lit then
					local drains = not Config.get("Balance").flashlight.endless -- E48: endless battery
					local charge = Logic.batteryAfter(c, p:GetAttribute("Battery") or 100, TICK, drains)
					p:SetAttribute("Battery", charge)
					if charge <= 0 then
						stance.setFlashlight(p, false)
						Net.fire(p, "Notify", "survival.batteryDead")
					end
				end
			end
		end
	end)
end

return Survival
