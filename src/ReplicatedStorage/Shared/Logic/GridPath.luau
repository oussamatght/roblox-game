--!strict
-- Phase E18: A* on a walk grid (pure, unit-tested). Used by FortLifeController for resident routes.
-- A grid is { w, h, blocked = { [index] = true }, cost = { [index] = extra cost } }; cells are 1-based (x, y) and
-- index = (y - 1) * w + x. Moves in 8 directions; diagonals may not cut a blocked corner. Paths are smoothed by
-- string pulling: a waypoint is dropped while the straight line to the next one stays on free cells.
local G = {}

export type Grid = { w: number, h: number, blocked: { [number]: boolean }, cost: { [number]: number } }

function G.new(w: number, h: number): Grid
	return { w = w, h = h, blocked = {}, cost = {} }
end

function G.index(g: Grid, x: number, y: number): number
	return (y - 1) * g.w + x
end

function G.free(g: Grid, x: number, y: number): boolean
	return x >= 1 and y >= 1 and x <= g.w and y <= g.h and not g.blocked[(y - 1) * g.w + x]
end

-- nearest free cell to (x, y) within radius (rings outward), or nil
function G.nearestFree(g: Grid, x: number, y: number, radius: number): (number?, number?)
	if G.free(g, x, y) then
		return x, y
	end
	for r = 1, radius do
		local best, bx, by = math.huge, nil, nil
		for dy = -r, r do
			for dx = -r, r do
				if math.max(math.abs(dx), math.abs(dy)) == r and G.free(g, x + dx, y + dy) then
					local d = dx * dx + dy * dy
					if d < best then
						best, bx, by = d, x + dx, y + dy
					end
				end
			end
		end
		if bx then
			return bx, by
		end
	end
	return nil, nil
end

-- every cell on the segment is free (supercover sampling at quarter-cell steps)
function G.lineFree(g: Grid, x0: number, y0: number, x1: number, y1: number): boolean
	local dx, dy = x1 - x0, y1 - y0
	local n = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dy)) * 4))
	for i = 0, n do
		local t = i / n
		local fx, fy = x0 + dx * t, y0 + dy * t
		-- check the cells the body overlaps when it straddles a cell border
		for _, ox in { -0.3, 0.3 } do
			for _, oy in { -0.3, 0.3 } do
				if not G.free(g, math.floor(fx + ox + 0.5), math.floor(fy + oy + 0.5)) then
					return false
				end
			end
		end
	end
	return true
end

local DIRS = {
	{ 1, 0, 1 },
	{ -1, 0, 1 },
	{ 0, 1, 1 },
	{ 0, -1, 1 },
	{ 1, 1, 1.41421356 },
	{ 1, -1, 1.41421356 },
	{ -1, 1, 1.41421356 },
	{ -1, -1, 1.41421356 },
}

-- binary heap of { f, index }
local function push(heap: { { number } }, f: number, i: number)
	table.insert(heap, { f, i })
	local c = #heap
	while c > 1 do
		local p = c // 2
		if heap[p][1] <= heap[c][1] then
			break
		end
		heap[p], heap[c] = heap[c], heap[p]
		c = p
	end
end

local function pop(heap: { { number } }): { number }
	local top = heap[1]
	local last = table.remove(heap) :: { number }
	if #heap > 0 then
		heap[1] = last
		local c = 1
		while true do
			local l, r, s = c * 2, c * 2 + 1, c
			if l <= #heap and heap[l][1] < heap[s][1] then
				s = l
			end
			if r <= #heap and heap[r][1] < heap[s][1] then
				s = r
			end
			if s == c then
				break
			end
			heap[s], heap[c] = heap[c], heap[s]
			c = s
		end
	end
	return top
end

-- raw A* path as a list of {x, y} cells from start to goal (both included), or nil when unreachable
function G.find(g: Grid, sx: number, sy: number, tx: number, ty: number, maxNodes: number?): { { number } }?
	if not G.free(g, sx, sy) or not G.free(g, tx, ty) then
		return nil
	end
	local w = g.w
	local start, goal = G.index(g, sx, sy), G.index(g, tx, ty)
	local gScore: { [number]: number } = { [start] = 0 }
	local from: { [number]: number } = {}
	local closed: { [number]: boolean } = {}
	local heap: { { number } } = {}
	local function h(i: number): number
		local x, y = (i - 1) % w + 1, (i - 1) // w + 1
		local dx, dy = math.abs(x - tx), math.abs(y - ty)
		return math.max(dx, dy) + 0.41421356 * math.min(dx, dy)
	end
	push(heap, h(start), start)
	local limit = maxNodes or (g.w * g.h)
	local expanded = 0
	while #heap > 0 do
		local cur = pop(heap)[2]
		if cur == goal then
			local out = {}
			local i: number? = cur
			while i do
				table.insert(out, 1, { (i - 1) % w + 1, (i - 1) // w + 1 })
				i = from[i]
			end
			return out
		end
		if not closed[cur] then
			closed[cur] = true
			expanded += 1
			if expanded > limit then
				return nil
			end
			local x, y = (cur - 1) % w + 1, (cur - 1) // w + 1
			for _, d in DIRS do
				local nx, ny = x + d[1], y + d[2]
				if
					G.free(g, nx, ny) and (d[3] == 1 or (G.free(g, x + d[1], y) and G.free(g, x, y + d[2])))
				then
					local ni = (ny - 1) * w + nx
					if not closed[ni] then
						local cand = gScore[cur] + d[3] + (g.cost[ni] or 0)
						if cand < (gScore[ni] or math.huge) then
							gScore[ni], from[ni] = cand, cur
							push(heap, cand + h(ni), ni)
						end
					end
				end
			end
		end
	end
	return nil
end

-- drop waypoints while the straight line stays free; keeps the first and last cell
function G.smooth(g: Grid, path: { { number } }): { { number } }
	if #path <= 2 then
		return path
	end
	local out = { path[1] }
	local anchor = 1
	local i = 2
	while i <= #path do
		local a = path[anchor]
		if i < #path and G.lineFree(g, a[1], a[2], path[i + 1][1], path[i + 1][2]) then
			i += 1
		else
			table.insert(out, path[i])
			anchor = i
			i += 1
		end
	end
	return out
end

return G
