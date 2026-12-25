--!strict
-- Phase H2: the rules of a story chapter (Config/Chapters). Pure. The state is one plain table inside the save:
--   { flags = { [flag] = true }, docs = { [id] = true }, loot = { [mark] = true }, dead = { [mark] = true },
--     choice = "", safe = false, time = seconds, runs = finished how often }
local L = {}

export type State = {
	flags: { [string]: boolean },
	docs: { [string]: boolean },
	loot: { [string]: boolean },
	dead: { [string]: boolean },
	choice: string,
	safe: boolean,
	time: number,
	runs: number,
}

function L.new(): State
	return { flags = {}, docs = {}, loot = {}, dead = {}, choice = "", safe = false, time = 0, runs = 0 }
end

-- a state read from a save: anything missing or broken is replaced
function L.read(raw: any): State
	local s = L.new()
	if type(raw) ~= "table" then
		return s
	end
	for _, k in { "flags", "docs", "loot", "dead" } do
		if type(raw[k]) == "table" then
			for id, on in raw[k] do
				if type(id) == "string" and on == true then
					(s :: any)[k][id] = true
				end
			end
		end
	end
	s.choice = if type(raw.choice) == "string" then raw.choice else ""
	s.safe = raw.safe == true
	s.time = if type(raw.time) == "number" and raw.time >= 0 then raw.time else 0
	s.runs = if type(raw.runs) == "number" and raw.runs >= 0 then math.floor(raw.runs) else 0
	return s
end

function L.byId(cfg: any, id: any): any?
	for _, c in cfg.list do
		if c.id == id then
			return c
		end
	end
	return nil
end

-- the first goal not reached yet, and its place in the list; nil = finished
function L.goal(def: any, s: State): (any?, number)
	for i, g in def.goals do
		if not s.flags[g.flag] then
			return g, i
		end
	end
	return nil, #def.goals + 1
end

function L.progress(def: any, s: State): number
	local _, i = L.goal(def, s)
	return (i - 1) / #def.goals
end

function L.done(def: any, s: State): boolean
	return L.goal(def, s) == nil
end

-- why a thing cannot be used now ("have" = already taken, "need" = something is missing), nil = it can
function L.blocked(use: any, s: State): (string?, string?)
	if s.flags[use.gives] then
		return "have", nil
	end
	for _, f in use.needs do
		if not s.flags[f] then
			return "need", f
		end
	end
	return nil, nil
end

-- may this door be opened by hand? returns the reason when not ("sealed" or the missing flag)
function L.door(def: any, needs: string?, s: State): (boolean, string?)
	if not needs or needs == "" then
		return true, nil
	end
	local flag = def.doors[needs]
	if not flag or flag == "" then
		return false, "sealed"
	end
	if s.flags[flag] then
		return true, nil
	end
	return false, needs
end

-- which sentence explains a door that stays shut
function L.doorHint(why: string?, s: State): string
	if why == "keycard" then
		if not s.flags.keycard then
			return "keycard"
		end
		return if s.flags.power then "lockdown" else "nopower"
	end
	return why or "sealed"
end

function L.code(def: any, typed: any): boolean
	return type(typed) == "string" and typed == def.code
end

-- which infected stand in the level for this state: arrived with their flag, not killed before
function L.foes(def: any, s: State): { any }
	local out = {}
	for _, f in def.foes do
		if (f.from == "" or s.flags[f.from]) and not s.dead[f.at] then
			table.insert(out, f)
		end
	end
	return out
end

-- share of a hit that reaches the boss: his shield covers the front
function L.shield(b: any, facing: Vector3, toShooter: Vector3, stunned: boolean): number
	if stunned then
		return b.stunned
	end
	local a, c = Vector3.new(facing.X, 0, facing.Z), Vector3.new(toShooter.X, 0, toShooter.Z)
	if a.Magnitude < 0.01 or c.Magnitude < 0.01 then
		return 1
	end
	return if a.Unit:Dot(c.Unit) >= b.front then b.shield else 1
end

-- tuning wheels: one step further; the wheels are right when each shows its number
function L.turn(k: any, now: number?): number
	return ((now or 0) + 1) % k.steps
end

function L.tuned(k: any, shown: { number }): boolean
	for i, want in k.answer do
		if (shown[i] or 0) ~= want then
			return false
		end
	end
	return true
end

-- the horn the boss sings through next: a ready one, not the same again when there is a choice. roll = 0..1
function L.horn(
	ids: { string },
	readyAt: { [string]: number },
	last: string?,
	now: number,
	roll: number
): string?
	local ready = {}
	for _, id in ids do
		if now >= (readyAt[id] or 0) then
			table.insert(ready, id)
		end
	end
	if #ready > 1 and last then
		local i = table.find(ready, last)
		if i then
			table.remove(ready, i)
		end
	end
	return ready[math.clamp(math.floor(roll * #ready) + 1, 1, math.max(1, #ready))]
end

-- a new run through a finished chapter: the documents and the count stay, the rest starts again
function L.again(s: State)
	s.flags, s.loot, s.dead = {}, {}, {}
	s.choice, s.safe = "", false
end

return L
