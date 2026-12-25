--!strict
-- Slots (primary/secondary/melee), equipped weapon, attachments per weapon, consumable items, weight, worn weapon model.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Perks = require(Shared.Logic.Perks)
local Stats = require(Shared.Logic.Stats)
local GunHold = require(Shared.Logic.GunHold)
local MeshTint = require(Shared.Util.MeshTint)
local Net = require(Shared.Net.Server)
local AttachmentModels = require(Shared.Models.AttachmentModels)
local Signal = require(Shared.Util.Signal)

local Inv = {}
Inv.Deps = { "DataService", "AmmoService", "PlayerService", "PrefabService" }
Inv.Changed = Signal.new() -- (player)
Inv.Dropped = Signal.new() -- (player, slot) E30: the player asked to drop a weapon (WeaponDropService handles it)

type State = {
	slots: { [string]: string },
	equipped: string,
	attachments: { [string]: { [string]: string } },
	items: { [string]: number },
	temp: { [string]: string }, -- E30: picked-up weapons you don't own, by slot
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
	-- E30: the fitted attachments (and a sniper's built-in scope) on the gun the squad sees
	local id = st.slots[st.equipped]
	local cfg = Config.get("Weapons")[id]
	if cfg and cfg.kind ~= "melee" then
		AttachmentModels.fit(m, Stats.fitted(cfg, st.attachments[id]), Config.get("Attachments"))
	end
	local hold = Config.get("ThirdPerson").hold
	m:ScaleTo(m:GetScale() * hold.size)
	MeshTint.refit(m) -- tinted meshes do not follow ScaleTo by themselves
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.Massless, d.CanQuery = false, false, true, false
		end
	end
	local root = m.PrimaryPart :: BasePart
	-- H6: every part keeps its place on the gun (only the receiver used to follow the hand: friends saw no gun)
	local grip = Vector3.zero
	for _, name in Config.get("Viewmodel").arms.gripParts do
		local p = m:FindFirstChild(name, true)
		if p and p:IsA("BasePart") then
			grip = root.CFrame:PointToObjectSpace(p.Position)
			break
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("Weld") then
			d:Destroy()
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = root, d, root.CFrame:ToObjectSpace(d.CFrame)
			w.Parent = d
		end
	end
	local weld = Instance.new("Weld")
	weld.Name = "Hold"
	weld.Part0, weld.Part1 = hand, root
	weld.C0 = GunHold.inHand(grip + Vector3.new(0, hold.gripUp, 0), hold.palm)
	weld.Parent = root
	local category = m:GetAttribute("Category")
	m:SetAttribute("Hold", if category == "melee" or category == "pistol" then category else "rifle")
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
	-- E30: what the player holds, for screens that compare attachments (shop) without asking the server
	player:SetAttribute("HeldWeapon", id or "")
	if not id or id == "" then
		return
	end
	local fitted = {}
	for slot, att in s.attachments[id] or {} do
		table.insert(fitted, slot .. "=" .. att)
	end
	player:SetAttribute("HeldAttachments", table.concat(fitted, ";"))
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

-- Phase E30: fit (attId) or remove (nil) an attachment on one of your weapons; saved in the profile. Checks: the
-- weapon is yours, it is a gun (no melee / launcher), the attachment is unlocked and goes in that slot.
function Inv.fitAttachment(player: Player, weaponId: string, slot: string, attId: string?): boolean
	local s, p = states[player], data.get(player)
	local w = Config.get("Weapons")[weaponId]
	local att = attId and Config.get("Attachments")[attId]
	if not s or not p or type(w) ~= "table" or w.kind == "melee" or w.category == "special" then
		return false
	end
	if not p.owned.weapons[weaponId] then
		return false
	end
	if attId and (not att or att.slot ~= slot or not p.unlocks["att_" .. attId]) then
		return false
	end
	if not table.find({ "optic", "muzzle", "under", "mag", "light" }, slot) then
		return false
	end
	s.attachments[weaponId] = s.attachments[weaponId] or {}
	s.attachments[weaponId][slot] = attId
	p.attachments = p.attachments or {}
	p.attachments[weaponId] = table.clone(s.attachments[weaponId])
	Inv.refresh(player)
	return true
end

-- Phase E30 (owner: "make sure I can hold 6 weapons and drop them"): takes the weapon out of a slot (and out of the
-- saved loadout; you still own it and can equip it again from the Armory or the inventory). Returns its id.
function Inv.removeSlot(player: Player, slot: string): string?
	local s, p = states[player], data.get(player)
	local id = s and s.slots[slot]
	if not s or not id or id == "" then
		return nil
	end
	s.slots[slot] = ""
	s.temp[slot] = nil
	if p and p.loadout[slot] == id then
		p.loadout[slot] = ""
	end
	if s.equipped == slot then
		for _, other in { "primary", "secondary", "slot4", "slot5", "slot6", "melee" } do
			if s.slots[other] ~= "" then
				(s :: any).equipped = ""
				Inv.equip(player, other)
				break
			end
		end
		if s.equipped == slot or s.equipped == "" then
			s.equipped = slot
			wear(player, s)
		end
	end
	Inv.push(player)
	return id
end

-- puts a picked-up weapon in the first empty slot (saved if you own it, else held for this life). Returns the slot.
function Inv.giveWeapon(player: Player, id: string): string?
	local s, p = states[player], data.get(player)
	local cfg = Config.get("Weapons")[id]
	if not s or type(cfg) ~= "table" then
		return nil
	end
	for _, slot in { "primary", "secondary", "melee", "slot4", "slot5", "slot6" } do
		if s.slots[slot] == "" then
			s.slots[slot] = id
			if p and p.owned.weapons[id] then
				p.loadout[slot] = id
			else
				s.temp[slot] = id -- not yours: kept through loadout refreshes until dropped or you leave
			end
			if cfg.kind ~= "melee" then
				ammo.initWeapon(player, id, Inv.effective(player, id).mag)
			end
			(s :: any).equipped = ""
			Inv.equip(player, slot)
			Inv.push(player)
			return slot
		end
	end
	return nil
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
			s.temp[slot] = nil
			ammo.initWeapon(player, id, Inv.effective(player, id).mag)
		else
			s.slots[slot] = s.temp[slot] or "" -- E30: a picked-up weapon you don't own stays in its slot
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
	local loadout = p and p.loadout
		or { primary = "HORNET", secondary = "P9", melee = "KNIFE", slot4 = "", slot5 = "", slot6 = "" }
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
		attachments = {}, -- E30: filled from the profile below (fitted attachments are saved per weapon)
		items = { MEDKIT = 1 },
		temp = {},
		reloadId = 0,
		shot = { lastShot = 0, reloadingUntil = 0, index = 0, heat = 0, sched = 0 },
		model = nil,
	}
	if p then
		p.attachments = p.attachments or {}
		for weaponId, bySlot in p.attachments do
			states[player].attachments[weaponId] = table.clone(bySlot)
		end
	end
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
		Inv.fitAttachment(player, weaponId, slot, attId)
	end)
	Net.on("DropWeapon", function(player, slot)
		Inv.Dropped:Fire(player, slot)
	end)
	Players.PlayerRemoving:Connect(function(p)
		states[p] = nil
	end)
end

return Inv
