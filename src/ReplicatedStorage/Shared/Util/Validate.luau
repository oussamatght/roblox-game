--!strict
-- Argument validators for remotes. All return boolean, never throw.
local V = {}

function V.number(x: any, min: number?, max: number?): boolean
	if type(x) ~= "number" or x ~= x or x == math.huge or x == -math.huge then
		return false
	end
	if min and x < min then
		return false
	end
	if max and x > max then
		return false
	end
	return true
end

function V.integer(x: any, min: number?, max: number?): boolean
	return V.number(x, min, max) and x == math.floor(x)
end

-- Phase E13: bounded forms so no remote takes an unbounded number (found by Hardening.spec's poison test).
-- Roblox user ids are positive integers well below 2^53.
function V.userId(x: any): boolean
	return V.integer(x, 1, 2 ^ 53)
end

-- Client clock readings (os.clock / workspace:GetServerTimeNow): non-negative, below the year 5000 in seconds.
function V.time(x: any): boolean
	return V.number(x, 0, 1e11)
end

function V.string(x: any, maxLen: number?): boolean
	return type(x) == "string" and #x <= (maxLen or 64)
end

-- Config ids: letters, digits, underscore. Prevents weird keys reaching lookups.
function V.id(x: any): boolean
	return type(x) == "string" and #x > 0 and #x <= 48 and string.match(x, "^[%w_]+$") ~= nil
end

function V.bool(x: any): boolean
	return type(x) == "boolean"
end

function V.vector3(x: any): boolean
	if typeof(x) ~= "Vector3" then
		return false
	end
	local v = x :: Vector3
	return V.number(v.X) and V.number(v.Y) and V.number(v.Z)
end

function V.unitVector(x: any): boolean
	return V.vector3(x) and math.abs((x :: Vector3).Magnitude - 1) < 0.05
end

function V.instance(x: any): boolean
	return typeof(x) == "Instance"
end

return V
