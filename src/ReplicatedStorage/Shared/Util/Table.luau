--!strict
local T = {}

function T.deepClone<V>(v: V): V
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v :: any do
		out[k] = T.deepClone(x)
	end
	return out :: any
end

function T.deepFreeze<V>(v: V): V
	if type(v) == "table" and not table.isfrozen(v :: any) then
		for _, x in v :: any do
			T.deepFreeze(x)
		end
		table.freeze(v :: any)
	end
	return v
end

-- Fill missing keys of `target` from `defaults` (recursively). Used for profile schema repair.
function T.reconcile(target: { [any]: any }, defaults: { [any]: any })
	for k, d in defaults do
		if target[k] == nil then
			target[k] = T.deepClone(d)
		elseif type(target[k]) == "table" and type(d) == "table" then
			T.reconcile(target[k], d)
		end
	end
end

function T.count(t: { [any]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

function T.keys(t: { [any]: any }): { any }
	local out = {}
	for k in t do
		table.insert(out, k)
	end
	return out
end

return T
