--!strict
-- Phase E67: pure helpers for Config/Frontiers: which land a point is in, and where its places stand.
local F = {}

-- direction from the centre of a land to its road (world x, z)
local ENTRY: { [string]: { number } } = { N = { 0, 1 }, S = { 0, -1 }, E = { 1, 0 }, W = { -1, 0 } }

function F.siteAt(cfg: any, x: number, z: number): any?
	local h = cfg.size / 2
	for _, s in cfg.sites do
		if math.abs(x - s.center[1]) <= h and math.abs(z - s.center[2]) <= h then
			return s
		end
	end
	return nil
end

-- the home zone of the land at (x, z), or nil outside every frontier
function F.homeAt(cfg: any, x: number, z: number): string?
	local s = F.siteAt(cfg, x, z)
	return s and s.zone
end

function F.ofWorld(cfg: any, world: number): any?
	for _, s in cfg.sites do
		if s.world == world then
			return s
		end
	end
	return nil
end

-- turn (degrees) of a land: its local -Z looks to its road
function F.yaw(s: any): number
	local e = ENTRY[s.entry]
	return math.deg(math.atan2(-e[1], -e[2]))
end

-- a spot inside a land (x to the right, z away from the road) as world x, z
function F.toWorld(s: any, x: number, z: number): (number, number)
	local a = math.rad(F.yaw(s))
	local c, n = math.round(math.cos(a)), math.round(math.sin(a))
	return s.center[1] + x * c + z * n, s.center[2] - x * n + z * c
end

function F.villageId(world: number, i: number): string
	return "FV" .. world .. "_" .. i
end

-- every named place: FR<world> (the plaza) and FV<world>_<n> (villages and camps)
function F.places(cfg: any): { [string]: Vector3 }
	local out = {}
	for _, s in cfg.sites do
		out[s.id] = Vector3.new(s.center[1], 0, s.center[2])
		for i, p in cfg.spots.villages do
			local x, z = F.toWorld(s, p[1], p[2])
			out[F.villageId(s.world, i)] = Vector3.new(x, 0, z)
		end
	end
	return out
end

-- the villages in the shape of Config/Ruins.sites (RuinService gives them their nests and gangs)
function F.ruins(cfg: any): { any }
	local out = {}
	for _, s in cfg.sites do
		for i, p in cfg.spots.villages do
			table.insert(out, {
				id = F.villageId(s.world, i),
				world = s.world,
				zone = s.zone,
				kind = s.villages[i],
				pos = { p[1], p[2] },
			})
		end
	end
	return out
end

-- free ground for a plant or a marker, in local studs: off the plaza, the villages, the lake, the road and the `free`
-- circles
function F.free(cfg: any, x: number, z: number, margin: number, village: number): boolean
	if x * x + z * z < (cfg.plaza + margin) ^ 2 then
		return false
	end
	local sp = cfg.spots
	for _, p in sp.villages do
		if (x - p[1]) ^ 2 + (z - p[2]) ^ 2 < (village + margin) ^ 2 then
			return false
		end
	end
	local reach = cfg.lake.radius + cfg.lake.wobble + margin
	if (x - sp.lake[1]) ^ 2 + (z - sp.lake[2]) ^ 2 < reach ^ 2 then
		return false
	end
	for _, p in sp.free do
		if (x - p[1]) ^ 2 + (z - p[2]) ^ 2 < (p[3] + margin) ^ 2 then
			return false
		end
	end
	for _, p in { sp.flag, sp.beacon } do
		if (x - p[1]) ^ 2 + (z - p[2]) ^ 2 < (12 + margin) ^ 2 then
			return false
		end
	end
	return not (z < 0 and math.abs(x) < 16 + margin)
end

-- height of the water and its banks at a distance `d` from the middle of a lake: (surface height, is water).
-- nil = outside the banks
function F.lakeAt(cfg: any, d: number, wobble: number): (number?, boolean)
	local l = cfg.lake
	local r = l.radius + wobble * l.wobble
	if d < r then
		return l.level, true
	elseif d < r + l.bank then
		local k = (d - r) / l.bank
		return l.bankHeight * (1 - k * k), false
	end
	return nil, false
end

-- infected in a wave for a number of defenders
function F.wave(cfg: any, wave: number, defenders: number): number
	return cfg.beacon.waves[wave] + cfg.beacon.perPlayer * math.max(0, defenders - 1)
end

-- what holding a land pays: the full reward the first time, a share later
function F.pay(cfg: any, world: number, first: boolean): { credits: number, xp: number, tokens: number }
	local r = cfg.reward.held
	local k = if first then 1 else cfg.reward.again
	return {
		credits = math.floor((r.credits + r.perWorld * (world - 1)) * k),
		xp = math.floor((r.xp + r.perWorld * (world - 1)) * k),
		tokens = if first then r.tokens else 0,
	}
end

return F
