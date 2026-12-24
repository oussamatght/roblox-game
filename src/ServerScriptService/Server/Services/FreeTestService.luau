--!strict
-- Phase E64: the free test shop (TEST button > Free shop; every player, Config/PublicTest.free). The first item taken
-- puts the player in TEST MODE: DataService keeps a copy of the real progress and saves only that copy, the live
-- profile gets a full wallet and a high level, and everything buyable is free by category (Logic/FreeTest). Leaving the
-- server ends test mode; the next visit starts with the real progress.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Catalogue = require(Shared.Logic.FreeTest)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)
local Players = game:GetService("Players")

local log = Logger.new("FreeTest")
local Free = {}
Free.Deps = {
	"DataService",
	"EconomyService",
	"ProgressionService",
	"InventoryService",
	"AmmoService",
	"ShopService",
	"OutfitService",
	"SkillService",
	"SupplyService",
	"VehicleService",
	"FortBuildService",
}

local svc: any
local list: { Catalogue.Category } = {}
local last: { [Player]: number } = {}
local lastVehicle: { [Player]: number } = {}
local conn: RBXScriptConnection? = nil

function Free:Init(all)
	svc = all
end

function Free.configs(): any
	local out = {}
	for _, name in
		{
			"Vehicles",
			"Weapons",
			"Attachments",
			"Ammo",
			"Items",
			"Shops",
			"Market",
			"Skills",
			"BaseUpgrades",
			"FortBuild",
			"Supplies",
		}
	do
		out[name] = Config.get(name)
	end
	return out
end

-- into test mode (once): wallet and level; real progress stays as it is in DataService
function Free.begin(p: Player): boolean
	if svc.DataService.inTest(p) then
		return true
	end
	if not svc.DataService.beginTest(p) then
		return false
	end
	local cfg, prof = Config.get("PublicTest").free, svc.DataService.get(p)
	prof.level = math.max(prof.level, math.min(cfg.level, Config.get("Progression").maxLevel))
	p:SetAttribute("Level", prof.level)
	for cur, want in cfg.wallet do
		local add = want - (prof[cur] or 0)
		if add > 0 then
			svc.EconomyService.add(p, cur, add, "test")
		end
	end
	Net.fire(p, "ProfileUpdate", { level = prof.level })
	Net.fire(p, "Notify", "test.free.on")
	log:info("%s entered test mode", p.Name)
	return true
end

local give: { [string]: (Player, any, string) -> (boolean, string?) } = {}

local function vehicle(p: Player, _: any, id: string): (boolean, string?)
	local wait = Config.get("PublicTest").free.vehicleGap - (os.clock() - (lastVehicle[p] or -1e9))
	if wait > 0 then
		return false, "wait"
	end
	-- already sitting in one: get out of it first, so the next tap simply swaps the vehicle
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and p:GetAttribute("VehicleRole") then
		hum.Sit = false
		local till = os.clock() + 1.5
		while p:GetAttribute("VehicleRole") and os.clock() < till do
			task.wait(0.1)
		end
	end
	local ok, why = svc.VehicleService.testDrive(p, id, true)
	if ok then
		lastVehicle[p] = os.clock()
	end
	return ok, why
end
give.german, give.tanks, give.cars, give.air = vehicle, vehicle, vehicle, vehicle

give.paints = function(p, prof, id)
	for v in Config.get("Vehicles").vehicles do
		local e = prof.vehiclePaint[v] or { owned = { factory = true }, current = "factory" }
		e.owned[id], e.current = true, id
		prof.vehiclePaint[v] = e
	end
	svc.VehicleService.repaint(p)
	return true, nil
end
give.weapons = function(p, prof, id)
	prof.owned.weapons[id] = true
	return svc.InventoryService.adminHold(p, id), nil
end
give.attachments = function(p, prof, id)
	prof.unlocks["att_" .. id] = true
	svc.InventoryService.refresh(p)
	return true, nil
end
give.ammo = function(p, _, id)
	svc.AmmoService.add(p, id, 1e6)
	return true, nil
end
local function item(p: Player, _: any, id: string): (boolean, string?)
	local def = Config.get("Items")[id]
	local n = math.min(Config.get("PublicTest").free.items, def.stack or 1)
	-- a nearly full stack takes fewer
	while n > 0 do
		if svc.InventoryService.addItem(p, id, n) then
			return true, nil
		end
		n -= 1
	end
	return false, "stock"
end
give.throwables, give.consumables, give.materials = item, item, item
give.meals = function(p, prof, id)
	return svc.ShopService.serve(p, prof, id)
end
give.cosmetics = function(p, prof, id)
	prof.owned.cosmetics[id] = true
	prof.cosmetic[Config.get("Market").cosmetics[id].slot] = id
	svc.OutfitService.apply(p)
	return true, nil
end
give.supplies = function(p, prof, id)
	prof.supplies.have[id] = Config.get("Supplies").crates[id].stack
	svc.SupplyService.refresh(p)
	return true, nil
end
give.skills = function(p, prof, id)
	for node, n in Config.get("Skills").nodes do
		if n.class == id then
			prof.skills.unlocked[node] = true
		end
	end
	prof.skills.class = id
	svc.SkillService.apply(p)
	return true, nil
end
give.facilities = function(p, prof, id)
	prof.base[id] = Config.get("BaseUpgrades")[id].maxTier
	p:SetAttribute("Base_" .. id, prof.base[id])
	return true, nil
end
give.structures = function(p, _, id)
	return svc.FortBuildService.testBuild(p, id) ~= nil, nil
end

-- one item, or "*" for the whole category. Returns ok, reason, how many
function Free.take(p: Player, category: string, id: string): (boolean, string?, number)
	local cfg = Config.get("PublicTest").free
	local prof = svc.DataService.get(p)
	if not cfg.enabled or not prof or not p.Character then
		return false, "off", 0
	end
	local ids = {}
	if id == "*" then
		if not Catalogue.WHOLE[category] then
			return false, "unknown", 0
		end
		for _, c in list do
			if c.id == category then
				for _, it in c.items do
					table.insert(ids, it.id)
				end
			end
		end
	elseif Catalogue.find(list, category, id) then
		ids[1] = id
	end
	if #ids == 0 then
		return false, "unknown", 0
	end
	if not Free.begin(p) then
		return false, "off", 0
	end
	local n, why = 0, nil :: string?
	if id == "*" and category == "weapons" then
		-- all of them are yours; what you hold stays in your hands
		for _, one in ids do
			prof.owned.weapons[one] = true
		end
		svc.InventoryService.refresh(p)
		n = #ids
	else
		for _, one in ids do
			local ok, reason = give[category](p, prof, one)
			n += if ok then 1 else 0
			why = why or reason
		end
	end
	return n > 0, if n > 0 then nil else (why or "stock"), n
end

function Free:Start()
	list = Catalogue.catalogue(Free.configs())
	Net.on("FreeTest", function(p: Player, category: string, id: string)
		local t = os.clock()
		if t - (last[p] or -1e9) < Config.get("PublicTest").free.gap then
			return { ok = false, reason = "wait" }
		end
		last[p] = t
		local ok, why, n = Free.take(p, category, id)
		log:info("%s takes %s/%s: %s", p.Name, category, id, if ok then tostring(n) else tostring(why))
		return { ok = ok, reason = why, n = n }
	end)
	conn = Players.PlayerRemoving:Connect(function(p)
		last[p], lastVehicle[p] = nil, nil
	end)
end

function Free:Destroy()
	if conn then
		conn:Disconnect()
		conn = nil
	end
end

return Free
