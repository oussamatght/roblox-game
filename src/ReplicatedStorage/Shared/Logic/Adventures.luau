--!strict
-- Phase E68: pure rules of Config/Adventures: the balloon's way, where treasures lie, how hot a hunter is, what bites.
local Frontiers = require(script.Parent.Frontiers)
local A = {}

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- seconds of a whole flight
function A.flightTime(c: any): number
	return c.rise * 2 + 2 * math.pi * c.radius / c.speed
end

-- where the balloon is `t` seconds after the start, in the land's own frame (y = height above its pad)
function A.balloonAt(c: any, t: number): Vector3
	local px, pz = c.spot[1], c.spot[2]
	local r0, a0 = math.sqrt(px * px + pz * pz), math.atan2(pz, px)
	local ring = 2 * math.pi * c.radius / c.speed
	local r, a, y = c.radius, a0, c.height
	local function climb(k: number)
		r = r0 + (c.radius - r0) * smooth((k - 0.35) / 0.65)
		y = c.height * smooth(k)
	end
	if t <= c.rise then
		climb(t / c.rise)
	elseif t < c.rise + ring then
		local u = (t - c.rise) / ring
		-- slow start and stop on the circle
		a = a0 + 2 * math.pi * (u - 0.5 * math.sin(2 * math.pi * u) / (2 * math.pi))
		y = c.height + c.sway * math.sin(u * math.pi * 6)
	else
		climb(1 - (t - c.rise - ring) / c.rise)
	end
	return Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
end

-- the lanterns of a flight, beside its circle
function A.lanterns(c: any, seed: number): { Vector3 }
	local rng = Random.new(seed)
	local l = c.lanterns
	local a0 = math.atan2(c.spot[2], c.spot[1])
	local out = {}
	for i = 1, l.count do
		local a = a0 + (i / (l.count + 1)) * 2 * math.pi
		local side = if i % 2 == 0 then 1 else -1
		local r = c.radius + side * rng:NextNumber(l.out[1], l.out[2])
		table.insert(
			out,
			Vector3.new(math.cos(a) * r, c.height + rng:NextNumber(l.up[1], l.up[2]), math.sin(a) * r)
		)
	end
	return out
end

-- the places where a land can hide its treasure (local x, z); the same on every server
function A.treasureSpots(cfg: any, fr: any, world: number, village: number): { Vector2 }
	local rng = Random.new(6850 + world)
	local out: { Vector2 } = {}
	local h = fr.size / 2 - 40
	for _ = 1, 4000 do
		if #out >= cfg.candidates then
			break
		end
		local x, z = rng:NextNumber(-h, h), rng:NextNumber(-h, h)
		local ok = x * x + z * z > cfg.away * cfg.away and Frontiers.free(fr, x, z, 8, village)
		for _, p in out do
			ok = ok and (p - Vector2.new(x, z)).Magnitude > 60
		end
		if ok then
			table.insert(out, Vector2.new(x, z))
		end
	end
	return out
end

function A.heat(cfg: any, distance: number): string
	return if distance <= cfg.heat.hot then "hot" elseif distance <= cfg.heat.warm then "warm" else "cold"
end

function A.treasurePay(
	cfg: any,
	world: number,
	first: boolean
): { credits: number, xp: number, tokens: number }
	local r = cfg.reward
	local k = if first then 1 else r.again
	return {
		credits = math.floor((r.credits + r.perWorld * (world - 1)) * k),
		xp = math.floor((r.xp + r.perWorld * (world - 1)) * k),
		tokens = if first then r.tokens else 0,
	}
end

-- what bites for a roll 0..1
function A.bite(cfg: any, roll: number): string
	local names, total = {}, 0
	for name, n in cfg.chance do
		table.insert(names, name)
		total += n
	end
	table.sort(names)
	local at = math.clamp(roll, 0, 0.999999) * total
	for _, name in names do
		at -= cfg.chance[name]
		if at < 0 then
			return name
		end
	end
	return names[#names]
end

-- save key and text key of a fish: the world's own fish has its number
function A.fishId(kind: string, world: number): string
	return if kind == "world" then "w" .. world else kind
end

return A
