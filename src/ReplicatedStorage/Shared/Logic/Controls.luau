--!strict
-- Pure key-binding logic (no Instances): merge player overrides over Config.Controls defaults, detect conflicts,
-- validate a proposed rebind. Keys are Enum.KeyCode / Enum.UserInputType *names* so this stays testable anywhere.
local Controls = {}

-- keys the player may never bind: Roblox core menu/chat/console, and Space (jump, owned by the character controller).
-- Phase E15b: W A S D are no longer reserved: walking uses the MoveForward/Back/Left/Right actions.
Controls.MOVE = { "MoveForward", "MoveBack", "MoveLeft", "MoveRight" }
Controls.RESERVED = {
	Escape = true,
	Slash = true,
	F9 = true,
	Space = true,
	Unknown = true,
}

export type Map = { [string]: string }

-- action -> keyboard key name; overrides (from settings "key_<Action>") only apply to rebindable actions
function Controls.resolve(actions: { [string]: any }, overrides: { [string]: any }?): Map
	local out: Map = {}
	for action, def in actions do
		local key = def.key
		local o = overrides and overrides["key_" .. action]
		if def.rebind ~= false and type(o) == "string" and o ~= "" and not Controls.RESERVED[o] then
			key = o
		end
		out[action] = key
	end
	return out
end

-- every pair of actions sharing a key, as { key, a, b } sorted for stable output
function Controls.conflicts(map: Map): { { key: string, a: string, b: string } }
	local byKey: { [string]: { string } } = {}
	for action, key in map do
		byKey[key] = byKey[key] or {}
		table.insert(byKey[key], action)
	end
	local out = {}
	for key, list in byKey do
		table.sort(list)
		for i = 1, #list - 1 do
			for j = i + 1, #list do
				table.insert(out, { key = key, a = list[i], b = list[j] })
			end
		end
	end
	table.sort(out, function(x, y)
		return x.key .. x.a < y.key .. y.a
	end)
	return out
end

-- can `action` take `key`? Returns ok, reason ("fixed" | "reserved" | "conflict"), conflicting action.
function Controls.check(
	actions: { [string]: any },
	map: Map,
	action: string,
	key: string
): (boolean, string?, string?)
	local def = actions[action]
	if not def or def.rebind == false then
		return false, "fixed", nil
	end
	if Controls.RESERVED[key] then
		return false, "reserved", nil
	end
	for other, k in map do
		if other ~= action and k == key then
			return false, "conflict", other
		end
	end
	return true, nil, nil
end

-- swap: give `action` the key and hand its old key to the action that had it (no binding is ever lost)
function Controls.swap(map: Map, action: string, key: string): (Map, string?)
	local out = table.clone(map)
	local old = out[action]
	local displaced: string? = nil
	for other, k in out do
		if other ~= action and k == key then
			out[other] = old
			displaced = other
		end
	end
	out[action] = key
	return out, displaced
end

-- Phase E15b: apply a keyboard layout preset (action -> key) over a map; returns the new map and the changed actions
function Controls.applyLayout(map: Map, layout: { [string]: string }): (Map, { string })
	local out = table.clone(map)
	local changed = {}
	for action, key in layout do
		if out[action] ~= nil and out[action] ~= key then
			out[action] = key
			table.insert(changed, action)
		end
	end
	table.sort(changed)
	return out, changed
end

-- which preset the map matches ("qwerty" / "azerty"), or nil for a custom set of keys
function Controls.layoutOf(map: Map, layouts: { [string]: { [string]: string } }): string?
	for name, layout in layouts do
		local all = true
		for action, key in layout do
			if map[action] ~= key then
				all = false
				break
			end
		end
		if all then
			return name
		end
	end
	return nil
end

return Controls
