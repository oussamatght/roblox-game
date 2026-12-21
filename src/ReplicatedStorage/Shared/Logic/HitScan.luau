--!strict
-- Ray vs sphere / capsule intersection used for lag-compensated hit checks. Pure math.
local H = {}

-- Distance along ray (origin + dir*t, dir unit) to a sphere, or nil.
function H.raySphere(origin: Vector3, dir: Vector3, centre: Vector3, radius: number): number?
	local oc = origin - centre
	local b = oc:Dot(dir)
	local c = oc:Dot(oc) - radius * radius
	local disc = b * b - c
	if disc < 0 then
		return nil
	end
	local t = -b - math.sqrt(disc)
	if t < 0 then
		if c <= 0 then
			return 0 -- origin inside
		end
		return nil
	end
	return t
end

-- Approximates a capsule (segment a-b, radius r) by sampling spheres along the segment. Good enough for humanoids.
function H.rayCapsule(origin: Vector3, dir: Vector3, a: Vector3, b: Vector3, radius: number): number?
	local best: number? = nil
	local steps = math.max(2, math.ceil((b - a).Magnitude / (radius * 0.9)))
	for i = 0, steps do
		local c = a:Lerp(b, i / steps)
		local t = H.raySphere(origin, dir, c, radius)
		if t and (not best or t < best) then
			best = t
		end
	end
	return best
end

-- Rotate `dir` randomly within a cone of half-angle `angle` using two uniform randoms in [0,1).
function H.conePerturb(dir: Vector3, angle: number, r1: number, r2: number): Vector3
	if angle <= 0 then
		return dir
	end
	local theta = angle * math.sqrt(r1)
	local phi = r2 * math.pi * 2
	local up = math.abs(dir.Y) < 0.99 and Vector3.yAxis or Vector3.xAxis
	local right = dir:Cross(up).Unit
	local realUp = right:Cross(dir)
	return (dir * math.cos(theta) + (right * math.cos(phi) + realUp * math.sin(phi)) * math.sin(theta)).Unit
end

return H
