--!strict
-- Phase E61: rules of base building (Config/FortBuild). Pure: used by the server to decide and by the Build screen to
-- show the same answer. A saved plot is { k = kind, l = level, h = health share 0-1, w = work share 0-1, t = os.time of
-- the last harvest }; h = 0 is a wreck.
local L = {}

export type Plot = { k: string, l: number, h: number, w: number, t: number }

local function at(v: any, level: number): number
	return if type(v) == "table" then v[math.clamp(level, 1, #v)] else v
end
L.at = at

-- cleans one saved plot; nil when it no longer fits the config
function L.clean(cfg: any, plotId: string, raw: any): Plot?
	local plot = cfg.plots[plotId]
	local def = type(raw) == "table" and cfg.kinds[raw.k]
	if not plot or not def or def.type ~= plot.type then
		return nil
	end
	local function num(v: any, low: number, high: number, other: number): number
		return if type(v) == "number" and v == v then math.clamp(v, low, high) else other
	end
	return {
		k = raw.k,
		l = math.floor(num(raw.l, 1, cfg.maxLevel, 1)),
		h = num(raw.h, 0, 1, 1),
		w = num(raw.w, 0, 1, 1),
		t = num(raw.t, 0, 1e11, 0),
	}
end

function L.state(p: Plot?): string
	if not p then
		return "empty"
	end
	return if p.h <= 0 then "wreck" elseif p.w < 1 then "site" else "standing"
end

function L.cost(cfg: any, kind: string, level: number): { credits: number, scrap: number }
	local def = cfg.kinds[kind]
	return { credits = at(def.credits, level), scrap = at(def.scrap, level) }
end

local function invested(cfg: any, p: Plot): { credits: number, scrap: number }
	local sum = { credits = 0, scrap = 0 }
	for i = 1, p.l do
		local c = L.cost(cfg, p.k, i)
		sum.credits += c.credits
		sum.scrap += c.scrap
	end
	return sum
end

-- level 1 is a matter of credits alone: a new player owns no scrap and must never be stuck with a wreck
local function share(
	p: Plot,
	c: { credits: number, scrap: number },
	s: number
): { credits: number, scrap: number }
	return { credits = math.floor(c.credits * s), scrap = if p.l > 1 then math.floor(c.scrap * s) else 0 }
end

function L.rebuildCost(cfg: any, p: Plot): { credits: number, scrap: number }
	return share(p, invested(cfg, p), cfg.rebuildShare)
end

-- a damaged structure gives back less, a wreck nothing
function L.refund(cfg: any, p: Plot): { credits: number, scrap: number }
	return share(p, invested(cfg, p), cfg.refundShare * p.h)
end

-- can `kind` be placed on this plot? others = kinds standing or being built anywhere in the base
function L.canPlace(
	cfg: any,
	plotId: string,
	kind: string,
	level: number,
	others: { [string]: number }
): (boolean, string?)
	local plot, def = cfg.plots[plotId], cfg.kinds[kind]
	if not plot or not def or plot.type ~= def.type then
		return false, "plot"
	elseif level < def.level then
		return false, "level"
	elseif def.one and (others[kind] or 0) > 0 then
		return false, "one"
	elseif def.needs and (others[def.needs] or 0) == 0 then
		return false, "needs"
	end
	return true
end

function L.maxHp(cfg: any, p: Plot): number
	return at(cfg.kinds[p.k].hp, p.l)
end

-- one hammer blow on a site; true when it is finished
function L.blow(cfg: any, p: Plot): boolean
	p.w = math.min(1, p.w + (1 - cfg.work.start) / at(cfg.work.blows, p.l) + 1e-6)
	return p.w >= 1
end

-- how many of `total` pieces of the model stand at this share of the work
function L.pieces(work: number, total: number): number
	return math.clamp(math.ceil(work * total - 1e-6), 1, total)
end

-- goods waiting (whole units, capped) and the time to store after taking them (the rest keeps counting)
function L.ready(cfg: any, p: Plot, now: number): (number, number)
	local y = cfg.kinds[p.k].yields
	if not y or L.state(p) ~= "standing" then
		return 0, p.t
	end
	local every, cap = at(y.every, p.l), at(y.cap, p.l)
	local n = math.max(0, math.floor((now - p.t) / every))
	if n >= cap then
		return cap, now
	end
	return n, p.t + n * every
end

-- how much bigger an assault gets against these field structures (0 = the usual waves)
function L.strength(cfg: any, plots: { [string]: Plot }): number
	local n = 0
	for _, p in plots do
		if cfg.kinds[p.k].type == "field" and L.state(p) == "standing" then
			n += p.l
		end
	end
	return math.min(cfg.siege.drawMax, n * cfg.siege.draw)
end

-- best level per kind among standing structures
function L.best(plots: { [string]: Plot }): { [string]: number }
	local out: { [string]: number } = {}
	for _, p in plots do
		if L.state(p) == "standing" then
			out[p.k] = math.max(out[p.k] or 0, p.l)
		end
	end
	return out
end

-- value of an effect (config field) of the best standing structure of that kind, else `none`
function L.effect(cfg: any, best: { [string]: number }, kind: string, field: string, none: number): number
	local l = best[kind]
	return if l then at(cfg.kinds[kind][field], l) else none
end

return L
