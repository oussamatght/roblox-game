--!strict
-- Typed, validated, rate-limited remote wrapper (server side).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Defs = require(script.Parent.Defs)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local Signal = require(script.Parent.Parent.Util.Signal)
local Logger = require(script.Parent.Parent.Util.Logger)

local log = Logger.new("Net")
local Net = {}

-- Fired as (player, remoteName, reason) for rate-limit hits and bad arguments. AntiExploitService listens.
Net.Violation = Signal.new()

local remotes: { [string]: Instance } = {}
local limiters: { [Player]: { [string]: any } } = {}
local started = false

function Net.init()
	if started then
		return
	end
	started = true
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for name, def in Defs do
		local r = Instance.new(def.kind == "event" and "RemoteEvent" or "RemoteFunction")
		r.Name = name
		r.Parent = folder
		remotes[name] = r
	end
	folder.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(function(p)
		limiters[p] = nil
	end)
end

local function admit(player: Player, name: string, ...: any): boolean
	local def = Defs[name]
	local byPlayer = limiters[player]
	if not byPlayer then
		byPlayer = {}
		limiters[player] = byPlayer
	end
	local lim = byPlayer[name]
	if not lim then
		lim = RateLimiter.new(def.rate, def.burst)
		byPlayer[name] = lim
	end
	if not lim:allow(os.clock()) then
		Net.Violation:Fire(player, name, "rate")
		return false
	end
	if def.check then
		local ok, valid = pcall(def.check, ...)
		if not ok or not valid then
			Net.Violation:Fire(player, name, "args")
			return false
		end
	end
	return true
end

-- Register a handler for a client->server remote. Handler receives (player, ...).
function Net.on(name: string, handler: (player: Player, ...any) -> any)
	local def = Defs[name]
	assert(def and not def.serverToClient, "Net.on: unknown or server->client remote " .. name)
	local r = remotes[name]
	local function guarded(player: Player, ...: any): ...any
		if not admit(player, name, ...) then
			return nil
		end
		-- every return value is passed through (handlers may answer `ok, reason`)
		local res = table.pack(pcall(handler, player, ...))
		if not res[1] then
			log:error("handler %s failed: %s", name, tostring(res[2]))
			return nil
		end
		return table.unpack(res, 2, res.n)
	end
	if def.kind == "event" then
		(r :: RemoteEvent).OnServerEvent:Connect(guarded)
	else
		(r :: RemoteFunction).OnServerInvoke = guarded
	end
end

function Net.fire(player: Player, name: string, ...: any)
	(remotes[name] :: RemoteEvent):FireClient(player, ...)
end

function Net.fireAll(name: string, ...: any)
	(remotes[name] :: RemoteEvent):FireAllClients(...)
end

return Net
