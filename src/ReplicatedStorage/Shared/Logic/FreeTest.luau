--!strict
-- Phase E64: the catalogue of the free test shop: everything a player can buy anywhere in the game, by category. Built
-- from the same configs as the real shops, so a new gun or tank shows up here by itself. Pure (panel, server, spec).
local F = {}

export type Item = { id: string, nameKey: string, group: string? }
export type Category = { id: string, items: { Item } }

local WEAPON_CLASSES = { "pistol", "assault", "smg", "shotgun", "sniper", "lmg", "special", "melee" }

local function byName(list: { Item }): { Item }
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

local function vehicles(cfg: any, want: (any) -> boolean): { Item }
	local all = cfg.Vehicles.vehicles
	local out: { Item } = {}
	for id, v in all do
		if want(v) then
			table.insert(out, { id = id, nameKey = v.nameKey })
		end
	end
	table.sort(out, function(a, b)
		local va, vb = all[a.id], all[b.id]
		if va.price ~= vb.price then
			return va.price < vb.price
		end
		return a.id < b.id
	end)
	return out
end

local function items(cfg: any, ids: { string }): { Item }
	local out: { Item } = {}
	for _, id in ids do
		table.insert(out, { id = id, nameKey = cfg.Items[id].nameKey })
	end
	return out
end

-- cfg: the configs by name (Vehicles, Weapons, Attachments, Ammo, Items, Shops, Market, Skills, BaseUpgrades,
-- FortBuild, Supplies)
function F.catalogue(cfg: any): { Category }
	local out: { Category } = {}
	local function add(id: string, list: { Item })
		table.insert(out, { id = id, items = list })
	end
	add(
		"german",
		vehicles(cfg, function(v)
			return v.origin == "german"
		end)
	)
	add(
		"tanks",
		vehicles(cfg, function(v)
			return v.class == "tracked" and v.origin ~= "german"
		end)
	)
	add(
		"cars",
		vehicles(cfg, function(v)
			return v.class == "wheeled" or v.class == "bike"
		end)
	)
	add(
		"air",
		vehicles(cfg, function(v)
			return v.class == "heli" or v.class == "plane"
		end)
	)
	local paints: { Item } = {}
	for _, p in cfg.Vehicles.paints do
		table.insert(paints, { id = p.id, nameKey = p.nameKey })
	end
	add("paints", paints)

	local guns: { Item } = {}
	for _, cls in WEAPON_CLASSES do
		local list: { Item } = {}
		for id, w in cfg.Weapons do
			if type(w) == "table" and w.category == cls then
				table.insert(list, { id = id, nameKey = w.nameKey, group = "shop.wcat." .. cls })
			end
		end
		table.sort(list, function(a, b)
			local wa, wb = cfg.Weapons[a.id], cfg.Weapons[b.id]
			if wa.level ~= wb.level then
				return wa.level < wb.level
			end
			return a.id < b.id
		end)
		table.move(list, 1, #list, #guns + 1, guns)
	end
	add("weapons", guns)
	local atts: { Item } = {}
	for id, a in cfg.Attachments do
		table.insert(atts, { id = id, nameKey = a.nameKey })
	end
	add("attachments", byName(atts))
	local ammo: { Item } = {}
	for id, a in cfg.Ammo do
		table.insert(ammo, { id = id, nameKey = a.nameKey })
	end
	add("ammo", byName(ammo))
	add("throwables", items(cfg, cfg.Shops.throwables))
	add("consumables", items(cfg, cfg.Shops.consumables))
	add("materials", items(cfg, cfg.Shops.materials))
	local meals: { Item } = {}
	for id, m in cfg.Shops.meals do
		table.insert(meals, { id = id, nameKey = m.nameKey })
	end
	add("meals", byName(meals))
	local gear: { Item } = {}
	for id, c in cfg.Market.cosmetics do
		table.insert(gear, { id = id, nameKey = c.nameKey })
	end
	add("cosmetics", byName(gear))
	local supplies: { Item } = {}
	for _, id in cfg.Supplies.order do
		table.insert(supplies, { id = id, nameKey = cfg.Supplies.crates[id].nameKey })
	end
	add("supplies", supplies)
	local classes: { Item } = {}
	for id, c in cfg.Skills.classes do
		table.insert(classes, { id = id, nameKey = c.nameKey })
	end
	add("skills", byName(classes))
	local ups: { Item } = {}
	for id, u in cfg.BaseUpgrades do
		table.insert(ups, { id = id, nameKey = u.nameKey })
	end
	add("facilities", byName(ups))
	local built: { Item } = {}
	for _, id in cfg.FortBuild.order do
		table.insert(built, { id = id, nameKey = "fort.k." .. id })
	end
	add("structures", built)
	return out
end

function F.find(list: { Category }, category: string, id: string): Item?
	for _, c in list do
		if c.id == category then
			for _, it in c.items do
				if it.id == id then
					return it
				end
			end
		end
	end
	return nil
end

-- categories where one tap may take everything at once (a vehicle or a meal is one at a time)
F.WHOLE = {
	paints = true,
	weapons = true,
	attachments = true,
	ammo = true,
	throwables = true,
	consumables = true,
	materials = true,
	cosmetics = true,
	supplies = true,
	skills = true,
	facilities = true,
}

return F
