--!strict
-- Phase E62: what the mission card says. Pure: a mission's list of steps, which advice fits the moment, and the points
-- of the arrow trail along a way.
local L = {}

export type Step = {
	key: string,
	state: string,
	n: number,
	poi: string?,
	boss: string?,
	npc: string?,
	id: string?,
}

-- name of the text family of one objective ("step.<x>" the order, "how.<x>" how to do it)
function L.topic(kind: string, id: string?): string
	if kind == "puzzle" then
		return "puzzle_" .. tostring(id)
	elseif kind == "interact" and type(id) == "string" and string.sub(id, 1, 7) == "Descend" then
		return "descend"
	end
	return kind
end

-- the whole chain, each step marked done / now / next
function L.steps(objectives: { any }, index: number): { Step }
	local out: { Step } = {}
	for i, o in objectives do
		table.insert(out, {
			key = L.topic(o.kind, o.id),
			state = if i < index then "done" elseif i == index then "now" else "next",
			n = o.n or 1,
			poi = o.to or o.poi,
			boss = o.boss,
			npc = o.npc,
			id = o.id,
		})
	end
	return out
end

-- which lines of a long chain fit on the card: always the current one, first what comes, then what is done
function L.window(total: number, index: number, lines: number): (number, number)
	if total <= lines then
		return 1, total
	end
	local from = math.clamp(index - 1, 1, total - lines + 1)
	return from, from + lines - 1
end

-- the advice that fits: { meters (nil = no place), driving, below = the way leads underground first, idle = seconds
-- without progress }
function L.advice(
	cfg: any,
	topic: string,
	s: { meters: number?, driving: boolean, below: boolean, idle: number }
): string
	local m = s.meters
	if m and m > cfg.here then
		if s.below then
			return "how.below"
		elseif s.driving then
			return "how.driving"
		elseif m > cfg.far then
			return "how.far"
		elseif topic ~= "kill" and topic ~= "escort" and topic ~= "convoy" then
			return "how.walk"
		end
	end
	if s.idle >= cfg.stuck then
		return "stuck." .. topic
	end
	return "how." .. topic
end

-- points every `spacing` studs along a polyline, the first one `start` studs from its beginning
function L.along(
	way: { Vector3 },
	start: number,
	spacing: number,
	count: number
): { { at: Vector3, dir: Vector3 } }
	local out = {}
	local want, gone = start, 0
	for i = 2, #way do
		local a, b = way[i - 1], way[i]
		local long = (b - a).Magnitude
		if long > 1e-3 then
			while #out < count and want <= gone + long do
				table.insert(out, { at = a:Lerp(b, (want - gone) / long), dir = (b - a) / long })
				want += spacing
			end
			gone += long
		end
		if #out >= count then
			break
		end
	end
	return out
end

return L
