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

return Ammo
