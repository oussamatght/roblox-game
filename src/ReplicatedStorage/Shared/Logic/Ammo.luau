--!strict
-- Magazine + reserve arithmetic. Pure.
local Ammo = {}

-- Returns newMag, newReserve after a reload completes. Tactical reload keeps the chambered round (+1) if allowed.
function Ammo.reload(mag: number, reserve: number, magSize: number, chamberBonus: boolean): (number, number)
	local cap = magSize + ((chamberBonus and mag > 0) and 1 or 0)
	local need = cap - mag
	if need <= 0 or reserve <= 0 then
		return mag, reserve
	end
	local take = math.min(need, reserve)
	return mag + take, reserve - take
end

function Ammo.canReload(mag: number, reserve: number, magSize: number): boolean
	return reserve > 0 and mag < magSize
end

-- E53: how long a reload takes and how many shells the hand puts in (0 = a magazine). Client and server use the same
-- numbers, so the animation ends when the rounds are in.
function Ammo.reloadTime(cfg: any, mag: number, reserve: number): (number, number)
	local base = if mag == 0 then cfg.reloadEmpty or cfg.reload else cfg.reload
	if not cfg.shellByShell then
		return base, 0
	end
	local n = math.max(1, math.min(cfg.mag - mag, reserve))
	return base * (n + if mag == 0 then 1 else 0.5), n -- + the pump, or bringing the hand back
end

return Ammo
