--!strict
-- Tiny test harness. Specs are ModuleScripts named "*.spec" returning function(t).
local Test = {}

export type T = {
	test: (name: string, fn: () -> ()) -> (),
	eq: (a: any, b: any, msg: string?) -> (),
	ok: (cond: any, msg: string?) -> (),
	near: (a: number, b: number, eps: number?, msg: string?) -> (),
}

local function deepEq(a: any, b: any): boolean
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not deepEq(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

function Test.runModule(mod: (T) -> (), label: string): (number, number)
	local passed, failed = 0, 0
	local t: T = {
		test = function(name, fn)
			local ok, err = pcall(fn)
			if ok then
				passed += 1
			else
				failed += 1
				warn(string.format("  FAIL %s :: %s -> %s", label, name, tostring(err)))
			end
		end,
		eq = function(a, b, msg)
			if not deepEq(a, b) then
				error(string.format("%s (expected %s, got %s)", msg or "eq", tostring(b), tostring(a)), 2)
			end
		end,
		ok = function(cond, msg)
			if not cond then
				error(msg or "assertion failed", 2)
			end
		end,
		near = function(a, b, eps, msg)
			if math.abs(a - b) > (eps or 1e-6) then
				error(string.format("%s (%f !~ %f)", msg or "near", a, b), 2)
			end
		end,
	}
	mod(t)
	return passed, failed
end

function Test.runAll(container: Instance): (number, number)
	local passed, failed = 0, 0
	for _, inst in container:GetDescendants() do
		if inst:IsA("ModuleScript") and string.sub(inst.Name, -5) == ".spec" then
			local ok, mod = pcall(require, inst)
			if ok and type(mod) == "function" then
				local p, f = Test.runModule(mod :: any, inst.Name)
				passed += p
				failed += f
			else
				failed += 1
				warn("  FAIL could not load " .. inst.Name .. ": " .. tostring(mod))
			end
		end
	end
	return passed, failed
end

return Test
