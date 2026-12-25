--!strict
-- Phase E69: pure rules of Config/Thrills: when a parachute opens, what a landing pays, the way of a zip line, the gates
-- of a race and its medals. Used by server and client, so both see the same gates.
local Frontiers = require(script.Parent.Frontiers)
local T = {}

T.MEDALS = { "gold", "silver", "bronze", "done" }

function T.opens(c: any, height: number, fall: number): boolean
	return height >= c.minHeight and fall >= c.minFall
end

-- the ring of the target a landing at `distance` from its middle hits, or nil
function T.ring(c: any, distance: number): number?
	for i, r in c.rings do
		if distance <= r.r then
			return i
		end
	end
	return nil
end

-- both ends of the body's way on a zip line, in the land's own frame (ground = 0)
function T.zipEnds(c: any): (Vector3, Vector3)
	return Vector3.new(c.tower[1], c.height + c.line - c.hang, c.tower[2]),
		Vector3.new(c.finish[1], c.line - c.hang, c.finish[2])
end

-- studs travelled after `t` seconds
function T.zipWay(c: any, t: number): number
	if t <= 0 then
		return 0
	elseif t < c.start then
		return c.speed * t * t / (2 * c.start)
	end
	return c.speed * (t - c.start / 2)
end

function T.zipTime(c: any): number
	local a, b = T.zipEnds(c)
	return (b - a).Magnitude / c.speed + c.start / 2
end

function T.zipAt(c: any, t: number): Vector3
	local a, b = T.zipEnds(c)
	return a:Lerp(b, math.clamp(T.zipWay(c, t) / (b - a).Magnitude, 0, 1))
end

-- the gates of a land (local x, z), once around the giant; `blocked(x, z)` = extra places to keep out of
function T.gates(c: any, fr: any, village: number, blocked: ((number, number) -> boolean)?): { Vector2 }
	local out = {}
	local first = math.atan2(c.board[2], c.board[1])
	for i = 1, c.gates do
		local a = first + (i - 0.5) / c.gates * 2 * math.pi
		for _, r in c.ring do
			local x, z = math.cos(a) * r, math.sin(a) * r
			if Frontiers.free(fr, x, z, c.radius - 4, village) and not (blocked and blocked(x, z)) then
				table.insert(out, Vector2.new(x, z))
				break
			end
		end
	end
	return out
end

-- does a thing of size `margin` at (x, z) stand in one of the gates? (gates and point in the same frame)
function T.inGate(c: any, gates: { Vector2 }, x: number, z: number, margin: number): boolean
	local reach = c.radius + margin
	for _, g in gates do
		if (g.X - x) ^ 2 + (g.Y - z) ^ 2 < reach * reach then
			return true
		end
	end
	return false
end

-- studs from the first gate to the last
function T.length(gates: { Vector2 }): number
	local n = 0
	for i = 2, #gates do
		n += (gates[i] - gates[i - 1]).Magnitude
	end
	return n
end

-- does the way from a to b (one step of a runner) pass the gate?
function T.passes(gate: Vector2, a: Vector2, b: Vector2, radius: number): boolean
	local ab = b - a
	local k = if ab.Magnitude < 1e-3 then 0 else math.clamp((gate - a):Dot(ab) / ab:Dot(ab), 0, 1)
	return (a + ab * k - gate).Magnitude <= radius
end

function T.medal(c: any, length: number, seconds: number, wheels: boolean): string
	local pace = length / math.max(seconds, 0.1)
	local need = if wheels then c.wheels else c.foot
	return if pace >= need.gold
		then "gold"
		elseif pace >= need.silver then "silver"
		elseif pace >= need.bronze then "bronze"
		else "done"
end

-- seconds that are enough for a medal
function T.limit(c: any, length: number, medal: string, wheels: boolean): number
	return length / (if wheels then c.wheels else c.foot)[medal]
end

-- credits for a medal; `best` = the best medal this player already has here
function T.pay(c: any, world: number, medal: string, best: string?): number
	local full = c.pay[medal] + c.perWorld * (world - 1)
	local better = best == nil or (table.find(T.MEDALS, medal) :: number) < (table.find(T.MEDALS, best) or 9)
	return math.floor(full * (if better then 1 else c.again))
end

return T
