--!strict
-- Phase E63: pure rules of the surprises (Config/Surprises).
local S = {}

export type Reward = { credits: number, xp: number, scrap: number }

function S.places(cfg: any, zones: any): { [string]: Vector3 }
	local out = {}
	for _, s in cfg.sites do
		local z = zones[s.zone]
		out[s.id] = Vector3.new(z.center[1] + s.pos[1], z.altitude or 0, z.center[2] + s.pos[2])
	end
	return out
end

function S.ofWorld(cfg: any, world: number): any?
	for _, s in cfg.sites do
		if s.world == world then
			return s
		end
	end
	return nil
end

function S.reward(cfg: any, world: number, first: boolean): Reward
	local r = if first then cfg.reward.first else cfg.reward.again
	local more = cfg.reward.perWorld * (world - 1) * (if first then 1 else 0.4)
	return { credits = math.floor(r.credits + more), xp = math.floor(r.xp + more), scrap = r.scrap }
end

function S.hp(cfg: any, site: any): number
	return site.hp * (1 + cfg.hpPerWorld * (site.world - 1))
end

-- what the progress bar counts to
function S.goal(site: any): number
	return site.goal or site.seconds or site.targets or 1
end

-- how many of a wave may come now
function S.wave(cfg: any, want: number, alive: number): number
	return math.clamp(cfg.mobs.alive - alive, 0, want)
end

-- the melody of a round, 1..4, never the same key three times in a row
function S.tune(first: number, round: number, roll: () -> number): { number }
	local out: { number } = {}
	for i = 1, first + round - 1 do
		local n = math.clamp(math.floor(roll() * 4) + 1, 1, 4)
		if i > 2 and out[i - 1] == n and out[i - 2] == n then
			n = n % 4 + 1
		end
		out[i] = n
	end
	return out
end

-- a number 1..n that is not the last one
function S.other(n: number, last: number, roll: number): number
	local k = math.clamp(math.floor(roll * (n - 1)) + 1, 1, n - 1)
	return if k >= last and last > 0 then k + 1 else k
end

-- one outcome by weight, never the same twice in a row
function S.wish(outcomes: { [string]: any }, last: string?, roll: number): string
	local ids = {}
	local sum = 0
	for id, o in outcomes do
		if id ~= last then
			table.insert(ids, id)
			sum += o.weight
		end
	end
	table.sort(ids)
	local at = roll * sum
	for _, id in ids do
		at -= outcomes[id].weight
		if at < 0 then
			return id
		end
	end
	return ids[#ids]
end

-- which of the living parts open next: `n` different ones
function S.pick(living: { number }, n: number, roll: () -> number): { number }
	local pool, out = table.clone(living), {}
	while #out < n and #pool > 0 do
		table.insert(out, table.remove(pool, math.clamp(math.floor(roll() * #pool) + 1, 1, #pool)) :: number)
	end
	return out
end

-- closest distance on the ground from p to the line a-b (an arm that slams down)
function S.lineDistance(p: Vector3, a: Vector3, b: Vector3): number
	local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local ap = Vector3.new(p.X - a.X, 0, p.Z - a.Z)
	local len = ab:Dot(ab)
	local f = if len > 0 then math.clamp(ap:Dot(ab) / len, 0, 1) else 0
	return (ap - ab * f).Magnitude
end

return S
