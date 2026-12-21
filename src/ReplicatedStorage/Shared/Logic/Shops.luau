--!strict
-- Pure shop logic: build offers from configs, price with discounts, validate a purchase. Used by server (authority) and client (display).
local S = {}

export type Offer = {
	id: string,
	kind: string,
	nameKey: string,
	price: number,
	currency: string,
	level: number,
	tier: number,
	ammoType: string?,
	owned: boolean?,
	amount: number?,
	world: number?, -- Phase E23: the campaign world that unlocks it
}

local TIER_DISCOUNT_PER_MEDICAL_TIER = 0.05

function S.rarityTier(shops: any, rarity: string): number
	return shops.rarityTier[rarity] or 1
end

-- Offers for a shop given the player's profile. Does not hide locked offers; `canBuy` explains why not.
function S.offers(shopId: string, cfg: any, profile: any): { Offer }
	local shops, weapons, atts, items, ammo = cfg.Shops, cfg.Weapons, cfg.Attachments, cfg.Items, cfg.Ammo
	local cosmetics = cfg.Market and cfg.Market.cosmetics
	local out: { Offer } = {}
	local kinds = shops.shops[shopId].kinds
	local function has(k: string): boolean
		return table.find(kinds, k) ~= nil
	end
	if has("weapon") then
		for id, w in weapons do
			if w.price > 0 then
				table.insert(out, {
					id = id,
					kind = "weapon",
					nameKey = w.nameKey,
					price = w.price,
					currency = "credits",
					level = w.level,
					tier = S.rarityTier(shops, w.rarity),
					owned = profile.owned.weapons[id] == true,
					world = cfg.Campaign and cfg.Campaign.weaponWorld[id] or nil, -- Phase E23
				})
			end
		end
	end
	if has("attachment") then
		for id, a in atts do
			table.insert(out, {
				id = id,
				kind = "attachment",
				nameKey = a.nameKey,
				price = a.price,
				currency = "credits",
				level = a.level,
				tier = 1,
				owned = profile.unlocks["att_" .. id] == true,
				world = cfg.Campaign and cfg.Campaign.attachmentWorld[id] or nil, -- Phase E23
			})
		end
	end
	if has("ammo") then
		for id, a in ammo do
			table.insert(out, {
				id = id,
				kind = "ammo",
				nameKey = a.nameKey,
				price = a.price,
				currency = "credits",
				level = 1,
				tier = 1,
				ammoType = id,
				amount = a.pack,
			})
		end
	end
	if has("throwable") then
		for _, id in shops.throwables do
			local it = items[id]
			table.insert(out, {
				id = id,
				kind = "item",
				nameKey = it.nameKey,
				price = it.price,
				currency = "credits",
				level = 1,
				tier = 1,
			})
		end
	end
	if has("consumable") then
		for _, id in shops.consumables do
			local it = items[id]
			table.insert(out, {
				id = id,
				kind = "item",
				nameKey = it.nameKey,
				price = it.price,
				currency = "credits",
				level = 1,
				tier = 1,
			})
		end
	end
	if has("material") then
		for _, id in shops.materials do
			local it = items[id]
			table.insert(out, {
				id = id,
				kind = "item",
				nameKey = it.nameKey,
				price = it.price,
				currency = "credits",
				level = 1,
				tier = 1,
			})
		end
	end
	if has("cosmetic") and cosmetics then
		local owned = (profile.owned and profile.owned.cosmetics) or {}
		for id, c in cosmetics do
			if c.award and not owned[id] then
				continue -- Phase E11: award gear is earned, not sold (owned award gear still shows so it can be worn)
			end
			table.insert(out, {
				id = id,
				kind = "cosmetic",
				nameKey = c.nameKey,
				price = c.price,
				currency = c.currency,
				level = c.level,
				tier = 1,
				owned = owned[id] == true,
			})
		end
	end
	if has("vehicle") and cfg.Vehicles then
		for id, v in cfg.Vehicles.vehicles do
			if v.price > 0 then
				table.insert(out, {
					id = id,
					kind = "vehicle",
					nameKey = v.nameKey,
					price = v.price,
					currency = "credits",
					level = v.level,
					tier = 1 + v.garageTier,
					owned = profile.owned.vehicles[id] == true,
				})
			end
		end
	end
	if has("meal") then
		for id, m in shops.meals do
			table.insert(out, {
				id = id,
				kind = "meal",
				nameKey = m.nameKey,
				price = m.price,
				currency = "credits",
				level = 1,
				tier = m.tier,
			})
		end
	end
	if has("craft") then
		for id, r in shops.recipes do
			table.insert(out, {
				id = id,
				kind = "craft",
				nameKey = r.nameKey,
				price = r.scrap,
				currency = "scrap",
				level = 1,
				tier = r.tier,
				materials = r.materials,
			})
		end
	end
	table.sort(out, function(a, b)
		if a.kind ~= b.kind then
			return a.kind < b.kind
		end
		if a.price ~= b.price then
			return a.price < b.price
		end
		return a.id < b.id
	end)
	return out
end

-- Credit price after the player's Medical-tier discount (consumables only).
function S.price(offer: Offer, profile: any): number
	local p = offer.price
	if offer.kind == "item" and offer.currency == "credits" then
		local tier = (profile.base and profile.base.medical) or 0
		p = math.floor(p * (1 - TIER_DISCOUNT_PER_MEDICAL_TIER * tier) + 0.5)
	end
	return p
end

function S.repRank(profile: any, rep: any, faction: string): number
	local pts = (profile.reputation and profile.reputation[faction]) or 0
	local r = 0
	for i, t in rep.thresholds do
		if pts >= t then
			r = i
		end
	end
	return r
end

-- Returns ok, reason. reason in: "owned" | "level" | "rep" | "tier" | "funds" | "stock"
-- rep (optional) = Config.Reputation: faction-gated offers need that faction's rank.
function S.canBuy(offer: Offer, profile: any, shopTier: number, rep: any?): (boolean, string?)
	if offer.owned then
		return false, "owned"
	end
	-- Phase E23: weapons and attachments are sold once the world that brings them is unlocked
	-- (checked before the level so the shop says which world to finish)
	local wsave = profile.story and profile.story.worlds
	if offer.world and offer.world > 1 and wsave and not (wsave.unlocked and wsave.unlocked[offer.world]) then
		return false, "world"
	end
	if profile.level < offer.level then
		return false, "level"
	end
	local gate = rep and rep.gates[offer.id]
	if gate and S.repRank(profile, rep, gate.faction) < gate.rank then
		return false, "rep"
	end
	if shopTier < offer.tier then
		return false, "tier"
	end
	if (profile[offer.currency] or 0) < S.price(offer, profile) then
		return false, "funds"
	end
	return true, nil
end

-- Upgrade cost for the NEXT tier, or nil at max. Returns {credits, scrap, tokens}.
function S.upgradeCost(def: any, current: number): { [string]: number }?
	if current >= def.maxTier then
		return nil
	end
	local n = current + 1
	return { credits = def.cost.credits[n], scrap = def.cost.scrap[n], tokens = def.cost.tokens[n] }
end

function S.canUpgrade(id: string, def: any, all: any, profile: any): (boolean, string?)
	local cur = profile.base[id] or 0
	local cost = S.upgradeCost(def, cur)
	if not cost then
		return false, "max"
	end
	if profile.level < def.level then
		return false, "level"
	end
	for req, tier in def.requires or {} do
		if (profile.base[req] or 0) < tier then
			return false, "requires"
		end
	end
	for cur2, amount in cost do
		if (profile[cur2] or 0) < amount then
			return false, "funds"
		end
	end
	return true, nil
end

return S
