--!strict
-- Operator cosmetics (Phase E3): helmet + plate carrier bought at the Outfitter. Purely visual (no stats). Ownership in
-- profile.owned.cosmetics, selection in profile.cosmetic = { helmet = id | "", vest = id | "" }. The gear is welded
-- onto the character every spawn so the squad sees it; the camera already hides your own character in first person.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Server)
local Config = require(Shared.Config)
local ItemModels = require(Shared.Models.ItemModels)

local Outfit = {}
Outfit.Deps = { "DataService" }

local data: any

function Outfit:Init(all)
	data = all.DataService
end

local ANCHOR = { helmet = { "Head" }, vest = { "UpperTorso", "Torso" } }

local function anchorPart(char: Model, slot: string): BasePart?
	for _, name in ANCHOR[slot] do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			return p
		end
	end
	return nil
end

local function setHatsHidden(char: Model, hidden: boolean)
	for _, acc in char:GetChildren() do
		if acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hat then
			local h = acc:FindFirstChild("Handle") :: BasePart?
			if h then
				h.Transparency = hidden and 1 or 0
			end
		end
	end
end

function Outfit.apply(player: Player)
	local char = player.Character
	local profile = data.get(player)
	if not char or not profile then
		return
	end
	local cosmetics = Config.get("Market").cosmetics
	for _, slot in { "helmet", "vest" } do
		local old = char:FindFirstChild("Gear_" .. slot)
		if old then
			old:Destroy()
		end
		local id = profile.cosmetic[slot]
		local def = id and id ~= "" and cosmetics[id]
		local at = anchorPart(char, slot)
		if def and at and profile.owned.cosmetics[id] then
			local col = Color3.fromRGB(def.color[1], def.color[2], def.color[3])
			local m = slot == "helmet" and ItemModels.helmet(col) or ItemModels.vest(col)
			m.Name = "Gear_" .. slot
			m:PivotTo(at.CFrame)
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = at, m.PrimaryPart
			w.Parent = m.PrimaryPart
			m.Parent = char
		end
		if slot == "helmet" then
			setHatsHidden(char, def ~= nil and def ~= false)
		end
	end
end

function Outfit:Start()
	Net.on("CosmeticEquip", function(player, slot, id)
		local profile = data.get(player)
		if not profile then
			return false
		end
		if id ~= "" then
			local def = Config.get("Market").cosmetics[id]
			if not def or def.slot ~= slot or not profile.owned.cosmetics[id] then
				return false
			end
		end
		profile.cosmetic[slot] = id
		Outfit.apply(player)
		return true
	end)
	local function hook(p: Player)
		p.CharacterAppearanceLoaded:Connect(function()
			Outfit.apply(p)
		end)
		if p.Character then
			Outfit.apply(p)
		end
	end
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerAdded:Connect(hook)
	data.Loaded:Connect(function(p)
		Outfit.apply(p)
	end)
end

return Outfit
