--!strict
-- Phase E48: pure helpers for Config/Horror. Builds each site's rooms (same shape as a Config/Underworld region, so
-- WorldChunks/Underworld, UnderworldService, the map and the mission guide handle them), the mission chain and the
-- creature entries. Takes config tables as arguments where Config/Zombies and Config/Missions call it at load time.
local H = {}

function H.siteId(world: number): string
	return "H" .. world
end

function H.missionId(world: number): string
	return "horror_" .. world
end

-- one site as a region { id, world, zone, nameKey, depth, rooms, tunnels, entrances, horror = site }
function H.region(cfg: any, site: any): any
	local id = H.siteId(site.world)
	local mx, mz, swap = site.turn[1], site.turn[2], site.turn[3]
	local function place(p: { number }): { number }
		local x, z = p[1] * mx, p[2] * mz
		return if swap then { z, x } else { x, z }
	end
	local rooms, tunnels = {}, {}
	for _, r in cfg.layout.rooms do
		table.insert(rooms, {
			id = id .. r.id,
			part = r.id,
			kind = site.theme,
			locKey = if r.id == "Entry" then "hr." .. id else "hr.room." .. r.id,
			pos = place(r.pos),
			size = if swap then { r.size[2], r.size[1] } else { r.size[1], r.size[2] },
			h = r.h,
			zombies = r.zombies,
			loot = r.loot,
		})
	end
	for _, t in cfg.layout.tunnels do
		table.insert(tunnels, { a = id .. t.a, b = id .. t.b, width = t.width, hidden = t.hidden })
	end
	return {
		id = id,
		world = site.world,
		zone = site.zone,
		nameKey = "hr." .. id,
		depth = cfg.depth,
		rooms = rooms,
		tunnels = tunnels,
		entrances = {
			{
				id = id .. "Gate",
				poi = site.gate.poi,
				offset = { site.gate.offset[1], 0, site.gate.offset[2] },
				room = id .. "Entry",
				gate = true,
			},
		},
		exitRooms = { id .. "Entry" }, -- the only way back up: escaping means running all the way
		horror = site,
	}
end

function H.regions(cfg: any): { any }
	local out = {}
	for _, s in cfg.sites do
		table.insert(out, H.region(cfg, s))
	end
	return out
end

-- Config/Missions: one side mission per site
function H.missions(cfg: any, into: { [string]: any })
	local m = cfg.mission
	for _, s in cfg.sites do
		local id, g = H.siteId(s.world), s.world - 1
		into[H.missionId(s.world)] = {
			nameKey = "hr." .. id,
			descKey = "hr." .. id .. ".d",
			type = "investigate",
			level = s.level,
			credits = m.credits + m.creditsPerWorld * g,
			xp = m.xp + m.xpPerWorld * g,
			chapter = s.chapter,
			main = false,
			timeLimit = 0,
			horror = s.world,
			objectives = {
				{ kind = "reach", poi = id .. "Entry" },
				{ kind = "relics", n = m.relics, poi = id .. "Side" },
				{ kind = "kill", n = m.kills },
				{ kind = "seals", n = m.seals, poi = id .. "Hall" },
				{ kind = "slay", boss = s.boss, poi = id .. "Den" },
				{ kind = "escape", seconds = m.escapeSeconds, poi = id .. "Entry" },
				{ kind = "defend", seconds = m.holdSeconds, poi = id .. "Gate", waves = m.holdWaves },
			},
		}
	end
end

-- Config/Zombies: the site bosses and the fiends, before Logic/Ecosystem fills in the rest
function H.creatures(cfg: any, data: { [string]: any })
	local b = cfg.boss
	for _, s in cfg.sites do
		local def = cfg.bosses[s.boss]
		local g = s.world - 1
		local e = table.clone(data[def.kin])
		e.nameKey, e.descKey = "zombie." .. s.boss, "hr.boss.d"
		e.tier, e.world, e.kin, e.art = "miniboss", s.world, def.kin, def.art
		e.abilities = def.abilities
		e.hp = math.floor(b.hp * (1 + b.hpPerWorld * g) / 10 + 0.5) * 10
		e.damage = math.floor(b.damage * (1 + b.damagePerWorld * g) + 0.5)
		e.speed, e.scale, e.armor = def.speed, def.scale, b.armor
		e.attackRange, e.attackCd, e.sight = 3.4 * def.scale, 1.5, 200
		e.xp, e.credits = b.xp + 20 * g, b.credits + 20 * g
		e.weight, e.minThreat, e.nightOnly, e.special, e.lootChance = 0, 99, false, "none", 1
		e.horror = "boss"
		e.signature = true
		data[s.boss] = e
	end
	for id, f in cfg.fiends do
		local e = table.clone(data[f.kin])
		e.nameKey, e.descKey = "zombie." .. id, "hr.fiend.d"
		e.tier, e.kin, e.art, e.abilities = "special", f.kin, f.art, f.abilities
		e.hp, e.speed, e.damage, e.scale = f.hp, f.speed, f.damage, f.scale
		e.sight, e.weight, e.minThreat, e.nightOnly = 130, 0, 99, false
		e.horror = f.rule or "fiend"
		data[id] = e
	end
end

-- true when `dir` (unit) from a watcher points at `to` within `angle` degrees and `range` studs
function H.watches(from: Vector3, dir: Vector3, to: Vector3, range: number, angle: number): boolean
	local d = to - from
	local m = d.Magnitude
	if m > range then
		return false
	end
	return m < 3 or dir:Dot(d.Unit) >= math.cos(math.rad(angle))
end

-- which music an inside player hears: boss beats chase beats dread
function H.music(site: any, bossUp: boolean, chasing: boolean): string
	return if bossUp then site.bossMusic elseif chasing then site.chase else site.dread
end

return H
