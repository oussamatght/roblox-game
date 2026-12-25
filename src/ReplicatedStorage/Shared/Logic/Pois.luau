--!strict
-- World positions of named points of interest, derived from Config (Fort facilities + Greywood buildings). Pure.
local Config = require(script.Parent.Parent.Config)
local Underworld = require(script.Parent.Underworld)
local Siege = require(script.Parent.Siege)
local Ruins = require(script.Parent.Ruins)
local Wonders = require(script.Parent.Wonders)
local Frontiers = require(script.Parent.Frontiers)
local Surprises = require(script.Parent.Surprises)
local P = {}

local cache: { [string]: Vector3 }? = nil
local keys: { [string]: string } = {}

local function build(): { [string]: Vector3 }
	local out: { [string]: Vector3 } = {}
	local zones, fort, g = Config.get("Zones"), Config.get("Fort"), Config.get("Greywood")
	local a = zones.A.center
	for _, f in fort.facilities do
		out[f.id] = Vector3.new(a[1] + f.pos[1], 0, a[2] + f.pos[2])
		keys[f.id] = f.locKey
	end
	-- Phase E14: Vehicle Testing Yard (Config.Vehicles.testYard)
	local yard = Config.get("Vehicles").testYard
	if require(script.Parent.TestYard).open(yard) then -- E38: Studio-only for release
		out.TestYard = Vector3.new(a[1] + yard.pos[1], 0, a[2] + yard.pos[2])
		keys.TestYard = yard.locKey
	end
	local b = zones.B.center
	local pitch = g.blockSize + g.road
	local total = g.blocks * pitch + g.road
	for _, bl in g.buildings do
		keys[bl.name] = bl.locKey
		out[bl.name] = Vector3.new(
			b[1] - total / 2 + g.road + g.blockSize / 2 + (bl.bx - 1) * pitch,
			0,
			b[2] - total / 2 + g.road + g.blockSize / 2 + (bl.bz - 1) * pitch
		)
	end
	local air = Config.get("Airfield")
	local e = zones.E.center
	for _, bl in air.buildings do
		out[bl.name] = Vector3.new(e[1] + bl.pos[1], 0, e[2] + bl.pos[2])
		keys[bl.name] = bl.locKey
	end
	for i, pad in air.pads do
		out["AirPad" .. i] = Vector3.new(e[1] + pad[1], 0, e[2] + pad[2])
		keys["AirPad" .. i] = "poi.airpad"
	end
	for zid, layout in Config.get("ZoneLayouts") do
		local c = zones[zid].center
		local y = zones[zid].altitude or 0 -- E26: points of a sky region sit on its ground
		for _, bl in layout.buildings do
			out[bl.name] = Vector3.new(c[1] + bl.pos[1], y, c[2] + bl.pos[2])
			keys[bl.name] = bl.locKey
		end
		local op = layout.outpost
		if op then
			out[op.id] = Vector3.new(c[1] + op.pos[1], y, c[2] + op.pos[2])
			keys[op.id] = op.locKey
		end
	end
	-- AEGIS sublevels: the only POIs below ground (Y = sublevel floor). Callers compare XZ and use depth().
	local fac, f = Config.get("Facility"), zones.F.center
	for i, sl in fac.sublevels do
		out[sl.id] = Vector3.new(f[1] + sl.offset[1], -fac.depth * i, f[2] + sl.offset[2])
		keys[sl.id] = sl.locKey
	end
	-- Phase E6b landmarks (Config.Landmarks), zone-relative like ZoneLayouts
	for _, lm in Config.get("Landmarks").landmarks do
		local c = zones[lm.zone].center
		out[lm.id] = Vector3.new(c[1] + lm.pos[1], 0, c[2] + lm.pos[2])
		keys[lm.id] = lm.locKey
	end
	-- Phase E16 countryside sites (Config.Outskirts, world coordinates)
	for _, s in Config.get("Outskirts").sites do
		out[s.id] = Vector3.new(s.pos[1], 0, s.pos[2])
		keys[s.id] = s.locKey
	end
	-- Phase E43: underground chambers (Config/Underworld), at their floor depth
	for _, region in Underworld.all() do
		for _, room in region.rooms do
			out[room.id] = Underworld.roomPos(region, room)
			keys[room.id] = room.locKey
		end
		-- E48: the gate of a horror place is a mission place too (the squad holds it after the escape)
		for _, e in region.entrances do
			local at = e.gate and out[e.poi]
			if at then
				out[e.id] = at + Vector3.new(e.offset[1], e.offset[2], e.offset[3])
				keys[e.id] = "hr.gate"
			end
		end
	end
	-- Phase E49: the fields and tanks of the armoured giants (Config/Siege)
	for id, at in Siege.places(Config.get("Siege"), zones) do
		out[id] = at
		keys[id] = if string.sub(id, -4) == "Tank" then "siege.tank" else "siege.field"
	end
	-- Phase E50: the wrecked places on every world's open ground (Config/Ruins)
	local ruins = Config.get("Ruins")
	for id, at in Ruins.places(ruins, zones) do
		out[id] = at
	end
	for _, s in ruins.sites do
		keys[s.id] = "ruin." .. s.kind
	end
	-- Phase E63: the big surprise of every world (Config/Surprises)
	local sp = Config.get("Surprises")
	for id, at in Surprises.places(sp, zones) do
		out[id] = at
	end
	for _, s in sp.sites do
		keys[s.id] = "surprise." .. s.model
	end
	-- Phase E65: the landmark of every world (Config/Wonders)
	local wo = Config.get("Wonders")
	for id, at in Wonders.places(wo, zones) do
		out[id] = at
	end
	for _, s in wo.sites do
		keys[s.id] = "wonder." .. s.art
	end
	-- Phase E67: the frontiers behind the old wall, their villages and camps
	local fr = Config.get("Frontiers")
	for id, at in Frontiers.places(fr) do
		out[id] = at
	end
	for _, s in fr.sites do
		keys[s.id] = "frontier." .. s.art
	end
	for _, s in Frontiers.ruins(fr) do
		keys[s.id] = "ruin." .. s.kind
	end
	for id, z in zones do
		out["zone_" .. id] = Vector3.new(z.center[1], z.altitude or 0, z.center[2])
		keys["zone_" .. id] = z.nameKey
	end
	return out
end

function P.get(name: string): Vector3?
	if not cache then
		cache = build()
	end
	return (cache :: { [string]: Vector3 })[name]
end

function P.all(): { [string]: Vector3 }
	if not cache then
		cache = build()
	end
	return cache :: { [string]: Vector3 }
end

-- True when the point is inside a POI's area: XZ radius, and for underground POIs the same floor (±half a level).
function P.inside(poi: Vector3, pos: Vector3, radius: number): boolean
	if (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(poi.X, 0, poi.Z)).Magnitude > radius then
		return false
	end
	if poi.Y < -1 then
		return math.abs(pos.Y - poi.Y) < Config.get("Facility").depth / 2
	end
	if poi.Y > 1 then
		-- E26: a point on the sky island; standing on the plain under it does not count
		return pos.Y > poi.Y - Config.get("SkyIsland").fallBelow
	end
	return pos.Y > -Config.get("Facility").depth / 2
end

-- Localization key naming a POI (falls back to the raw name).
function P.locKey(name: string): string
	if not cache then
		cache = build()
	end
	return keys[name] or name
end

-- Map bounds covering every zone and (E16) the quarantine wall around the countryside, for the map screen.
function P.bounds(): (number, number, number, number)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, z in Config.get("Zones") do
		minX = math.min(minX, z.center[1] - z.size[1] / 2)
		maxX = math.max(maxX, z.center[1] + z.size[1] / 2)
		minZ = math.min(minZ, z.center[2] - z.size[2] / 2)
		maxZ = math.max(maxZ, z.center[2] + z.size[2] / 2)
	end
	local b = Config.get("Outskirts").border
	minX, maxX = math.min(minX, b.minX), math.max(maxX, b.maxX)
	minZ, maxZ = math.min(minZ, b.minZ), math.max(maxZ, b.maxZ)
	return minX, maxX, minZ, maxZ
end

return P
