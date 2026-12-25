--!strict
-- Phase E14: static map markers shared by the minimap and the full map. Pure (Config only).
-- Each marker: { id, kind, x, z, locKey }. Kinds and their glyphs/colours live in Config.Interface.map.kinds.
local Config = require(script.Parent.Parent.Config)
local Pois = require(script.Parent.Pois)
local Frontiers = require(script.Parent.Frontiers)
local Underworld = require(script.Parent.Underworld)

local M = {}

export type Marker = { id: string, kind: string, x: number, z: number, locKey: string }

local cache: { Marker }? = nil

function M.static(): { Marker }
	if cache then
		return cache
	end
	local out: { Marker } = {}
	local mapCfg = Config.get("Interface").map
	local seen: { [string]: boolean } = {}
	local function add(id: string, kind: string, x: number, z: number, locKey: string)
		if seen[id] then
			return
		end
		seen[id] = true
		table.insert(out, { id = id, kind = kind, x = x, z = z, locKey = locKey })
	end
	-- Fort Sentinel facilities by role
	for _, f in Config.get("Fort").facilities do
		local p = Pois.get(f.id)
		if p then
			add(f.id, mapCfg.facilityKinds[f.id] or "poi", p.X, p.Z, f.locKey)
		end
	end
	-- Vehicle Testing Yard
	local yard = Pois.get("TestYard")
	if yard then
		add("TestYard", "yard", yard.X, yard.Z, Pois.locKey("TestYard"))
	end
	-- safe zones: a house glyph at the zone centre
	for id, z in Config.get("Zones") do
		if z.safe then
			add("zone" .. id, "safe", z.center[1], z.center[2], z.nameKey)
		end
	end
	-- every other named point of interest (Greywood, airfield, zone layouts, landmarks); sublevels excluded
	for id, p in Pois.all() do
		if p.Y >= 0 and not seen[id] and string.sub(id, 1, 5) ~= "zone_" then
			add(id, string.sub(id, 1, 6) == "AirPad" and "helipad" or "poi", p.X, p.Z, Pois.locKey(id))
		end
	end
	table.sort(out, function(a, b)
		return a.id < b.id
	end)
	cache = out
	return out
end

-- kind -> { glyph, color } lookup from config
function M.style(kind: string): (string, Color3)
	for _, k in Config.get("Interface").map.kinds do
		if k.id == kind then
			return k.glyph, Color3.fromRGB(k.color[1], k.color[2], k.color[3])
		end
	end
	return "•", Color3.new(1, 1, 1)
end

-- world -> map pixels for a map centred on (cx, cz) at `scale` px/stud. North (+Z) is up; seen from above with +Z up,
-- east is -X, so X is mirrored (a true top-down view, matching the HUD compass).
function M.toPixels(x: number, z: number, cx: number, cz: number, scale: number): Vector2
	return Vector2.new(-(x - cx) * scale, -(z - cz) * scale)
end

-- clockwise screen rotation (degrees) of a facing direction on the map; 0 = north (+Z), 90 = east (-X)
function M.heading(look: Vector3): number
	return math.deg(math.atan2(-look.X, look.Z))
end

-- clamp a pixel offset to a circle of radius r (rim markers); returns the point and whether it was clamped
function M.clampToRim(v: Vector2, r: number): (Vector2, boolean)
	if v.Magnitude <= r then
		return v, false
	end
	return v.Unit * r, true
end

-- Phase E15: which zone a world position is in (nil = open ground between zones)
-- E67: the land behind the old wall belongs to its home world (Config/Frontiers): same zone id, but its ground is on
-- the map's floor even when the home is up in the sky, so heights use M.coreAt.
function M.zoneAt(x: number, z: number): string?
	return M.coreAt(x, z) or Frontiers.homeAt(Config.get("Frontiers"), x, z)
end

function M.coreAt(x: number, z: number): string?
	for id, zc in Config.get("Zones") do
		if math.abs(x - zc.center[1]) <= zc.size[1] / 2 and math.abs(z - zc.center[2]) <= zc.size[2] / 2 then
			return id
		end
	end
	return nil
end

-- Phase E26: height of the ground of the region at (x, z): a sky region's altitude, else 0
function M.altitudeAt(x: number, z: number): number
	local id = M.coreAt(x, z)
	local zc = id and Config.get("Zones")[id]
	return zc and zc.altitude or 0
end

-- Phase E26: extra height aircraft may climb to near a sky region (its altitude within Config.SkyIsland.airspace
-- studs of its rectangle, else 0), so a helicopter can rise above the island before it gets there
function M.airBase(x: number, z: number): number
	local margin = Config.get("SkyIsland").airspace
	local best = 0
	for _, zc in Config.get("Zones") do
		if
			zc.altitude
			and math.abs(x - zc.center[1]) <= zc.size[1] / 2 + margin
			and math.abs(z - zc.center[2]) <= zc.size[2] / 2 + margin
		then
			best = math.max(best, zc.altitude)
		end
	end
	return best
end

-- Phase E15: 8-way compass word key for the direction from (fx, fz) to (tx, tz): "dir.N", "dir.NE", ...
local DIRS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
function M.dirKey(fx: number, fz: number, tx: number, tz: number): string
	local deg = M.heading(Vector3.new(tx - fx, 0, tz - fz))
	return "dir." .. DIRS[(math.floor((deg + 22.5) / 45) % 8) + 1]
end

-- Phase E15b: building footprints for the full map: { x, z, w, d, locKey } (world centre + size in studs), from the
-- Fort, Greywood, Raven Airfield, data-driven zones, landmarks and safe houses. Underground sublevels are left out.
export type Footprint = { x: number, z: number, w: number, d: number, locKey: string }
local footCache: { Footprint }? = nil
function M.footprints(): { Footprint }
	if footCache then
		return footCache
	end
	local out: { Footprint } = {}
	local zones = Config.get("Zones")
	local function add(x: number, z: number, w: number, d: number, locKey: string)
		table.insert(out, { x = x, z = z, w = w, d = d, locKey = locKey })
	end
	local a = zones.A.center
	for _, f in Config.get("Fort").facilities do
		add(a[1] + f.pos[1], a[2] + f.pos[2], f.w, f.d, f.locKey)
	end
	for _, b in Config.get("Greywood").buildings do
		local p = Pois.get(b.name)
		if p then
			add(p.X, p.Z, b.w, b.d, b.locKey)
		end
	end
	local e = zones.E.center
	for _, b in Config.get("Airfield").buildings do
		add(e[1] + b.pos[1], e[2] + b.pos[2], b.w, b.d, b.locKey)
	end
	for zid, layout in Config.get("ZoneLayouts") do
		local c = zones[zid].center
		for _, b in layout.buildings do
			add(c[1] + b.pos[1], c[2] + b.pos[2], b.w, b.d, b.locKey)
		end
	end
	for _, lm in Config.get("Landmarks").landmarks do
		local c = zones[lm.zone].center
		if lm.size then
			add(c[1] + lm.pos[1], c[2] + lm.pos[2], lm.size[1], lm.size[2], lm.locKey)
		end
	end
	for _, sh in Config.get("Shelter").safehouses do
		local c = zones[sh.zone].center
		add(c[1] + sh.pos[1], c[2] + sh.pos[2], sh.w, sh.d, sh.locKey)
	end
	-- Phase E16 countryside buildings (sites are unrotated) and the quarantine wall
	local osk = Config.get("Outskirts")
	local names = {
		barn = "osk.barn",
		house = "osk.farmhouse",
		silo = "osk.silo",
		cabin = "osk.cabin",
		store = "osk.gas.store",
		canopy = "osk.gas.canopy",
		crypt = "osk.crypt",
	}
	for _, s in osk.sites do
		for field, key in names do
			local b = s[field]
			if b then
				local w = b.w or (b.r and b.r * 2) or 10
				local d = b.d or (b.r and b.r * 2) or 10
				add(s.pos[1] + b.pos[1], s.pos[2] + b.pos[2], w, d, key)
			end
		end
	end
	local bc = osk.border
	local t = bc.thickness
	add((bc.minX + bc.maxX) / 2, bc.minZ, bc.maxX - bc.minX, t * 2, "osk.wall")
	add((bc.minX + bc.maxX) / 2, bc.maxZ, bc.maxX - bc.minX, t * 2, "osk.wall")
	add(bc.minX, (bc.minZ + bc.maxZ) / 2, t * 2, bc.maxZ - bc.minZ, "osk.wall")
	add(bc.maxX, (bc.minZ + bc.maxZ) / 2, t * 2, bc.maxZ - bc.minZ, "osk.wall")
	footCache = out
	return out
end

-- Phase E15b: extra map markers { id, kind, x, z, locKey }: boss lairs (the place each boss mission sends you to),
-- forward outposts, roadside parking, supply caches and safe houses.
local extraCache: { Marker }? = nil
function M.extras(): { Marker }
	if extraCache then
		return extraCache
	end
	local out: { Marker } = {}
	local zones = Config.get("Zones")
	local seen: { [string]: boolean } = {}
	for _, m in Config.get("Missions") do
		if type(m) == "table" and m.objectives then
			local reach, boss = nil, nil
			for _, o in m.objectives do
				if o.kind == "reach" and o.poi then
					reach = reach or o.poi
				elseif o.kind == "boss" then
					boss = o.boss
				end
			end
			local p = reach and Pois.get(reach)
			local zb = boss and Config.get("Zombies")[boss]
			if p and p.Y >= 0 and zb and not seen[boss :: string] then
				seen[boss :: string] = true
				table.insert(
					out,
					{ id = "boss_" .. boss, kind = "boss", x = p.X, z = p.Z, locKey = zb.nameKey }
				)
			end
		end
	end
	for id, o in Config.get("Outposts") do
		local p = id ~= "Fort" and type(o) == "table" and o.poi and Pois.get(o.poi)
		if p then
			table.insert(out, { id = "op_" .. id, kind = "outpost", x = p.X, z = p.Z, locKey = o.locKey })
		end
	end
	for _, l in Config.get("Roads").lots do
		table.insert(
			out,
			{ id = l.id, kind = "parking", x = l.pos[1], z = l.pos[2], locKey = "map.kind.parking" }
		)
	end
	for i, c in Config.get("Shelter").caches do
		local zc = zones[c.zone].center
		table.insert(out, {
			id = "cache" .. i,
			kind = "cache",
			x = zc[1] + c.pos[1],
			z = zc[2] + c.pos[2],
			locKey = "map.kind.cache",
		})
	end
	-- E43: open ways into the underground (secret ones are not marked)
	for _, region in Underworld.all() do
		for _, e in region.entrances do
			local spot = not e.secret and Underworld.entranceSpot(e, Pois.get)
			if spot then
				table.insert(out, {
					id = "uw_" .. e.id,
					kind = if region.horror then "horror" else "cave",
					x = spot.X,
					z = spot.Z,
					locKey = region.nameKey,
				})
			end
		end
	end
	-- E49: the giants that need a tank
	for _, sg in Config.get("Siege").sites do
		local at = Pois.get(sg.id .. "Field")
		if at then
			table.insert(
				out,
				{ id = "sg_" .. sg.id, kind = "siege", x = at.X, z = at.Z, locKey = "zombie." .. sg.mob }
			)
		end
	end
	-- E51: wrecked places, gang camps and survivor havens
	for _, r in Config.get("Ruins").sites do
		local at = Pois.get(r.id)
		if at then
			table.insert(out, {
				id = "rn_" .. r.id,
				kind = if r.kind == "raiders" then "camp" elseif r.kind == "haven" then "haven" else "ruin",
				x = at.X,
				z = at.Z,
				locKey = "ruin." .. r.kind,
			})
		end
	end
	-- E63: the surprises: the map only says that something is there
	for _, s in Config.get("Surprises").sites do
		local at = Pois.get(s.id)
		if at then
			table.insert(
				out,
				{ id = "sp_" .. s.id, kind = "surprise", x = at.X, z = at.Z, locKey = "surprise.unknown" }
			)
		end
	end
	-- E65: the landmark plazas
	for _, s in Config.get("Wonders").sites do
		local at = Pois.get(s.id)
		if at then
			table.insert(
				out,
				{ id = "wo_" .. s.id, kind = "wonder", x = at.X, z = at.Z, locKey = "wonder." .. s.art }
			)
		end
	end
	-- E67: the giant sight of every frontier
	for _, s in Config.get("Frontiers").sites do
		table.insert(out, {
			id = "fr_" .. s.id,
			kind = "frontier",
			x = s.center[1],
			z = s.center[2],
			locKey = "frontier." .. s.art,
		})
	end
	-- E44: mini-boss lairs on the surface (underground ones are found by exploring)
	for _, l in Config.get("MiniBosses").lairs do
		local p = Pois.get(l.poi)
		if p and p.Y > -60 then
			local off = l.offset or { 0, 0 }
			table.insert(out, {
				id = "mb_" .. l.id,
				kind = "miniboss",
				x = p.X + off[1],
				z = p.Z + off[2],
				locKey = "zombie." .. l.mob,
			})
		end
	end
	for _, sh in Config.get("Shelter").safehouses do
		local zc = zones[sh.zone].center
		table.insert(out, {
			id = sh.id,
			kind = "safe",
			x = zc[1] + sh.pos[1],
			z = zc[2] + sh.pos[2],
			locKey = sh.locKey,
		})
	end
	table.sort(out, function(x, y)
		return x.id < y.id
	end)
	extraCache = out
	return out
end

-- Phase E15b: the boss of a zone (the boss whose lair is inside it), as a zombie id, or nil
function M.bossOf(zoneId: string): string?
	for _, m in M.extras() do
		if m.kind == "boss" and M.zoneAt(m.x, m.z) == zoneId then
			return string.sub(m.id, 6)
		end
	end
	return nil
end

return M
