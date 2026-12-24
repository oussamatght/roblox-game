--!strict
-- Mission state machine. Objectives run in order. Pure: feed it events, read progress. Used by MissionService and tests.
local M = {}

export type Objective = {
	kind: string,
	n: number?,
	zombie: string?,
	poi: string?,
	id: string?,
	seconds: number?,
	boss: string?,
	zone: string?,
}
export type State = {
	id: string,
	index: number,
	count: number,
	timer: number,
	status: string,
	reason: string?,
	objectives: { Objective },
}

function M.new(id: string, objectives: { Objective }): State
	return { id = id, index = 1, count = 0, timer = 0, status = "active", objectives = objectives }
end

function M.current(s: State): Objective?
	return s.objectives[s.index]
end

local function advance(s: State)
	s.index += 1
	s.count, s.timer = 0, 0
	if s.index > #s.objectives then
		s.status = "complete"
	end
end

-- Events: {kind="escorted"} (escort NPC reached its destination) {kind="destroy"} {kind="arrive"} (convoy reached its destination) {kind="kill", zombie=, zone=} {kind="reach", poi=} {kind="interact", id=} {kind="collect", id=}
--         {kind="tick", dt=, inside=bool} {kind="boss", id=} {kind="deliver"} {kind="puzzle", id=} (solved facility puzzle)
-- Returns true if the objective just advanced (or the mission completed).
function M.event(s: State, e: any): boolean
	if s.status ~= "active" then
		return false
	end
	local o = s.objectives[s.index]
	if not o then
		return false
	end
	-- instant objectives: one matching event completes them
	local instant = (o.kind == "reach" and e.kind == "reach" and e.poi == o.poi)
		or ((o.kind == "interact" or o.kind == "puzzle") and e.kind == o.kind and e.id == o.id)
		or (o.kind == "convoy" and e.kind == "arrive")
		or (o.kind == "escort" and e.kind == "escorted")
		or (o.kind == "boss" and e.kind == "boss" and e.id == o.boss)
		or (o.kind == "deliver" and e.kind == "deliver")
		or (o.kind == "slay" and e.kind == "slay" and e.id == o.boss) -- E48 horror boss
		or (o.kind == "hunt" and e.kind == "hunt" and e.id == o.boss) -- E49 armoured giant
		or (o.kind == "mount" and e.kind == "mount") -- E49: somebody is in a tank
		-- E51 Config/Ruins: survivors join, a nest or a gang is wiped out
		or ((o.kind == "recruit" or o.kind == "purge" or o.kind == "rout") and e.kind == o.kind and e.id == o.poi)
		or (o.kind == "escape" and e.kind == "escape") -- E48: everyone left the place
	-- counted objectives: n matching events complete them
	local counted = (
		o.kind == "kill"
		and e.kind == "kill"
		and (not o.zombie or o.zombie == e.zombie)
		and (not o.zone or o.zone == e.zone)
	)
		or (o.kind == "collect" and e.kind == "collect" and (not o.id or o.id == e.id))
		or (
			(o.kind == "destroy" or o.kind == "rescue" or o.kind == "relics" or o.kind == "seals")
			and e.kind == o.kind
		)
	if instant then
		advance(s)
		return true
	elseif counted then
		s.count += 1
		if s.count >= (o.n or 1) then
			advance(s)
			return true
		end
	elseif (o.kind == "restore" or o.kind == "defend") and e.kind == "tick" then
		-- timed objectives only progress while the squad is inside the objective area
		if e.inside then
			s.timer += e.dt
			if s.timer >= (o.seconds or 30) then
				advance(s)
				return true
			end
		elseif o.kind == "restore" then
			s.timer = math.max(0, s.timer - e.dt * 0.5) -- generator slowly loses progress when abandoned
		end
	end
	return false
end

function M.fail(s: State, reason: string?)
	if s.status == "active" then
		s.status = "failed"
		s.reason = reason
	end
end

-- 0..1 progress of the current objective for HUD bars.
function M.fraction(s: State): number
	local o = s.objectives[s.index]
	if not o then
		return 1
	end
	if
		o.kind == "kill"
		or o.kind == "collect"
		or o.kind == "destroy"
		or o.kind == "rescue"
		or o.kind == "relics"
		or o.kind == "seals"
	then
		return math.clamp(s.count / (o.n or 1), 0, 1)
	elseif o.kind == "restore" or o.kind == "defend" then
		return math.clamp(s.timer / (o.seconds or 30), 0, 1)
	end
	return 0
end

return M
