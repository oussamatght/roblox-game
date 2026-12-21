--!strict
-- Pure helpers for the Phase E5 road network (Config.Roads). Used by WorldChunks/Highways (building), VehicleService
-- (parking) and Roads.spec. Coordinates are world {x, z}; yaw is radians about +Y (0 = vehicle nose toward -Z).
local R = {}

export type Bay = { x: number, z: number, yaw: number, index: number }

local function key(p: { number }): string
	return p[1] .. "," .. p[2]
end

-- distance from point (x, z) to an axis-aligned segment's centreline
function R.distToSegment(seg: any, x: number, z: number): number
	local ax, az, bx, bz = seg.a[1], seg.a[2], seg.b[1], seg.b[2]
	local cx = math.clamp(x, math.min(ax, bx), math.max(ax, bx))
	local cz = math.clamp(z, math.min(az, bz), math.max(az, bz))
	return math.sqrt((x - cx) ^ 2 + (z - cz) ^ 2)
end

function R.onRoad(cfg: any, x: number, z: number, margin: number?): boolean
	for _, s in cfg.segments do
		if R.distToSegment(s, x, z) <= cfg.width / 2 + (margin or 0) then
			return true
		end
	end
	return false
end

-- parking bays of a lot, nose toward the road
function R.bays(lot: any): { Bay }
	local out = {}
	local yaw = lot.road == "north" and math.pi or 0 -- road on +Z -> face +Z
	local depthOff = (lot.road == "north" and -1 or 1) * (lot.size[2] / 2 - 8.5) -- bay centre 8.5 from the far edge
	local first = -(lot.bays - 1) * 4
	for i = 1, lot.bays do
		table.insert(
			out,
			{ x = lot.pos[1] + first + (i - 1) * 8, z = lot.pos[2] + depthOff, yaw = yaw, index = i }
		)
	end
	return out
end

-- nearest lot whose rectangle is within `range` studs of (x, z), or nil
function R.lotNear(cfg: any, x: number, z: number, range: number): any
	local best, bestD = nil, math.huge
	for _, l in cfg.lots do
		local dx = math.max(0, math.abs(x - l.pos[1]) - l.size[1] / 2)
		local dz = math.max(0, math.abs(z - l.pos[2]) - l.size[2] / 2)
		local d = math.sqrt(dx * dx + dz * dz)
		if d <= range and d < bestD then
			best, bestD = l, d
		end
	end
	return best
end

-- every point where segments meet (shared endpoints or an endpoint lying on another segment)
function R.junctions(cfg: any): { { number } }
	local out, seen = {}, {}
	for _, s in cfg.segments do
		for _, p in { s.a, s.b } do
			for _, o in cfg.segments do
				if o ~= s and R.distToSegment(o, p[1], p[2]) < 0.01 and not seen[key(p)] then
					seen[key(p)] = true
					table.insert(out, p)
				end
			end
		end
	end
	return out
end

-- centre-line dash positions along a segment, skipping the ends and junction boxes
function R.dashes(cfg: any, seg: any, junctions: { { number } }): { { number } }
	local out = {}
	local ax, az, bx, bz = seg.a[1], seg.a[2], seg.b[1], seg.b[2]
	local len = math.abs(bx - ax) + math.abs(bz - az)
	if len <= 0 then
		return out
	end
	local dx, dz = (bx - ax) / len, (bz - az) / len
	local clear = cfg.width / 2 + cfg.dashLength
	local t = clear
	while t <= len - clear do
		local x, z = ax + dx * t, az + dz * t
		local ok = true
		for _, j in junctions do
			if math.abs(x - j[1]) < clear and math.abs(z - j[2]) < clear then
				ok = false
				break
			end
		end
		if ok then
			table.insert(out, { x, z })
		end
		t += cfg.dashEvery
	end
	return out
end

-- set of entrance ids reachable from `from` over the segment graph (segments touching = connected)
function R.reachable(cfg: any, from: string): { [string]: boolean }
	local n = #cfg.segments
	local touches = function(a: any, b: any): boolean
		for _, p in { a.a, a.b } do
			if R.distToSegment(b, p[1], p[2]) < 0.01 then
				return true
			end
		end
		for _, p in { b.a, b.b } do
			if R.distToSegment(a, p[1], p[2]) < 0.01 then
				return true
			end
		end
		return false
	end
	local start = cfg.entrances[from]
	local visited: { [number]: boolean } = {}
	local queue = {}
	for i, s in cfg.segments do
		if start and R.distToSegment(s, start[1], start[2]) < 0.01 then
			visited[i] = true
			table.insert(queue, i)
		end
	end
	while #queue > 0 do
		local i = table.remove(queue, 1) :: number
		for j = 1, n do
			if not visited[j] and touches(cfg.segments[i], cfg.segments[j]) then
				visited[j] = true
				table.insert(queue, j)
			end
		end
	end
	local out = {}
	for id, p in cfg.entrances do
		for i in visited do
			if R.distToSegment(cfg.segments[i], p[1], p[2]) < 0.01 then
				out[id] = true
			end
		end
	end
	return out
end

-- is a point inside a zone rectangle (Config.Zones)?
function R.inZone(zones: any, x: number, z: number): string?
	for id, zc in zones do
		if math.abs(x - zc.center[1]) < zc.size[1] / 2 and math.abs(z - zc.center[2]) < zc.size[2] / 2 then
			return id
		end
	end
	return nil
end

return R
