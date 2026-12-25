--!strict
--!native
-- Phase E50: pure maths of Config/Relief: how much room a cell has, and how high the ground stands there.
local R = {}

-- `room`: 0 = blocked, anything else = open. Turns the open cells into their distance (in cells) from the nearest
-- blocked one, capped by the value they start with (two sweeps, city-block metric).
function R.distances(room: buffer, w: number, d: number)
	for z = 0, d - 1 do
		local row = z * w
		for x = 0, w - 1 do
			local i = row + x
			local v = buffer.readu8(room, i)
			if v > 0 then
				if x > 0 then
					v = math.min(v, buffer.readu8(room, i - 1) + 1)
				end
				if z > 0 then
					v = math.min(v, buffer.readu8(room, i - w) + 1)
				end
				buffer.writeu8(room, i, v)
			end
		end
	end
	for z = d - 1, 0, -1 do
		local row = z * w
		for x = w - 1, 0, -1 do
			local i = row + x
			local v = buffer.readu8(room, i)
			if v > 0 then
				if x < w - 1 then
					v = math.min(v, buffer.readu8(room, i + 1) + 1)
				end
				if z < d - 1 then
					v = math.min(v, buffer.readu8(room, i + w) + 1)
				end
				buffer.writeu8(room, i, v)
			end
		end
	end
end

-- surface height above the old flat ground at (x, z) for a cell with `room` free cells around it
function R.height(cfg: any, amp: number, room: number, x: number, z: number): number
	local n = cfg.noise
	local k = math.clamp((room - 1) / cfg.rise, 0, 1)
	k = k * k * (3 - 2 * k)
	local v = math.noise(x * n.long, z * n.long, n.seed) * (1 - n.shortShare)
		+ math.noise(x * n.short, z * n.short, n.seed + 3) * n.shortShare
	return cfg.skin + amp * k * math.clamp(v + 0.45, 0, 1)
end

-- fill (0..1) of the three voxels stacked from -size up so that the smooth surface lies at height h. Measured in Studio:
-- the surface of a column is half a voxel below its filled volume.
function R.fill(h: number, size: number): (number, number, number)
	local f = (h + size / 2) / size
	return math.clamp(f, 0, 1), math.clamp(f - 1, 0, 1), math.clamp(f - 2, 0, 1)
end

-- E67: the same for any number of layers: fill of the voxel `layer` (1 = the one from -size to 0)
function R.fillAt(h: number, size: number, layer: number): number
	return math.clamp((h + size / 2) / size - (layer - 1), 0, 1)
end

-- do 3D grass blades grow at (x, z)? (rules: Config/Relief.blades)
function R.blades(c: any, x: number, z: number): boolean
	return math.noise(x * c.scale, z * c.scale, 21.7) > c.above
end

return R
