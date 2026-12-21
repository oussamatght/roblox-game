--!strict
-- Phase E12 perf pass: names per-frame callbacks in the MicroProfiler ("Echo/<name>") so their cost shows per module
-- instead of one "Script_Bootstrap" block. debug.profilebegin/end are near-free when the profiler is off.
-- Callbacks wrapped here must not yield (RunService callbacks never should).
local Profile = {}

function Profile.wrap<A...>(name: string, fn: (A...) -> ()): (A...) -> ()
	local label = "Echo/" .. name
	return function(...: A...)
		debug.profilebegin(label)
		fn(...)
		debug.profileend()
	end
end

return Profile
