--!strict
-- Cleanup container (Janitor/Trove style). Add anything cleanable; Clean() releases all in reverse order.
local Trove = {}
Trove.__index = Trove

export type Trove = {
	Add: <T>(self: Trove, obj: T) -> T,
	Connect: (self: Trove, signal: RBXScriptSignal, fn: (...any) -> ()) -> RBXScriptConnection,
	Clean: (self: Trove) -> (),
	Destroy: (self: Trove) -> (),
}

function Trove.new(): Trove
	return (setmetatable({ _items = {} :: { any } }, Trove) :: any) :: Trove
end

local function release(item: any)
	local t = typeof(item)
	if t == "function" then
		item()
	elseif t == "RBXScriptConnection" then
		item:Disconnect()
	elseif t == "Instance" then
		item:Destroy()
	elseif t == "thread" then
		pcall(task.cancel, item)
	elseif t == "table" then
		if type(item.Destroy) == "function" then
			item:Destroy()
		elseif type(item.Disconnect) == "function" then
			item:Disconnect()
		end
	end
end

function Trove:Add(obj)
	table.insert((self :: any)._items, obj)
	return obj
end

function Trove:Connect(signal, fn)
	return self:Add(signal:Connect(fn))
end

function Trove:Clean()
	local items = (self :: any)._items
	for i = #items, 1, -1 do
		local item = items[i]
		items[i] = nil
		local ok, err = pcall(release, item)
		if not ok then
			warn("[Trove] cleanup error: " .. tostring(err))
		end
	end
end

Trove.Destroy = Trove.Clean

return Trove
