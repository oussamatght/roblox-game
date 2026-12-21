--!strict
-- Generic instance pool: Get() reuses released objects, Release() parks them. Avoids per-shot allocations.
local Pool = {}
Pool.__index = Pool

export type Pool<T> = { Get: (self: Pool<T>) -> T, Release: (self: Pool<T>, obj: T) -> () }

function Pool.new<T>(create: () -> T, reset: ((T) -> ())?, max: number?): Pool<T>
	return (
		setmetatable(
			{ _free = {} :: { any }, _create = create, _reset = reset, _max = max or 64 },
			Pool
		) :: any
	) :: Pool<T>
end

function Pool:Get()
	local s = self :: any
	local n = #s._free
	if n > 0 then
		local o = s._free[n]
		s._free[n] = nil
		return o
	end
	return s._create()
end

function Pool:Release(obj)
	local s = self :: any
	if s._reset then
		s._reset(obj)
	end
	if #s._free >= s._max then
		if typeof(obj) == "Instance" then
			obj:Destroy()
		end
		return
	end
	table.insert(s._free, obj)
end

return Pool
