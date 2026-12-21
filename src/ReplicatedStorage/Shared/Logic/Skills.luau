--!strict
-- Pure skill-tree rules shared by SkillService (authority) and the Barracks UI.
local S = {}

function S.owned(profile: any, nodeId: string): boolean
	return profile.skills.unlocked[nodeId] == true
end

-- ok, reason: "class" | "owned" | "order" | "points" | "unknown"
function S.canUnlock(profile: any, cfg: any, nodeId: string): (boolean, string?)
	local node = cfg.nodes[nodeId]
	if not node then
		return false, "unknown"
	end
	if node.class ~= profile.skills.class then
		return false, "class"
	end
	if profile.skills.unlocked[nodeId] then
		return false, "owned"
	end
	if
		node.tier > 1
		and not profile.skills.unlocked[node.class .. "." .. node.branch .. "." .. (node.tier - 1)]
	then
		return false, "order"
	end
	if profile.skills.points < node.cost then
		return false, "points"
	end
	return true, nil
end

-- Effective stat table for the player's current class: { [stat] = value } where mult stats are factors around 1.
function S.effects(profile: any, cfg: any): { [string]: number }
	local out: { [string]: number } = {}
	local cls = cfg.classes[profile.skills.class]
	if not cls then
		return out
	end
	for _, b in cls.branches do
		local tiers = 0
		for t = 1, cfg.tiers do
			if profile.skills.unlocked[profile.skills.class .. "." .. b.id .. "." .. t] then
				tiers = t
			end
		end
		if tiers > 0 then
			out[b.stat] = b.kind == "mult" and (1 + b.value * tiers) or (b.value * tiers)
		end
	end
	return out
end

-- Points spent on a class's nodes (for respec refunds).
function S.spent(profile: any, cfg: any): number
	local n = 0
	for id in profile.skills.unlocked do
		local node = cfg.nodes[id]
		if node then
			n += node.cost
		end
	end
	return n
end

return S
