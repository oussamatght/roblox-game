--!strict
-- Phase E12 perf pass: names per-frame callbacks in the MicroProfiler ("Echo/<name>") so their cost shows per module
-- instead of one "Script_Bootstrap" block. debug.profilebegin/end are near-free when the profiler is off.
-- Callbacks wrapped here must not yield (RunService callbacks never should).
local Profile = {}

-- E38 perf pass: time spent per wrapped callback (seconds), summed until Profile.take() reads and clears it, so
-- the admin "perfsys" command can name the costliest systems without the MicroProfiler. os.clock is cheap.
local totals: { [string]: number } = {}

function Profile.wrap<A...>(name: string, fn: (A...) -> ()): (A...) -> ()
	local label = "Echo/" .. name
	return function(...: A...)
		debug.profilebegin(label)
		local t0 = os.clock()
		fn(...)
		totals[name] = (totals[name] or 0) + (os.clock() - t0)
		debug.profileend()
	end
end

function Profile.take(): { [string]: number }
	local out = totals
	totals = {}
	return out
end

return Profile
