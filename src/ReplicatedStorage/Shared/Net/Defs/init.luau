--!strict
-- Merges every domain def module under Defs/ into one table.
-- Def: { kind = "event" | "func", rate = calls/sec, burst = n, check = (...any) -> boolean }
export type Def = {
	kind: "event" | "func",
	rate: number,
	burst: number,
	check: ((...any) -> boolean)?,
	serverToClient: boolean?, -- true: server fires, client listens (no rate limit / no check)
}

local all: { [string]: Def } = {}
for _, child in script:GetChildren() do
	if child:IsA("ModuleScript") then
		for name, def in require(child) :: any do
			assert(all[name] == nil, "duplicate remote def: " .. name)
			all[name] = def
		end
	end
end
return all
