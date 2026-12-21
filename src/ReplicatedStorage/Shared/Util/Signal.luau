--!strict
-- Minimal typed signal. Handlers run in pcall so one bad listener cannot break the rest.
export type Connection = { Disconnect: (self: Connection) -> (), Connected: boolean }
export type Signal = {
	Connect: (self: Signal, fn: (...any) -> ()) -> Connection,
	Once: (self: Signal, fn: (...any) -> ()) -> Connection,
	Fire: (self: Signal, ...any) -> (),
	Wait: (self: Signal) -> ...any,
	Destroy: (self: Signal) -> (),
}

local Signal = {}
Signal.__index = Signal

function Signal.new(): Signal
	return (setmetatable({ _handlers = {} :: { any } }, Signal) :: any) :: Signal
end

function Signal:Connect(fn)
	local handlers = (self :: any)._handlers
	local conn = { Connected = true }
	local entry = { fn = fn, conn = conn }
	table.insert(handlers, entry)
	function conn.Disconnect()
		conn.Connected = false
		local i = table.find(handlers, entry)
		if i then
			table.remove(handlers, i)
		end
	end
	return conn :: any
end

function Signal:Once(fn)
	local conn
	conn = self:Connect(function(...)
		conn:Disconnect()
		fn(...)
	end)
	return conn
end

-- Yields the calling thread until the next Fire and returns its arguments.
function Signal:Wait(): ...any
	local thread = coroutine.running()
	self:Once(function(...)
		task.spawn(thread, ...)
	end)
	return coroutine.yield()
end

function Signal:Fire(...)
	local snapshot = table.clone((self :: any)._handlers)
	for _, entry in snapshot do
		if entry.conn.Connected then
			local ok, err = pcall(entry.fn, ...)
			if not ok then
				warn("[Signal] handler error: " .. tostring(err))
			end
		end
	end
end

function Signal:Destroy()
	table.clear((self :: any)._handlers)
end

return Signal
