--!strict
-- Pure server/client-safe rules for the 20-world campaign. Server services remain authoritative when applying these rules.
local P = {}

export type WorldSave = {
	unlocked: { [number]: boolean }?,
	completed: { [number]: boolean }?,
}

function P.ensure(save: WorldSave?): WorldSave
	local s = save or {}
	s.unlocked = s.unlocked or {}
	s.completed = s.completed or {}
	s.unlocked[1] = true
	return s
end

function P.isUnlocked(save: WorldSave?, worldId: number): boolean
	local s = P.ensure(save)
	if worldId == 1 then
		return true
	end
	return s.unlocked ~= nil and s.unlocked[worldId] == true
end

function P.canComplete(save: WorldSave?, worldId: number): boolean
	local s = P.ensure(save)
	if not P.isUnlocked(s, worldId) then
		return false
	end
	return s.completed ~= nil and s.completed[worldId] ~= true
end

function P.complete(save: WorldSave?, worldId: number, maxWorlds: number): boolean
	local s = P.ensure(save)
	if worldId < 1 or worldId > maxWorlds or not P.canComplete(s, worldId) then
		return false
	end
	s.completed[worldId] = true
	if worldId < maxWorlds then
		s.unlocked[worldId + 1] = true
	end
	return true
end

return P
