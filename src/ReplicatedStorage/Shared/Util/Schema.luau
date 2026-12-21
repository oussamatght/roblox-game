--!strict
-- Tiny schema checker for Config validation.
-- schema leaf: "number" | "string" | "boolean" | "table" | "any" | "number?" (optional) ...
-- schema table: { field = leaf-or-table }.  Special: {_each = schema} validates every value of a map.
local Schema = {}

function Schema.check(value: any, schema: any, path: string, errors: { string })
	if type(schema) == "string" then
		local optional = string.sub(schema, -1) == "?"
		local want = optional and string.sub(schema, 1, -2) or schema
		if value == nil then
			if not optional then
				table.insert(errors, path .. ": missing")
			end
		elseif want ~= "any" and type(value) ~= want then
			table.insert(errors, string.format("%s: expected %s got %s", path, want, type(value)))
		end
		return
	end
	if type(value) ~= "table" then
		table.insert(errors, path .. ": expected table")
		return
	end
	if schema._each then
		for k, v in value do
			Schema.check(v, schema._each, path .. "." .. tostring(k), errors)
		end
		return
	end
	for field, sub in schema do
		Schema.check(value[field], sub, path .. "." .. field, errors)
	end
end

function Schema.validate(value: any, schema: any, name: string): { string }
	local errors = {}
	Schema.check(value, schema, name, errors)
	return errors
end

return Schema
