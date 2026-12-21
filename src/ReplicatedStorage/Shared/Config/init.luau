--!strict
-- Config registry. Every balance number lives in a child module. Config.get("Weapons") returns the frozen table.
-- Each child module returns { data = ..., schema = ... }. validateAll() is run at server boot and in tests.
local Schema = require(script.Parent.Util.Schema)
local Table = require(script.Parent.Util.Table)

local Config = {}
local cache: { [string]: any } = {}

function Config.names(): { string }
	local out = {}
	for _, child in script:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(out, child.Name)
		end
	end
	table.sort(out)
	return out
end

function Config.get(name: string): any
	local c = cache[name]
	if c then
		return c
	end
	local mod = script:FindFirstChild(name)
	assert(mod, "unknown config " .. name)
	local def = require(mod :: ModuleScript) :: any
	cache[name] = Table.deepFreeze(def.data)
	return cache[name]
end

function Config.validateAll(): { string }
	local errors: { string } = {}
	for _, name in Config.names() do
		local def = require(script:FindFirstChild(name) :: ModuleScript) :: any
		if def.schema then
			for _, e in Schema.validate(def.data, def.schema, name) do
				table.insert(errors, e)
			end
		end
		if def.validate then
			for _, e in def.validate(def.data) do
				table.insert(errors, name .. ": " .. e)
			end
		end
	end
	return errors
end

return Config
