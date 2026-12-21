--!strict
-- Ring buffer of timestamped positions for lag compensation. positionAt interpolates and clamps to the window.
local History = {}
History.__index = History

export type History = {
	push: (self: History, t: number, pos: Vector3) -> (),
	positionAt: (self: History, t: number) -> Vector3?,
}

function History.new(windowSeconds: number, maxSamples: number?): History
	return (
		setmetatable({ _w = windowSeconds, _t = {}, _p = {}, _max = maxSamples or 64 }, History) :: any
	) :: History
end

function History:push(t: number, pos: Vector3)
	local s = self :: any
	table.insert(s._t, t)
	table.insert(s._p, pos)
	while #s._t > s._max or (#s._t > 1 and t - s._t[1] > s._w + 0.5) do
		table.remove(s._t, 1)
		table.remove(s._p, 1)
	end
end

function History:positionAt(t: number): Vector3?
	local s = self :: any
	local n = #s._t
	if n == 0 then
		return nil
	end
	if t >= s._t[n] then
		return s._p[n]
	end
	if t <= s._t[1] then
		return s._p[1]
	end
	for i = n - 1, 1, -1 do
		if s._t[i] <= t then
			local a, b = s._t[i], s._t[i + 1]
			local k = (t - a) / math.max(b - a, 1e-6)
			return s._p[i]:Lerp(s._p[i + 1], k)
		end
	end
	return s._p[1]
end

return History
