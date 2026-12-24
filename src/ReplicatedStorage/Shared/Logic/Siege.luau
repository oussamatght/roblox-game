--!strict
-- Phase E49: pure helpers for Config/Siege: creature entries, missions, places, and the armour rule.
local S = {}

function S.missionId(world: number): string
	return "siege_" .. world
end

-- place ids used by missions, the guide and the map
function S.places(cfg: any, zones: any): { [string]: Vector3 }
	local out = {}
	for _, s in cfg.sites do
		local c = zones[s.zone].center
		out[s.id .. "Tank"] = Vector3.new(c[1] + s.tank.pos[1], 0, c[2] + s.tank.pos[2])
		out[s.id .. "Field"] = Vector3.new(c[1] + s.pos[1], 0, c[2] + s.pos[2])
	end
	return out
end

-- Config/Zombies entries, before Logic/Ecosystem fills in the rest
function S.creatures(cfg: any, data: { [string]: any })
	local st = cfg.stats
	for id, def in cfg.creatures do
		local e = table.clone(data[def.kin])
		e.nameKey, e.descKey = "zombie." .. id, "siege.d"
		e.tier, e.kin, e.art, e.abilities = "miniboss", def.kin, def.art, def.abilities
		e.hp, e.damage, e.speed, e.scale = st.hp, st.damage, def.speed, st.scale
		e.armor, e.attackRange, e.attackCd, e.sight = 0, 15, 2.2, 320
		e.xp, e.credits = st.xp, st.credits
		e.weight, e.minThreat, e.nightOnly, e.special, e.lootChance = 0, 99, false, "none", 1
		e.siege, e.signature = true, true
		data[id] = e
	end
end

function S.missions(cfg: any, into: { [string]: any })
	local m = cfg.mission
	for _, s in cfg.sites do
		local g = s.world - 1
		into[S.missionId(s.world)] = {
			nameKey = "siege.mission",
			descKey = "siege.mission.d",
			type = "investigate",
			level = s.level,
			credits = m.credits + m.creditsPerWorld * g,
			xp = m.xp + m.xpPerWorld * g,
			chapter = s.chapter,
			main = false,
			timeLimit = 0,
			objectives = {
				{ kind = "reach", poi = s.id .. "Tank" },
				{ kind = "mount", poi = s.id .. "Tank" },
				{ kind = "hunt", boss = s.mob, poi = s.id .. "Field" },
				{ kind = "kill", n = m.kills },
			},
		}
	end
end

-- how much of a hit goes through a giant's plates
function S.through(cfg: any, info: any): number
	local heavy = info
		and type(info.weapon) == "string"
		and string.sub(info.weapon, 1, 4) == "veh_"
		and info.explosive == true
	return if heavy or (info and (info.weapon == "self" or info.weapon == "admin")) then 1 else cfg.plate
end

return S
