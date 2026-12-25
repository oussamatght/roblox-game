--!strict
-- Phase E8: pure mission rules (time limits, replay, rewards, squad wipe). Used by MissionService and tests.
local R = {}

-- Seconds allowed for a mission (0 = no limit). A mission's own timeLimit wins over its type default.
function R.timeLimit(def: any, rules: any): number
	if def.timeLimit ~= nil then
		return def.timeLimit
	end
	return rules.timeLimits[def.type] or 0
end

-- Can this mission start for a player? done = completed before, replayAt = os.time() when a replay opens.
-- Returns ok, reason ("owned" | "cooldown"), repeated.
function R.replay(def: any, done: boolean, replayAt: number?, now: number): (boolean, string?, boolean)
	if not done then
		return true, nil, false
	end
	if def.main then
		return false, "owned", true
	end
	if replayAt and now < replayAt then
		return false, "cooldown", true
	end
	return true, nil, true
end

-- Rewards for a completion. A repeated side mission pays the replay share and never unlocks anything again.
function R.rewards(def: any, rules: any, repeated: boolean): any
	if not repeated then
		return {
			credits = def.credits,
			xp = def.xp,
			tokens = def.tokens or 0,
			rep = def.rep or {},
			unlock = def.unlock,
		}
	end
	local r = rules.replay
	local rep = {}
	for faction, n in def.rep or {} do
		local v = math.floor(n * r.rep)
		if v > 0 then
			rep[faction] = v
		end
	end
	return {
		credits = math.floor(def.credits * r.credits),
		xp = math.floor(def.xp * r.xp),
		tokens = math.floor((def.tokens or 0) * r.tokens),
		rep = rep,
		unlock = nil,
	}
end

-- Every squad member is dead or downed (an empty squad does not count as wiped).
function R.wiped(members: { { dead: boolean, downed: boolean } }): boolean
	if #members == 0 then
		return false
	end
	for _, m in members do
		if not m.dead and not m.downed then
			return false
		end
	end
	return true
end

-- E41: the objective a run starts at: a saved checkpoint inside the mission, else the first one.
function R.resumeIndex(def: any, saved: any): number
	if type(saved) == "number" and saved >= 1 and saved <= #def.objectives and saved == math.floor(saved) then
		return saved
	end
	return 1
end

-- The failure conditions that apply to a mission, in a stable order, for the briefing screen.
function R.failConditions(def: any, rules: any): { string }
	local out = {}
	if rules.wipeFails then
		table.insert(out, "wipe")
	end
	if R.timeLimit(def, rules) > 0 then
		table.insert(out, "time")
	end
	for _, o in def.objectives do
		if o.kind == "convoy" and not table.find(out, "convoy") then
			table.insert(out, "convoy")
		elseif o.kind == "escort" and not table.find(out, "escort") then
			table.insert(out, "escort")
		end
	end
	return out
end

-- E66: the world a mission belongs to in Config/Campaign, or nil (Fort and hidden missions)
function R.worldOf(camp: any, id: string): number?
	for n, w in camp.worlds do
		if table.find(w.required, id) or table.find(w.side, id) then
			return n
		end
	end
	return nil
end

-- E66: the mission that must be done before `id`, or nil. With every world open, a world's first mission no longer
-- waits for the world before it; the order inside a world stays, so its story still makes sense.
function R.requirement(camp: any, missions: any, id: string): string?
	local need = missions[id].requires
	if not need or not camp.openWorlds then
		return need
	end
	local world = R.worldOf(camp, id)
	if world and R.worldOf(camp, need) ~= world then
		return nil
	end
	return need
end

-- E66: a mission's level is a lock in the old campaign and only advice in open worlds
function R.levelOk(camp: any, def: any, level: number): boolean
	return camp.openWorlds == true or level >= def.level
end

return R
