--!strict
--!optimize 2
-- Phase E60: how often a body is posed (Config/Perf.animLod). A crowd is mostly behind you or behind each other: only
-- the closest few get every frame, the rest share what is left, and what is out of sight just keeps its rhythm.
local L = {}

-- the distance up to which bodies are posed every frame: the usual range, less when more than `full` stand inside it
function L.cut(sorted: { number }, cfg: any): number
	local last = sorted[cfg.full]
	return if last and last < cfg.near then last else cfg.near
end

-- 1 = every frame, 3 = every third, 0 = not at all. seen = inside the picture; big = a boss (never slowed much)
-- packed = more than `crowd` bodies are close: the ones behind the front row take the slower rhythm
function L.every(cfg: any, d: number, cut: number, seen: boolean, big: boolean, packed: boolean?): number
	if d >= cfg.far then
		return 0
	end
	local n = if d <= cut then 1 elseif d < cfg.mid and not packed then cfg.midEvery else cfg.farEvery
	if not seen then
		n = math.max(n, if big then cfg.unseenBoss else cfg.unseen)
	end
	return n
end

-- is something of `size` at `to` (from the camera) inside the picture? look = unit, half = half the picture's diagonal
function L.seen(look: Vector3, to: Vector3, half: number, size: number): boolean
	local d = to.Magnitude
	if d <= size then
		return true
	end
	local angle = math.acos(math.clamp(look:Dot(to) / d, -1, 1))
	return angle <= half + math.asin(math.min(size / d, 1))
end

-- half the angle across the corners of the picture
function L.half(fovDegrees: number, aspect: number): number
	return math.atan(math.tan(math.rad(fovDegrees) / 2) * math.sqrt(1 + aspect * aspect))
end

return L
