--!strict
-- Slots (primary/secondary/melee), equipped weapon, attachments per weapon, consumable items, weight, worn weapon model.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Perks = require(Shared.Logic.Perks)
local Stats = require(Shared.Logic.Stats)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)

local Inv = {}
Inv.Deps = { "DataService", "AmmoService", "PlayerService", "PrefabService" }
Inv.Changed = Signal.new() -- (player)

type State = {
	slots: { [string]: string },
	equipped: string,
	attachments: { [string]: { [string]: string } },
	items: { [string]: number },
	reloadId: number,
	shot: { lastShot: number, reloadingUntil: number, index: number, heat: number, sched: number },
	model: Model?,
}
local states: { [Player]: State } = {}
local data, ammo, prefabs: any

function Inv:Init(all)
	data, ammo, prefabs = all.DataService, all.AmmoService, all.PrefabService
end

function Inv.get(player: Player): State?
	return states[player]
end

function Inv.equippedId(player: Player): string?
	local s = states[player]
	return s and s.slots[s.equipped]
end

-- Effective stats for the weapon the player holds (attachments applied).
function Inv.effective(player: Player, weaponId: string): any
	local s = states[player]
	return Stats.effective(
		Config.get("Weapons")[weaponId],
		s and s.attachments[weaponId],
		Config.get("Attachments")
	)
end

function Inv.weight(player: Player): number
	local s = states[player]
	if not s then
		return 0
	end
	local w, weapons, items, ammoCfg = 0, Config.get("Weapons"), Config.get("Items"), Config.get("Ammo")
	for _, id in s.slots do
		if id == "" then
			continue
		end
		w += weapons[id].weight
	end
	for id, n in s.items do
		w += items[id].weight * n
	end
	for t, n in ammo.get(player).reserve do
		w += ammoCfg[t].weight * n
	end
	return w
end

function Inv.speedFactor(player: Player): number
	return Stats.speedFactor(Inv.weight(player) * Perks.mult(player, "LoadMult"), 18, 40)
end

local function wear(player: Player, st: State)
	if st.model then
		st.model:Destroy()
		st.model = nil
	end
	local char = player.Character
	local hand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then
		return
	end
	local prefab = prefabs.get("Weapons", st.slots[st.equipped])
	if not prefab then
		return
	end
	local m = prefab:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.Massless, d.CanQuery = false, false, true, false
		end
	end
	local root = m.PrimaryPart :: BasePart
	root.CFrame = hand.CFrame * CFrame.new(0, -0.4, -0.3) * CFrame.Angles(0, math.rad(180), 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = hand, root
	weld.Parent = root
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = root, d
			w.Parent = d
		end
	end
	m.Name = "HeldWeapon"
	m.Parent = char
	st.model = m
end

function Inv.push(player: Player)
	local s = states[player]
	if not s then
		return
	end
	Net.fire(
		player,
		"LoadoutUpdate",
		{ slots = s.slots, equipped = s.equipped, attachments = s.attachments, items = s.items }
	)
	local id = s.slots[s.equipped]
	if not id or id == "" then
		return
	end
	if Config.get("Weapons")[id].kind ~= "melee" then
		ammo.push(player, id)
	end
	Inv.Changed:Fire(player)
end

function Inv.equip(player: Player, slot: string): boolean
	local s = states[player]
	if not s or not s.slots[slot] or s.slots[slot] == "" or s.equipped == slot then
		return false
	end
	s.equipped = slot
	s.reloadId += 1 -- cancels in-flight reload
	s.shot.reloadingUntil = 0
	s.shot.lastShot = os.clock() - 0.2 -- small draw delay
	s.shot.sched = s.shot.lastShot
	wear(player, s)
	Inv.push(player)
	return true
end

function Inv.addItem(player: Player, itemId: string, n: number): boolean
	local s, cfg = states[player], Config.get("Items")[itemId]
	if not s or not cfg then
		return false
	end
	local cur = s.items[itemId] or 0
	if cur >= cfg.stack then
		return false
	end
	s.items[itemId] = math.min(cfg.stack, cur + n)
	Inv.push(player)
	return true
end

function Inv.takeItem(player: Player, itemId: string): boolean
	local s = states[player]
	if not s or (s.items[itemId] or 0) <= 0 then
		return false
	end
	s.items[itemId] -= 1
	if s.items[itemId] == 0 then
		s.items[itemId] = nil
	end
	Inv.push(player)
	return true
end

-- remove n of an item atomically (all or nothing); used by crafting with materials
function Inv.take(player: Player, itemId: string, n: number): boolean
	local s = states[player]
	if not s or n < 1 or (s.items[itemId] or 0) < n then
		return false
	end
	s.items[itemId] -= n
	if s.items[itemId] == 0 then
		s.items[itemId] = nil
	end
	Inv.push(player)
	return true
end

-- Re-reads the loadout from the profile (after shop changes) and (re)initializes ammo.
-- Phase E14b: admin/Studio testing aid (AdminService `weapon <id>`): put a weapon in the slot its category uses and
-- hold it, without touching the saved loadout or ownership.
function Inv.adminHold(player: Player, id: string): boolean
	local s = states[player]
	local cfg = Config.get("Weapons")[id]
	if not s or type(cfg) ~= "table" or not cfg.category then
		return false
	end
	local slot = if cfg.kind == "melee"
		then "melee"
		elseif cfg.category == "pistol" then "secondary"
		else "primary"
	s.slots[slot] = id
	if cfg.kind ~= "melee" then
		ammo.initWeapon(player, id, Inv.effective(player, id).mag)
	end
	(s :: any).equipped = "" -- force the equip below to re-wear and push
	return Inv.equip(player, slot)
end

function Inv.refresh(player: Player)
	local p = data.get(player)
	local s = states[player]
	if not p or not s then
		return
	end
	local weapons = Config.get("Weapons")
	for _, slot in { "primary", "secondary", "melee", "slot4", "slot5", "slot6" } do
		local id = p.loadout[slot]
		if id and id ~= "" and weapons[id] and p.owned.weapons[id] then
			s.slots[slot] = id
			ammo.initWeapon(player, id, Inv.effective(player, id).mag)
		else
			s.slots[slot] = ""
		end
	end
	wear(player, s)
	Inv.push(player)
end

local function setup(player: Player)
	if states[player] then
		return
	end
	local p = data.get(player)
	local loadout = p and p.loadout or { primary = "HORNET", secondary = "P9", melee = "KNIFE", slot4 = "", slot5 = "", slot6 = "" }
	states[player] = {
		slots = {
			primary = loadout.primary or "",
			secondary = loadout.secondary or "",
			melee = loadout.melee or "",
			slot4 = loadout.slot4 or "",
			slot5 = loadout.slot5 or "",
			slot6 = loadout.slot6 or "",
		},
		equipped = "primary",
		attachments = {},
		items = { MEDKIT = 1 },
		reloadId = 0,
		shot = { lastShot = 0, reloadingUntil = 0, index = 0, heat = 0, sched = 0 },
		model = nil,
	}
	ammo.reset(player)
	Inv.refresh(player)
end

function Inv:Start()
	data.Loaded:Connect(function(player)
		if player.Character then
			setup(player)
		end
	end)
	local function onChar(player: Player, char: Model)
		if data.get(player) then
			setup(player)
		end
		char:WaitForChild("Humanoid", 5)
		local s = states[player]
		if s then
			task.defer(wear, player, s)
		end
	end
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function(c)
			onChar(p, c)
		end)
	end)
	for _, p in Players:GetPlayers() do
		if p.Character then
			onChar(p, p.Character)
		end
		p.CharacterAdded:Connect(function(c)
			onChar(p, c)
		end)
	end
	Net.on("EquipSlot", function(player, slot)
		Inv.equip(player, slot)
	end)
	Net.on("AttachmentEquip", function(player, weaponId, slot, attId)
		local s, p = states[player], data.get(player)
		local att = attId and Config.get("Attachments")[attId]
		if not s or not p or (attId and (not att or att.slot ~= slot or not p.unlocks["att_" .. attId])) then
			return
		end
		s.attachments[weaponId] = s.attachments[weaponId] or {}
		s.attachments[weaponId][slot] = attId
		Inv.refresh(player)
	end)
	Players.PlayerRemoving:Connect(function(p)
		states[p] = nil
	end)
end

return Inv
