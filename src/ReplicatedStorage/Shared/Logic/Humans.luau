--!strict
-- Phase E51: decisions of armed people (Config/Humans) as pure functions; HumanService feeds them raycast results.
local H = {}

export type Seen = { dist: number, kind: string, near: boolean? }

-- who stands in a camp of `world`
function H.gang(cfg: any, world: number): { string }
	for _, g in cfg.gangs do
		if world >= g.from and world <= g.to then
			return g.team
		end
	end
	return cfg.gangs[#cfg.gangs].team
end

-- a type's stats in `world` (health and damage grow a little per world)
function H.stats(cfg: any, typeId: string, world: number): any
	local base = cfg.types[typeId]
	local out = table.clone(base)
	local n = math.max(world - 1, 0)
	out.hp = math.floor(base.hp * (1 + cfg.perWorld.hp * n) + 0.5)
	out.damage = base.damage * (1 + cfg.perWorld.damage * n)
	return out
end

-- lower = shot at first. Infected that come close matter more than anybody far away.
function H.priority(dist: number, kind: string): number
	if kind == "infected" then
		return if dist < 24 then dist * 0.6 else dist * 1.7 + 20
	end
	return dist
end

-- chance that one bullet hits. fought = seconds since this fight began, rank = place among those who shoot at the same
-- player (1 = first): so a whole gang is dangerous, but never a sudden death
function H.chance(
	cfg: any,
	stats: any,
	dist: number,
	targetSpeed: number,
	crouched: boolean,
	fought: number,
	rank: number
): number
	local b = cfg.brain
	local c = stats.accuracy
		- b.falloff * math.clamp(dist / stats.range, 0, 1)
		- (if targetSpeed > 10 then b.moving else 0)
		- (if crouched then b.crouched else 0)
	c *= b.warmupFrom + (1 - b.warmupFrom) * math.clamp(fought / b.warmup, 0, 1)
	if rank > b.aimers then
		c *= b.suppress
	end
	return math.clamp(c, b.least, 0.95)
end

-- notices somebody? once the fight is on there is no cone any more
function H.notices(
	cfg: any,
	stats: any,
	look: Vector3,
	to: Vector3,
	alert: boolean,
	night: boolean,
	crouched: boolean
): boolean
	local b = cfg.brain
	local range = stats.range * (if night then b.sightNight else 1)
	if crouched and not alert then
		range *= b.crouchSight
	end
	local d = to.Magnitude
	if d > range then
		return false
	end
	if alert or d < 9 then
		return true
	end
	local flat, face = Vector3.new(to.X, 0, to.Z), Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.1 or face.Magnitude < 0.1 then
		return true
	end
	return math.deg(math.acos(math.clamp(face.Unit:Dot(flat.Unit), -1, 1))) <= b.sightCone / 2
end

-- what the legs should do: "reload" and "cover" look for shelter, "advance", "retreat", "strafe"
function H.move(stats: any, dist: number, reloading: boolean, sees: boolean, health: number): string
	if reloading or health < 0.3 then
		return "cover"
	elseif not sees then
		return "advance"
	elseif dist > stats.prefer * 1.5 then
		return "advance"
	elseif dist < math.min(stats.prefer * 0.45, 12) then
		return "retreat"
	end
	return "strafe"
end

return H
