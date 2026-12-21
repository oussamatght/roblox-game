--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Defs = require(script.Parent.Defs)

local Net = {}
local folder: Folder? = nil

local function get(name: string): Instance
	assert(Defs[name], "unknown remote " .. name)
	if not folder then
		folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
	end
	return (folder :: Folder):WaitForChild(name)
end

function Net.fire(name: string, ...: any)
	(get(name) :: RemoteEvent):FireServer(...)
end

function Net.invoke(name: string, ...: any): any
	return (get(name) :: RemoteFunction):InvokeServer(...)
end

function Net.on(name: string, handler: (...any) -> ()): RBXScriptConnection
	return (get(name) :: RemoteEvent).OnClientEvent:Connect(handler)
end

return Net
