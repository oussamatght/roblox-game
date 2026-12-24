--!strict
-- Phase E65: where the landmarks and the extra checkpoints of a world stand. Pure (server, map, specs).
local W = {}

function W.places(cfg: any, zones: any): { [string]: Vector3 }
	local out = {}
	for _, s in cfg.sites do
		local z = zones[s.zone]
		out[s.id] = Vector3.new(z.center[1] + s.pos[1], z.altitude or 0, z.center[2] + s.pos[2])
	end
	return out
end

function W.ofWorld(cfg: any, world: number): any?
	for _, s in cfg.sites do
		if s.world == world then
			return s
		end
	end
	return nil
end

-- the Logic/Pois name a kind of checkpoint stands at in this world (Config/Checkpoints.more)
function W.poi(kind: any, world: number): string
	return (string.gsub(W.spot(kind, world).poi, "%%d", tostring(world)))
end

-- place, offset and name of a kind in one world (`swap` = another place where the usual one is taken)
function W.spot(kind: any, world: number): any
	return kind.swap and kind.swap[world] or kind
end

function W.flagId(world: number, kind: string): string
	return world .. ":" .. kind
end

function W.parse(id: string): (number?, string?)
	local n, kind = string.match(id, "^(%d+):(%a+)$")
	return tonumber(n), kind
end

return W
