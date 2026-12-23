--!strict
-- Service/Controller lifecycle: dependency-ordered Init, then Start. Pure logic, testable.
local Lifecycle = {}

export type Module = {
	Name: string?,
	Deps: { string }?,
	Init: ((self: any, all: { [string]: any }) -> ())?,
	Start: ((self: any) -> ())?,
	Destroy: ((self: any) -> ())?,
}

-- Returns names in dependency order, or nil + error message on missing dep / cycle.
function Lifecycle.order(mods: { [string]: Module }): ({ string }?, string?)
	local order, state = {}, {}
	local function visit(name: string, path: string): string?
		local s = state[name]
		if s == "done" then
			return nil
		end
		if s == "visiting" then
			return "dependency cycle: " .. path .. " -> " .. name
		end
		state[name] = "visiting"
		local m = mods[name]
		for _, dep in m.Deps or {} do
			if not mods[dep] then
				return string.format("%s depends on missing module %s", name, dep)
			end
			local err = visit(dep, path .. " -> " .. name)
			if err then
				return err
			end
		end
		state[name] = "done"
		table.insert(order, name)
		return nil
	end
	local names = {}
	for name in mods do
		table.insert(names, name)
	end
	table.sort(names) -- deterministic
	for _, name in names do
		local err = visit(name, name)
		if err then
			return nil, err
		end
	end
	return order, nil
end

-- E46 fix: boot ran Init + every Start in one resumption; on a slow server (cold Studio, 300 ms frames) that passed
-- Roblox's script timeout and killed the boot thread, so the services after it never started (23 of 71 one time).
-- The loops now yield one frame whenever they have run this long without a pause (a fast boot never pauses).
local YIELD_AFTER = 0.5 -- seconds of work before a one-frame pause
local lastPause = os.clock()
local function breathe()
	if os.clock() - lastPause > YIELD_AFTER then
		task.wait()
		lastPause = os.clock()
	end
end

function Lifecycle.run(mods: { [string]: Module }, log: { info: any, error: any }?): ({ string }?, string?)
	local order, err = Lifecycle.order(mods)
	if not order then
		return nil, err
	end
	for _, name in order do
		breathe()
		local m = mods[name]
		if m.Init then
			local ok, e = pcall(m.Init, m, mods)
			if not ok and log then
				log:error("Init failed for %s: %s", name, tostring(e))
			end
		end
	end
	for _, name in order do
		breathe()
		local m = mods[name]
		if m.Start then
			task.spawn(function()
				local ok, e = pcall(m.Start, m)
				if not ok and log then
					log:error("Start failed for %s: %s", name, tostring(e))
				end
			end)
		end
		if log then
			log:info("started %s", name)
		end
	end
	return order, nil
end

function Lifecycle.destroy(mods: { [string]: Module }, order: { string })
	for i = #order, 1, -1 do
		local m = mods[order[i]]
		if m.Destroy then
			pcall(m.Destroy, m)
		end
	end
end

return Lifecycle
