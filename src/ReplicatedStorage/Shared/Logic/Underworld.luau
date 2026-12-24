--!strict
-- Phase E43: pure helpers for the underground regions of Config/Underworld (positions, entrances, geometry).
-- Shared by the world builder, UnderworldService, MissionService (guide via the nearest way down) and the map.
local Config = require(script.Parent.Parent.Config)
local Horror = require(script.Parent.Horror)

local U = {}

export type Rect = { x0: number, x1: number, z0: number, z1: number }

local function cfg(): any
	return Config.get("Underworld")
end

local function centreOf(region: any): (number, number)
	local c = Config.get("Zones")[region.zone].center
	return c[1], c[2]
end

function U.regions(): { any }
	return cfg().regions
end

-- E48: the E43 regions and the horror place of every world (Config/Horror)
local everything: { any }? = nil
function U.all(): { any }
	if not everything then
		local out = table.clone(cfg().regions)
		for _, r in Horror.regions(Config.get("Horror")) do
			table.insert(out, r)
		end
		everything = out
	end
	return everything :: { any }
end

function U.region(id: string): any?
	for _, r in U.all() do
		if r.id == id then
			return r
		end
	end
	return nil
end

function U.room(region: any, id: string): any?
	for _, room in region.rooms do
		if room.id == id then
			return room
		end
	end
	return nil
end

-- world position of a room's floor centre
function U.roomPos(region: any, room: any): Vector3
	local cx, cz = centreOf(region)
	return Vector3.new(cx + room.pos[1], -region.depth, cz + room.pos[2])
end

-- world-space XZ rectangle of a room
function U.rect(region: any, room: any): Rect
	local cx, cz = centreOf(region)
	local x, z = cx + room.pos[1], cz + room.pos[2]
	return {
		x0 = x - room.size[1] / 2,
		x1 = x + room.size[1] / 2,
		z0 = z - room.size[2] / 2,
		z1 = z + room.size[2] / 2,
	}
end

function U.overlap(a: Rect, b: Rect): boolean
	return a.x0 < b.x1 and b.x0 < a.x1 and a.z0 < b.z1 and b.z0 < a.z1
end

-- where the segment p -> q (XZ) leaves rect r: parameter t in [0, 1] and the side ("x0" | "x1" | "z0" | "z1")
function U.exit(r: Rect, px: number, pz: number, qx: number, qz: number): (number, string)
	local dx, dz = qx - px, qz - pz
	local best, side = 1, "x1"
	local function try(t: number, s: string)
		if t > 0 and t < best then
			best, side = t, s
		end
	end
	if dx > 0 then
		try((r.x1 - px) / dx, "x1")
	elseif dx < 0 then
		try((r.x0 - px) / dx, "x0")
	end
	if dz > 0 then
		try((r.z1 - pz) / dz, "z1")
	elseif dz < 0 then
		try((r.z0 - pz) / dz, "z0")
	end
	return best, side
end

-- a tunnel's two mouths: points on the edges of rooms a and b (XZ, world), the sides they open in, and the
-- direction a -> b (unit, XZ)
function U.tunnel(region: any, t: any): any?
	local a, b = U.room(region, t.a), U.room(region, t.b)
	if not a or not b then
		return nil
	end
	local pa, pb = U.roomPos(region, a), U.roomPos(region, b)
	local ra, rb = U.rect(region, a), U.rect(region, b)
	local ta, sideA = U.exit(ra, pa.X, pa.Z, pb.X, pb.Z)
	local tb, sideB = U.exit(rb, pb.X, pb.Z, pa.X, pa.Z)
	local dir = Vector3.new(pb.X - pa.X, 0, pb.Z - pa.Z)
	if dir.Magnitude < 1e-3 then
		return nil
	end
	return {
		from = Vector3.new(pa.X + (pb.X - pa.X) * ta, pa.Y, pa.Z + (pb.Z - pa.Z) * ta),
		to = Vector3.new(pb.X + (pa.X - pb.X) * tb, pb.Y, pb.Z + (pa.Z - pb.Z) * tb),
		sideA = sideA,
		sideB = sideB,
		dir = dir.Unit,
		width = t.width,
	}
end

-- surface spot of an entrance before it is dropped onto open ground (Pois name + offset); nil if the poi is unknown
function U.entranceSpot(e: any, poiGet: (string) -> Vector3?): Vector3?
	local p = poiGet(e.poi)
	if not p then
		return nil
	end
	return p + Vector3.new(e.offset[1], e.offset[2], e.offset[3])
end

-- the underground region a world position is in (by XZ inside a room, and below the ground)
function U.regionAt(pos: Vector3): (any?, any?)
	if pos.Y > -60 then
		return nil, nil
	end
	for _, region in U.all() do
		-- a region owns 40 studs below its floor and 110 above (the E43 and E48 levels never overlap)
		local up = pos.Y + region.depth
		if up > -40 and up < 110 then
			for _, room in region.rooms do
				local r = U.rect(region, room)
				if
					pos.X >= r.x0 - 30
					and pos.X <= r.x1 + 30
					and pos.Z >= r.z0 - 30
					and pos.Z <= r.z1 + 30
				then
					return region, room
				end
			end
		end
	end
	return nil, nil
end

-- the way down for a target below ground: the open (not secret) entrance of its region nearest to the target's
-- room, as a surface position (the guide sends players there first). nil when the target is not underground.
function U.wayDown(target: Vector3, poiGet: (string) -> Vector3?): Vector3?
	local region = U.regionAt(target)
	if not region then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, e in region.entrances do
		if not e.secret then
			local room = U.room(region, e.room)
			local spot = U.entranceSpot(e, poiGet)
			if room and spot then
				local rp = U.roomPos(region, room)
				local d = (Vector3.new(rp.X, 0, rp.Z) - Vector3.new(target.X, 0, target.Z)).Magnitude
				if d < bestD then
					best, bestD = spot, d
				end
			end
		end
	end
	return best
end

return U
