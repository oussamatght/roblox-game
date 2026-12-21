--!strict
-- Leveled logger. One instance per module: local log = Logger.new("DataService")
local Logger = {}

export type Level = number
export type Log = {
	debug: (self: Log, msg: string, ...any) -> (),
	info: (self: Log, msg: string, ...any) -> (),
	warn: (self: Log, msg: string, ...any) -> (),
	error: (self: Log, msg: string, ...any) -> (),
}

Logger.Level = { Debug = 1, Info = 2, Warn = 3, Error = 4 }
local minLevel: number = Logger.Level.Info

function Logger.setLevel(level: number)
	minLevel = level
end

local function fmt(tag: string, msg: string, ...: any): string
	local ok, text = pcall(string.format, msg, ...)
	return string.format("[%s] %s", tag, ok and text or msg)
end

function Logger.new(tag: string): Log
	local self = {}
	function self.debug(_: any, msg: string, ...: any)
		if minLevel <= Logger.Level.Debug then
			print(fmt(tag, msg, ...))
		end
	end
	function self.info(_: any, msg: string, ...: any)
		if minLevel <= Logger.Level.Info then
			print(fmt(tag, msg, ...))
		end
	end
	function self.warn(_: any, msg: string, ...: any)
		if minLevel <= Logger.Level.Warn then
			warn(fmt(tag, msg, ...))
		end
	end
	function self.error(_: any, msg: string, ...: any)
		warn("ERROR " .. fmt(tag, msg, ...))
	end
	return (self :: any) :: Log
end

return Logger
