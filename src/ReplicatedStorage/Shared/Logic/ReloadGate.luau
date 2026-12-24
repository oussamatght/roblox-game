--!strict
-- E47 (owner: "the gun charges twice"): when a reload is over, as the client sees it. The client's own timer ends one
-- network round trip before the server's new magazine arrives; with Fire still held the gun then looked empty and a
-- second reload started. The gate stays closed until the server's ammo update shows the refilled magazine (or `grace`
-- seconds after the expected end, in case the server refused the reload). Pure: no Instances, tested in Fixes47.spec.
local G = {}

export type Gate = { weapon: string, fromMag: number, expires: number }

function G.start(weapon: string, mag: number, duration: number, grace: number, now: number): Gate
	return { weapon = weapon, fromMag = mag, expires = now + duration + grace }
end

-- true while a reload is running or its result has not arrived yet
function G.closed(gate: Gate?, now: number): boolean
	return gate ~= nil and now < gate.expires
end

-- an ammo update from the server: true when it is the end of this reload (more rounds than when it started)
function G.confirms(gate: Gate?, weapon: string, mag: number): boolean
	return gate ~= nil and gate.weapon == weapon and mag > gate.fromMag
end

return G
