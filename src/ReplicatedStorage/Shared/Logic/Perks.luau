--!strict
-- Reads combined player modifiers: temporary buffs (meals/items) use the plain attribute, skills use "Skill_" + name.
-- Both sides read the same replicated attributes, so client prediction matches the server.
local P = {}

function P.mult(player: Player, name: string): number
	return ((player:GetAttribute(name) :: number?) or 1)
		* ((player:GetAttribute("Skill_" .. name) :: number?) or 1)
end

function P.add(player: Player, name: string): number
	return ((player:GetAttribute(name) :: number?) or 0)
		+ ((player:GetAttribute("Skill_" .. name) :: number?) or 0)
end

return P
