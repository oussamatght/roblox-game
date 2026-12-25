--!strict
-- Phase H3: rules of the save slots. Pure (Config/SaveSlots).
local Chapter = require(script.Parent.Chapter)
local S = {}

export type Preview = {
	slot: number,
	empty: boolean,
	level: number?,
	credits: number?,
	kills: number?,
	chapter: string?, -- the story chapter this save is in, or was last in
	step: number?,
	steps: number?,
	progress: number?, -- 0..1 of that chapter
	runs: number?,
	worlds: number?, -- lands opened
	time: number?, -- seconds played
	difficulty: string?,
	saved: number?, -- os.time() of the last save
}

function S.key(userId: number, slot: number): string
	return if slot <= 1 then "u_" .. userId else "u_" .. userId .. "_s" .. slot
end

function S.pointer(userId: number): string
	return "m_" .. userId
end

function S.valid(cfg: any, slot: any): boolean
	return type(slot) == "number" and slot % 1 == 0 and slot >= 1 and slot <= cfg.slots
end

-- a save from before the slots existed counts as used when anything was ever done in it
function S.used(data: any): boolean
	if type(data) ~= "table" then
		return false
	end
	if type(data.slot) == "table" and data.slot.created ~= nil then
		return data.slot.created == true
	end
	local story = type(data.story) == "table" and data.story or {}
	return (tonumber(data.level) or 1) > 1
		or (tonumber(data.xp) or 0) > 0
		or (type(story.seen) == "table" and next(story.seen) ~= nil)
end

function S.preview(chapters: any, slot: number, data: any): Preview
	if not S.used(data) then
		return { slot = slot, empty = true }
	end
	-- the last chapter that was begun: a finished one stays on the card until the next one is started
	local at, state = chapters.list[1], nil :: any
	for i, def in chapters.list do
		local st = Chapter.read(data.story and data.story.chapters and data.story.chapters[def.id])
		if i == 1 or next(st.flags) ~= nil then
			at, state = def, st
		end
	end
	local _, step = Chapter.goal(at, state)
	local worlds = 0
	for _ in data.story and data.story.worlds and data.story.worlds.unlocked or {} do
		worlds += 1
	end
	local meta = type(data.slot) == "table" and data.slot or {}
	return {
		slot = slot,
		empty = false,
		level = data.level or 1,
		credits = data.credits or 0,
		kills = data.stats and data.stats.kills or 0,
		chapter = at.id,
		step = math.min(step, #at.goals),
		steps = #at.goals,
		progress = Chapter.progress(at, state),
		runs = state.runs,
		worlds = math.max(1, worlds),
		time = math.floor(meta.time or 0),
		difficulty = meta.difficulty or "Normal",
		saved = meta.saved or 0,
	}
end

-- may a new story begin here? A used slot needs the player's clear yes.
function S.canCreate(cfg: any, slot: any, difficulty: any, used: boolean, overwrite: any): (boolean, string?)
	if not S.valid(cfg, slot) or cfg.difficulties[difficulty] == nil then
		return false, "unknown"
	end
	if used and overwrite ~= true then
		return false, "used"
	end
	return true, nil
end

function S.clock(seconds: number): string
	local m = math.floor(seconds / 60)
	return string.format("%d:%02d", math.floor(m / 60), m % 60)
end

return S
