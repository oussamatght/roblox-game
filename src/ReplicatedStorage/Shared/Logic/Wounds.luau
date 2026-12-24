--!strict
-- Phase E58: which limb a shot strikes, when a limb gives way, and when a body that plays dead gets up. Pure maths,
-- the numbers are in Config/Wounds.
local W = {}

export type Wounds =
	{ legs: number, right: number, left: number, stage: string, armR: boolean, armL: boolean }
export type Zone = "legs" | "right" | "left" | "body"

function W.new(): Wounds
	return { legs = 0, right = 0, left = 0, stage = "", armR = false, armL = false }
end

function W.canFall(cfg: any, tier: string, kin: string, gait: string, plates: number): boolean
	return cfg.tiers[tier] == true and not cfg.never[kin] and not cfg.never[gait] and plates == 0
end

-- origin, dir (unit): the shot; body: the root of the infected; scale: its size
function W.zone(cfg: any, origin: Vector3, dir: Vector3, body: CFrame, scale: number): Zone
	-- where the shot passes the body: the point of its line that lies beside the body's upright axis
	local flat = Vector3.new(dir.X, 0, dir.Z)
	local len = flat.Magnitude
	if len < 0.05 then
		return "body" -- straight from above
	end
	local to = body.Position - origin
	local t = (to.X * flat.X + to.Z * flat.Z) / (len * len)
	local p = body:PointToObjectSpace(origin + dir * math.max(t, 0)) / scale
	local z = cfg.zones
	if p.Y < z.leg then
		return "legs"
	end
	-- from the side the near arm covers the chest: only a shot that is clearly off centre counts as an arm
	if p.Y > z.armLow and p.Y < z.armHigh and math.abs(p.X) > z.arm and math.abs(p.X) < z.width then
		return if p.X > 0 then "right" else "left"
	end
	return "body"
end

-- adds damage (share of full health) to a limb; returns what gave way: "limp", "crawl", "armR", "armL" or nil
function W.hurt(cfg: any, w: Wounds, zone: Zone, share: number): string?
	if zone == "legs" then
		w.legs += share
		if w.stage ~= "crawl" and w.legs >= cfg.leg.crawl then
			w.stage = "crawl"
			return "crawl"
		elseif w.stage == "" and w.legs >= cfg.leg.limp then
			w.stage = "limp"
			return "limp"
		end
	elseif zone == "right" then
		w.right += share
		if not w.armR and w.right >= cfg.arm.breaks then
			w.armR = true
			return "armR"
		end
	elseif zone == "left" then
		w.left += share
		if not w.armL and w.left >= cfg.arm.breaks then
			w.armL = true
			return "armL"
		end
	end
	return nil
end

-- what is left of it: speed, damage per blow, time between blows (all as factors)
function W.effect(cfg: any, w: Wounds): (number, number, number)
	local speed = if w.stage == "crawl"
		then cfg.leg.crawlSpeed
		elseif w.stage == "limp" then cfg.leg.limpSpeed
		else 1
	local damage = if w.stage == "crawl" then cfg.leg.crawlDamage else 1
	local cooldown = 1
	for _, broken in { w.armR, w.armL } do
		if broken then
			damage *= cfg.arm.damage
			cooldown *= cfg.arm.cooldown
		end
	end
	return speed, damage, cooldown
end

-- the line of one arm (side 1 = right, -1 = left) and how thick it is
function W.arm(cfg: any, body: CFrame, scale: number, side: number): (Vector3, Vector3, number)
	local r = cfg.reach
	return body * (Vector3.new(r.x * side, r.top, 0) * scale),
		body * (Vector3.new(r.x * side, r.bottom, 0) * scale),
		r.radius * scale
end

-- the line and the head of a body that lies or crawls: { a, b, head } in world space
function W.lying(cfg: any, body: CFrame, scale: number): (Vector3, Vector3, Vector3)
	local l = cfg.low
	return body * (Vector3.new(0, -l.drop, l.back) * scale),
		body * (Vector3.new(0, -l.drop, -l.front) * scale),
		body * (Vector3.new(0, -l.headDrop, -l.headAhead) * scale)
end

-- does a pretender notice somebody at this distance?
function W.notices(cfg: any, dist: number, speed: number, crouched: boolean): boolean
	local r = cfg.fallen.range
	return dist <= (if crouched then r.crouch elseif speed >= cfg.fallen.runSpeed then r.run else r.stand)
end

return W
