--!strict
-- Phase E20: damage the infected do to vehicles (Config/VehicleThreat). Pure maths; VehicleService applies it.
local T = {}

-- Which column of {tank, heli} applies: aircraft use the second one.
function T.base(cfg: any, vehicleClass: string): number
	local v = cfg.vehicle or { 0, 0 }
	return if vehicleClass == "heli" or vehicleClass == "plane" then v[2] else v[1]
end

-- Hull damage of one hit. base = per 1000 HP of hull, so a Titan and a buggy lose the same share before class/armour.
function T.damage(
	t: any,
	cfg: any,
	class: string,
	maxHp: number,
	armor: number,
	players: number,
	mult: number
): number
	local base = T.base(cfg, class)
	if base <= 0 or mult <= 0 then
		return 0
	end
	local difficulty = 1 + t.perExtraPlayer * math.max(players - 1, 0)
	return base / t.baseline * maxHp * (t.class[class] or 1) * (1 - armor * t.armorShare) * difficulty * mult
end

-- Distance from a point to the hull box, so big vehicles can be hit at their sides and not only at their centre.
function T.hullDistance(cf: CFrame, size: { number }, point: Vector3): number
	local l = cf:PointToObjectSpace(point)
	local d = Vector3.new(
		math.max(math.abs(l.X) - size[1] / 2, 0),
		math.max(math.abs(l.Y) - size[2] / 2, 0),
		math.max(math.abs(l.Z) - size[3] / 2, 0)
	)
	return d.Magnitude
end

return T
