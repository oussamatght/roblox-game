--!strict
-- Phase E6a pure helpers: furniture placement inside the modular building (ModelFactory/Buildings), door bash
-- damage, safe-house securing rules and point-in-rectangle tests. No Instances here, so specs run anywhere.
local S = {}

export type Placement = { piece: string, floor: number, x: number, z: number, yaw: number }

-- The modular building keeps two lanes clear: the front door lane (centre of the +Z wall) and the stairwell in the
-- back-right corner (x > w/2-13, z < -d/2+13 on every floor).
function S.blocked(w: number, d: number, x: number, z: number): boolean
	if math.abs(x) < 6 and z > d / 2 - 16 then
		return true
	end
	if x > w / 2 - 15 and z < -d / 2 + 16 then
		return true
	end
	return false
end

-- Yaw that puts a piece's back (local -Z) against the nearest wall.
function S.wallYaw(w: number, d: number, x: number, z: number): number
	local gaps = { back = z + d / 2, front = d / 2 - z, left = x + w / 2, right = w / 2 - x }
	local best, side = math.huge, "back"
	for k, v in gaps do
		if v < best or (v == best and k < side) then
			best, side = v, k
		end
	end
	if side == "front" then
		return math.pi
	elseif side == "left" then
		return math.pi / 2
	elseif side == "right" then
		return -math.pi / 2
	end
	return 0
end

-- Deterministic furniture layout. reserved = local {x, z, floor} points (loot/zombie markers) kept clear.
function S.furnish(
	w: number,
	d: number,
	floors: number,
	pieces: { string },
	reserved: { { number } },
	opts: { cell: number, perCells: number, maxPerFloor: number, keepOut: number }
): { Placement }
	local out: { Placement } = {}
	if #pieces == 0 then
		return out
	end
	local k = 0
	for f = 0, floors - 1 do
		local cells = {}
		local x = -w / 2 + opts.cell / 2 + 1
		while x <= w / 2 - opts.cell / 2 - 1 do
			local z = -d / 2 + opts.cell / 2 + 1
			while z <= d / 2 - opts.cell / 2 - 1 do
				local ok = not S.blocked(w, d, x, z)
				if ok then
					for _, r in reserved do
						if r[3] == f and (r[1] - x) ^ 2 + (r[2] - z) ^ 2 < opts.keepOut * opts.keepOut then
							ok = false
							break
						end
					end
				end
				if ok then
					table.insert(cells, { x, z })
				end
				z += opts.cell
			end
			x += opts.cell
		end
		local n = math.min(opts.maxPerFloor, math.max(1, math.floor(#cells / opts.perCells)))
		n = math.min(n, #cells)
		if n > 0 then
			local step = #cells / n
			for i = 0, n - 1 do
				local c = cells[math.floor(i * step) + 1]
				k += 1
				table.insert(out, {
					piece = pieces[(k - 1) % #pieces + 1],
					floor = f,
					x = c[1],
					z = c[2],
					yaw = S.wallYaw(w, d, c[1], c[2]),
				})
			end
		end
	end
	return out
end

-- Door hp after `dt` seconds with `n` zombies bashing it.
function S.bash(hp: number, n: number, perZombie: number, dt: number): number
	return math.max(0, hp - n * perZombie * dt)
end

-- A safe house can be secured only when no living infected is within `radius`.
function S.canSecure(zombieDistances: { number }, radius: number): boolean
	for _, dist in zombieDistances do
		if dist < radius then
			return false
		end
	end
	return true
end

-- Point inside an axis-aligned rectangle centred (cx, cz) with size w x d, grown by margin.
function S.inRect(
	cx: number,
	cz: number,
	w: number,
	d: number,
	x: number,
	z: number,
	margin: number?
): boolean
	local m = margin or 0
	return math.abs(x - cx) <= w / 2 + m and math.abs(z - cz) <= d / 2 + m
end

-- World {x, z} of a zone-relative position.
function S.world(zones: { [string]: any }, zoneId: string, pos: { number }): (number, number)
	local c = zones[zoneId].center
	return c[1] + pos[1], c[2] + pos[2]
end

return S
