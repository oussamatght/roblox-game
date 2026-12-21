--!strict
-- Phase E30 (owner: "make sure I can hold 6 weapons and can drop them"): X drops the held weapon. It lands on the
-- ground in front of the player with a prompt; anyone (the owner or a squadmate) can pick it up into a free slot.
-- A weapon you own stays owned when dropped (re-equip it from the Armory / inventory); a picked-up weapon you don't
-- own is held for this session. Numbers: Config/KillDrops.weaponDrop.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Server)
local Stats = require(Shared.Logic.Stats)
local AttachmentModels = require(Shared.Models.AttachmentModels)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("WeaponDrop")
local D = {}
D.Deps = { "InventoryService", "PrefabService" }

local inv, prefabs: any
local live: { Model } = {}

function D:Init(all)
	inv, prefabs = all.InventoryService, all.PrefabService
end

local function cfg(): any
	return Config.get("KillDrops").weaponDrop
end

local function folder(): Folder
	local f = Workspace:FindFirstChild("DroppedWeapons")
	if not f then
		f = Instance.new("Folder")
		f.Name = "DroppedWeapons"
		f.Parent = Workspace
	end
	return f :: Folder
end

local function ground(pos: Vector3, ignore: { Instance }): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -30, 0), params)
	return if hit then hit.Position else pos
end

local function remove(m: Model)
	local i = table.find(live, m)
	if i then
		table.remove(live, i)
	end
	m:Destroy()
end

-- places weapon `id` on the ground at `at` (attachments drawn as fitted); returns the model
function D.place(id: string, at: Vector3, fitted: { [string]: string }?, ignore: { Instance }?): Model?
	local w = Config.get("Weapons")[id]
	local prefab = prefabs.get("Weapons", id)
	if type(w) ~= "table" or not prefab then
		return nil
	end
	while #live >= cfg().maxActive do
		remove(live[1])
	end
	local m = prefab:Clone()
	if w.kind ~= "melee" then
		AttachmentModels.fit(m, Stats.fitted(w, fitted), Config.get("Attachments"))
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch = true, false, false
			d.CanQuery = d == m.PrimaryPart
		end
	end
	local _, size = m:GetBoundingBox()
	local base = ground(at, ignore or {})
	-- lying on its side on the ground, turned a little at random
	m:PivotTo(
		CFrame.new(base + Vector3.new(0, size.X / 2 + 0.05, 0))
			* CFrame.Angles(0, math.rad(math.random(0, 359)), math.rad(90))
	)
	m.Name = "Dropped_" .. id
	m:SetAttribute("WeaponId", id)
	m:SetAttribute("Expires", Workspace:GetServerTimeNow() + cfg().lifetime)
	local root = m.PrimaryPart :: BasePart
	root:SetAttribute("LocKey", w.nameKey)
	root:SetAttribute("ActionKey", "drop.pickup")
	local pp = Instance.new("ProximityPrompt")
	pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = cfg().hold, cfg().range, false
	pp.Parent = root
	pp.Triggered:Connect(function(p: Player)
		if not m.Parent then
			return
		end
		local slot = inv.giveWeapon(p, id)
		if slot then
			Net.fire(p, "Notify", "drop.pickedup", { name = w.nameKey })
			remove(m)
		else
			Net.fire(p, "Notify", "drop.slotsfull")
		end
	end)
	m.Parent = folder()
	table.insert(live, m)
	task.delay(cfg().lifetime, function()
		if m.Parent then
			remove(m)
		end
	end)
	return m
end

function D.drop(p: Player, slot: string): boolean
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or hum.SeatPart or p:GetAttribute("Downed") then
		return false
	end
	local st = inv.get(p)
	local id = st and st.slots[slot]
	if not id or id == "" then
		return false
	end
	local fitted = st.attachments[id]
	if not inv.removeSlot(p, slot) then
		return false
	end
	local at = root.Position + root.CFrame.LookVector * cfg().forward
	D.place(id, at, fitted, { char })
	Net.fire(p, "Notify", "drop.weapon", { name = Config.get("Weapons")[id].nameKey })
	log:info("%s dropped %s", p.Name, id)
	return true
end

function D:Start()
	inv.Dropped:Connect(function(p: Player, slot: string)
		D.drop(p, slot)
	end)
end

return D
