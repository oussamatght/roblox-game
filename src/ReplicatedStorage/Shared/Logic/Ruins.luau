--!strict
-- Phase E50: pure helpers for Config/Ruins: how a damaged wall is cut up, where furniture stands, places and missions.
local R = {}

export type Column = { x: number, w: number, kind: string } -- kind: wall, window, door

function R.missionId(world: number): string
	return "purge_" .. world
end

function R.seed(site: any): number
	return site.world * 100 + site.pos[1] % 97 + site.pos[2] % 89
end

-- a wall `len` long as columns from left to right; the front wall has its door in the middle
function R.columns(cfg: any, len: number, front: boolean): { Column }
	local out: { Column } = {}
	local function fill(x0: number, x1: number)
		local span = x1 - x0
		local n = math.max(1, math.floor(span / cfg.column + 0.5))
		for i = 1, n do
			table.insert(out, {
				x = x0 + (i - 0.5) * span / n,
				w = span / n,
				kind = if n >= 3 and i % 2 == 0 then "window" else "wall",
			})
		end
	end
	if front then
		local half = cfg.door.w / 2
		fill(-len / 2, -half)
		table.insert(out, { x = 0, w = cfg.door.w, kind = "door" })
		fill(half, len / 2)
	else
		fill(-len / 2, len / 2)
	end
	return out
end

-- how high the wall still stands `dist` studs from the blast corner; steps of half a stud so neighbours can merge
function R.wallTop(
	full: number,
	hurt: number,
	dist: number,
	w: number,
	d: number,
	least: number,
	roll: number
): number
	if hurt <= 0 then
		return full
	end
	local reach = hurt * (w + d) * 0.62
	if dist >= reach then
		return full
	end
	local k = (dist / reach) ^ 1.3 + (roll - 0.5) * 0.28
	return math.clamp(math.floor(full * k * 2 + 0.5) / 2, least, full)
end

-- the solid parts {bottom, top} of a door or window column that stands `top` high
function R.openingSegments(cfg: any, kind: string, top: number, floors: number): { { number } }
	local out = {}
	local from = 0
	for f = 0, floors - 1 do
		local base = f * cfg.storey
		local sill = base + (if kind == "door" and f == 0 then 0 else cfg.window.sill)
		local head = base + (if kind == "door" and f == 0 then cfg.door.h else cfg.window.top)
		if math.min(sill, top) - from > 0.05 then
			table.insert(out, { from, math.min(sill, top) })
		end
		from = head
		if top <= head then
			return out
		end
	end
	if top - from > 0.05 then
		table.insert(out, { from, top })
	end
	return out
end

-- spot of the k-th piece of furniture on a floor: along the walls of the side that still stands, clear of the door
-- (front middle), the stairs (right wall) and the loot. `cut` = which end (z) was hit. Faces the room.
function R.furniture(
	k: number,
	w: number,
	d: number,
	thick: number,
	cut: number,
	floor: number,
	stairs: number
): { x: number, z: number, yaw: number }?
	local back = -cut * (d / 2 - thick - 1.8)
	local right = w / 2 - thick - stairs - 2
	local face = if cut > 0 then 180 else 0
	if k == 1 then
		-- the front wall holds the door: step aside
		return { x = if cut < 0 and floor == 0 then right - 0.5 else right - 1, z = back, yaw = face }
	elseif k == 2 then
		return { x = -w / 2 + thick + 2.2, z = back, yaw = face }
	elseif k == 3 then
		return { x = -w / 2 + thick + 2, z = -cut * 1.5, yaw = 90 }
	elseif k == 4 and w >= 20 then
		return { x = right - 6, z = if cut < 0 and floor == 0 then back + 5 else back, yaw = face }
	end
	return nil
end

-- place ids used by missions, the guide and the map
function R.places(cfg: any, zones: any): { [string]: Vector3 }
	local out = {}
	for _, s in cfg.sites do
		local z = zones[s.zone]
		out[s.id] = Vector3.new(z.center[1] + s.pos[1], z.altitude or 0, z.center[2] + s.pos[2])
	end
	return out
end

-- the site of a kind in a world ("raiders", "haven", or nil = its first nest)
function R.find(cfg: any, world: number, kind: string?): any?
	for _, s in cfg.sites do
		if s.world == world and (s.kind == kind or (kind == nil and cfg.kinds[s.kind].crowd > 0)) then
			return s
		end
	end
	return nil
end

-- side mission purge_<world>: get help, clear a nest, wipe out the gang, come home
function R.missions(cfg: any, siege: any, into: { [string]: any })
	local m = cfg.mission
	for _, sg in siege.sites do -- level and chapter follow the world's tank hunt
		local g = sg.world - 1
		local haven, nest, camp =
			R.find(cfg, sg.world, "haven"), R.find(cfg, sg.world), R.find(cfg, sg.world, "raiders")
		if haven and nest and camp then
			into[R.missionId(sg.world)] = {
				nameKey = "ruin.mission",
				descKey = "ruin.mission.d",
				type = "clear",
				level = sg.level,
				credits = m.credits + m.creditsPerWorld * g,
				xp = m.xp + m.xpPerWorld * g,
				chapter = sg.chapter,
				main = false,
				timeLimit = 0,
				objectives = {
					{ kind = "reach", poi = haven.id },
					{ kind = "recruit", poi = haven.id },
					{ kind = "purge", poi = nest.id },
					{ kind = "rout", poi = camp.id },
					{ kind = "reach", poi = haven.id },
				},
			}
		end
	end
end

-- how many infected may still rise in a nest right now
function R.nestWave(cfg: any, crowd: number, spawned: number, alive: number): number
	return math.clamp(
		math.min(cfg.nest.perWave, cfg.nest.alive - alive, crowd - spawned),
		0,
		cfg.nest.perWave
	)
end

return R
