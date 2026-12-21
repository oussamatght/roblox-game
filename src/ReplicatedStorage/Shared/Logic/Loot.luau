--!strict
-- Weighted loot rolls. Pure: takes an RNG function returning [0,1).
local L = {}

function L.pick(entries: { any }, r: number): any?
	local total = 0
	for _, e in entries do
		total += e.weight
	end
	if total <= 0 then
		return nil
	end
	local x = r * total
	for _, e in entries do
		x -= e.weight
		if x <= 0 then
			return e
		end
	end
	return entries[#entries]
end

-- Rolls `count` entries from base+zone tables. Returns list of { kind, id, amount }.
function L.roll(base: { any }, zone: { any }?, count: number, rng: () -> number): { any }
	local merged = table.clone(base)
	for _, e in zone or {} do
		table.insert(merged, e)
	end
	local out = {}
	for _ = 1, count do
		local e = L.pick(merged, rng())
		if e then
			local amount = e.min + math.floor(rng() * (e.max - e.min + 1))
			table.insert(out, { kind = e.kind, id = e.id, amount = math.min(amount, e.max) })
		end
	end
	return out
end

return L
