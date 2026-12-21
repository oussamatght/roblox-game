--!strict
-- 20-world campaign catalog, built from Config/Ecosystems (Phase E20). status = "built": the world has an open region on
-- the map; "trial": it is played in the Proving Ground arena only (no open map yet; see docs/KNOWN_ISSUES.md).
-- Phase E29: only worlds 1..Campaign.finalWorld are listed; the final world's boss is Campaign.finalBoss.
local eco = require(script.Parent.Ecosystems).data
local camp = require(script.Parent.Campaign).data

local worlds = {}
for _, w in eco.worlds do
	if w.id <= camp.finalWorld then
		table.insert(worlds, {
			id = w.id,
			nameKey = w.nameKey,
			envKey = w.envKey,
			zone = w.zone,
			status = if w.zone then "built" else "trial",
			bossId = if w.id == camp.finalWorld then camp.finalBoss else w.boss,
		})
	end
end

local function validate(data: { worlds: { [number]: any } }): { string }
	local errs = {}
	if #data.worlds ~= camp.finalWorld then
		table.insert(errs, "WorldProgression: expected exactly " .. camp.finalWorld .. " worlds")
	end
	for i, world in data.worlds do
		if world.id ~= i then
			table.insert(errs, "WorldProgression: world " .. i .. " has mismatched id")
		end
	end
	return errs
end

return {
	schema = { worlds = "table" },
	validate = validate,
	data = { worlds = worlds },
}
