--!strict
-- Phase E41: pure rules for vehicle supply crates (Config/Supplies). Used by SupplyService, the Garage screen and tests.
local S = {}

-- Does this vehicle take this kind of supply? fuel: any vehicle with a tank; heavy: a turret firing "heavy" or a
-- pilot / hull machine gun (Vehicles.gunnery.pilotAmmo.gun); shell: a cannon turret; rocket: a rocket pod.
function S.accepts(vcfg: any, gunnery: any, kind: string): boolean
	if kind == "fuel" then
		return (vcfg.fuel or 0) > 0
	end
	if vcfg.turret and vcfg.turret.ammo == kind then
		return true
	end
	if (vcfg.pilotGun or vcfg.hullGun) and gunnery.pilotAmmo.gun == kind then
		return true
	end
	if vcfg.rockets and gunnery.pilotAmmo.rocket == kind then
		return true
	end
	return false
end

-- Vehicle ids that take this kind, sorted by name for a stable list.
function S.vehiclesFor(vehicles: { [string]: any }, gunnery: any, kind: string): { string }
	local out = {}
	for id, v in vehicles do
		if S.accepts(v, gunnery, kind) then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

-- Pours from the crate in hand into what the vehicle is missing. Returns moved, left in the crate.
function S.transfer(left: number, missing: number): (number, number)
	local moved = math.max(0, math.min(left, math.floor(missing)))
	return moved, left - moved
end

-- How many of a crate can be bought now: stack room, the per-press cap and what the wallet allows.
function S.canBuy(crate: any, have: number, want: number, buyMax: number, credits: number): number
	local n = math.min(math.floor(want), buyMax, crate.stack - have)
	n = math.min(n, math.floor(credits / crate.price))
	return math.max(0, n)
end

return S
