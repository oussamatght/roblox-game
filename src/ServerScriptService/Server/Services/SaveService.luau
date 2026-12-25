--!strict
-- Phase H3: the save slots on the server: list, use, begin a new story, delete. DataService does the loading and the
-- locks, Logic/SaveSlots the rules. Nothing is ever overwritten without `overwrite`, nothing deleted without `really`;
-- the screens ask twice before they send either.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local L = require(Shared.Logic.SaveSlots)
local Schema = require(Shared.Logic.ProfileSchema)
local Net = require(Shared.Net.Server)
local Logger = require(Shared.Util.Logger)

local log = Logger.new("Saves")
local SS = {}
SS.Deps = { "DataService", "AntiExploitService" }

local data, anti: any
local last: { [Player]: number } = {}
local seen: { [Player]: { at: number, list: { [number]: L.Preview } } } = {}
local conns: { RBXScriptConnection } = {}

function SS:Init(all)
	data, anti = all.DataService, all.AntiExploitService
end

local function cfg(): any
	return Config.get("SaveSlots")
end

-- the five slots; the ones not played are read at most every `cache` seconds
function SS.list(p: Player): { any }
	local memo = seen[p]
	if not memo or os.clock() - memo.at > cfg().cache then
		memo = { at = os.clock(), list = {} }
		seen[p] = memo
	end
	local out, waiting = {}, 0
	for i = 1, cfg().slots do
		if i == data.slotOf(p) then
			out[i] = L.preview(Config.get("Chapters"), i, data.saved(p))
		elseif memo.list[i] then
			out[i] = memo.list[i]
		else
			waiting += 1
			task.spawn(function()
				local raw, why = data.peek(p, i)
				local v: any = L.preview(Config.get("Chapters"), i, raw)
				if why then
					v.unknown = true -- could not be read: never offered as empty
					v.empty = false
				else
					memo.list[i] = v
				end
				out[i] = v
				waiting -= 1
			end)
		end
	end
	local t = os.clock()
	while waiting > 0 and os.clock() - t < 12 do
		task.wait(0.05)
	end
	for i = 1, cfg().slots do
		out[i] = out[i] or { slot = i, empty = false, unknown = true }
	end
	return out
end

local function answer(p: Player, ok: boolean, why: string?): any
	return { ok = ok, why = why, list = SS.list(p), current = data.slotOf(p) }
end

local function ready(p: Player): boolean
	local now = os.clock()
	if now - (last[p] or -1e9) < cfg().gap then
		return false
	end
	last[p] = now
	return true
end

-- a new body in the Fort with the new save's weapons
local function settle(p: Player)
	seen[p] = nil
	anti.exempt(p, 6)
	task.spawn(function()
		p:LoadCharacter()
	end)
end

function SS.use(p: Player, slot: number): (boolean, string?)
	if not L.valid(cfg(), slot) then
		return false, "unknown"
	end
	if slot == data.slotOf(p) then
		return true, nil
	end
	local raw, why = data.peek(p, slot)
	if why then
		return false, why
	elseif not L.used(raw) then
		return false, "empty"
	end
	local ok, bad = data.switch(p, slot)
	if ok then
		settle(p)
	end
	return ok, bad
end

function SS.create(p: Player, slot: number, difficulty: string, overwrite: boolean?): (boolean, string?)
	local raw, why = nil, nil
	if L.valid(cfg(), slot) then
		raw, why = data.peek(p, slot)
	end
	if why then
		return false, why
	end
	local ok, no = L.canCreate(cfg(), slot, difficulty, L.used(raw), overwrite)
	if not ok then
		return false, no
	end
	local settings = data.get(p) and data.get(p).settings
	local done, bad = data.switch(p, slot, function()
		local fresh = Schema.default()
		fresh.slot.created, fresh.slot.difficulty, fresh.slot.saved = true, difficulty, os.time()
		fresh.settings = table.clone(settings or {}) -- keys, volume and language belong to the person
		-- the chapter opens the story now; the older prologue stays in Extras > Story films
		fresh.story.seen.intro = true
		fresh.story.seen["manga_" .. Config.get("Manga").first] = true
		return fresh
	end)
	if done then
		log:info("%s begins a new story in slot %d (%s)", p.Name, slot, difficulty)
		settle(p)
	end
	return done, bad
end

function SS.delete(p: Player, slot: number, really: boolean?): (boolean, string?)
	if not L.valid(cfg(), slot) then
		return false, "unknown"
	elseif really ~= true then
		return false, "confirm"
	end
	local ok, why = data.erase(p, slot)
	if ok then
		seen[p] = nil
		log:info("%s deleted slot %d", p.Name, slot)
	end
	return ok, why
end

function SS:Start()
	table.insert(
		conns,
		data.Loaded:Connect(function(p: Player, prof: any)
			p:SetAttribute("Difficulty", prof.slot.difficulty)
			p:SetAttribute("SaveSlot", data.slotOf(p))
			p:SetAttribute("SaveUsed", prof.slot.created == true)
		end)
	)
	table.insert(
		conns,
		Players.PlayerRemoving:Connect(function(p)
			last[p], seen[p] = nil, nil
		end)
	)
	Net.on("SaveList", function(p)
		if not data.get(p) then
			return nil
		end
		return answer(p, true)
	end)
	Net.on("SaveUse", function(p, slot: number)
		if not ready(p) then
			return answer(p, false, "wait")
		end
		return answer(p, SS.use(p, slot))
	end)
	Net.on("SaveCreate", function(p, slot: number, difficulty: string, overwrite: boolean)
		if not ready(p) then
			return answer(p, false, "wait")
		end
		return answer(p, SS.create(p, slot, difficulty, overwrite))
	end)
	Net.on("SaveDelete", function(p, slot: number, really: boolean)
		if not ready(p) then
			return answer(p, false, "wait")
		end
		return answer(p, SS.delete(p, slot, really))
	end)
end

function SS:Destroy()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
end

return SS
