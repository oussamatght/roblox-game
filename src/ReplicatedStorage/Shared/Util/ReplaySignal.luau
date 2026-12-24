--!strict
-- A Signal for things that happen once per key (a player becoming ready): a listener that connects later is called for
-- every key that already happened. Phase E54: the world takes longer to build than a player needs to join, so services
-- that started after the first player was ready never heard of them (no intro film, no skills, no leaderboard stats).
local Signal = require(script.Parent.Signal)

export type ReplaySignal = {
	Connect: (self: ReplaySignal, fn: (...any) -> ()) -> Signal.Connection,
	Fire: (self: ReplaySignal, key: any, ...any) -> boolean,
	Forget: (self: ReplaySignal, key: any) -> (),
}

local ReplaySignal = {}
ReplaySignal.__index = ReplaySignal

function ReplaySignal.new(): ReplaySignal
	return (
		setmetatable({ _signal = Signal.new(), _order = {}, _args = {} }, ReplaySignal) :: any
	) :: ReplaySignal
end

function ReplaySignal:Connect(fn)
	local s = self :: any
	local conn = s._signal:Connect(fn)
	for _, key in table.clone(s._order) do
		local args = s._args[key]
		-- after the listener's own start code, and only while the key is still there
		task.defer(function()
			if conn.Connected and s._args[key] == args then
				fn(key, table.unpack(args, 1, args.n))
			end
		end)
	end
	return conn
end

-- false when this key already happened (listeners hear of it once)
function ReplaySignal:Fire(key: any, ...: any): boolean
	local s = self :: any
	if s._args[key] then
		return false
	end
	s._args[key] = table.pack(...)
	table.insert(s._order, key)
	s._signal:Fire(key, ...)
	return true
end

function ReplaySignal:Forget(key: any)
	local s = self :: any
	s._args[key] = nil
	local i = table.find(s._order, key)
	if i then
		table.remove(s._order, i)
	end
end

return ReplaySignal
