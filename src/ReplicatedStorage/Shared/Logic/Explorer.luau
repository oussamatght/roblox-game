--!strict
-- Phase E70: pure rules of the Explorer's Book. What was already done before the book existed (saved by the activities
-- themselves) counts as stamped.
local E = {}

-- stamps of one land from a profile's story table
function E.stamps(story: any, id: string): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local fr, tr, runs = story.frontiers or {}, story.treasures or {}, story.runs or {}
	for k, v in (story.stamps or {})[id] or {} do
		if v == true and k ~= "page" then
			out[k] = true
		end
	end
	if fr["seen:" .. id] then
		out.visit = true
	end
	if fr[id] then
		out.beacon = true
	end
	if (tr[id] or 0) > 0 then
		out.treasure = true
	end
	if runs[id] and runs[id].medal then
		out.race = true
	end
	return out
end

function E.count(cfg: any, stamps: { [string]: boolean }): number
	local n = 0
	for _, k in cfg.stamps do
		n += if stamps[k] then 1 else 0
	end
	return n
end

function E.pagePay(cfg: any, world: number): number
	return cfg.page.credits + cfg.page.perWorld * (world - 1)
end

return E
