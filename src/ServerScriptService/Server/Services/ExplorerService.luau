--!strict
-- Phase E70: the Explorer's Book (Config/Explorer): listens to the activities of the frontiers, stamps the player's page,
-- pays for each stamp, each full page and the whole book. Saved in profile.story.stamps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Explorer)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)

local ES = {}
ES.Deps = {
	"DataService",
	"EconomyService",
	"ProgressionService",
	"FrontierService",
	"TreasureService",
	"FishingService",
	"BalloonService",
	"ChuteService",
	"ZipService",
	"RallyService",
}
ES.Stamped = Signal.new() -- (player, siteId, stamp)

local data, economy, progression: any
local sources: any = {}
local conns: { any } = {}

function ES:Init(all)
	data, economy, progression = all.DataService, all.EconomyService, all.ProgressionService
	sources = {
		frontier = all.FrontierService,
		treasure = all.TreasureService,
		fishing = all.FishingService,
		balloon = all.BalloonService,
		chute = all.ChuteService,
		zip = all.ZipService,
		rally = all.RallyService,
	}
end

local function cfg(): any
	return Config.get("Explorer")
end

local function siteOf(id: string): any?
	for _, s in Config.get("Frontiers").sites do
		if s.id == id then
			return s
		end
	end
	return nil
end

function ES.stamp(p: Player, id: string, kind: string): boolean
	local prof, site, c = data.get(p), siteOf(id), cfg()
	if not prof or not site or not table.find(c.stamps, kind) then
		return false
	end
	local story = prof.story
	story.stamps = story.stamps or {}
	local mine = story.stamps[id] or {}
	story.stamps[id] = mine
	if mine[kind] then
		return false
	end
	mine[kind] = true
	local n = Logic.count(c, Logic.stamps(story, id))
	economy.add(p, "credits", c.stamp.credits, "explorer")
	progression.addXp(p, c.stamp.xp, "explorer")
	Net.fire(p, "Notify", "explorer.stamped", { name = "stamp." .. kind, n = n })
	ES.Stamped:Fire(p, id, kind)
	if n < #c.stamps or mine.page then
		return true
	end
	mine.page = true -- set before paying: a page never pays twice
	local pay = Logic.pagePay(c, site.world)
	economy.add(p, "credits", pay, "explorer_page")
	economy.add(p, "tokens", c.page.tokens, "explorer_page")
	progression.addXp(p, c.page.xp, "explorer_page")
	Net.fire(p, "Notify", "explorer.page", { world = site.world, credits = pay })
	local pages, sites = 0, Config.get("Frontiers").sites
	for _, s in sites do
		pages += if story.stamps[s.id] and story.stamps[s.id].page then 1 else 0
	end
	if pages == #sites and not story.stamps.whole then
		story.stamps.whole = { page = true }
		economy.add(p, "credits", c.every.credits, "explorer_all")
		economy.add(p, "tokens", c.every.tokens, "explorer_all")
		Net.fire(p, "Notify", "explorer.all", { credits = c.every.credits })
	end
	return true
end

function ES.book(p: Player): { [string]: { [string]: boolean } }
	local prof, out = data.get(p), {}
	if prof then
		for _, s in Config.get("Frontiers").sites do
			out[s.id] = Logic.stamps(prof.story, s.id)
		end
	end
	return out
end

function ES:Start()
	local function on(signal: any, fn: (...any) -> ())
		table.insert(conns, signal:Connect(fn))
	end
	on(sources.frontier.Seen, function(p, id)
		ES.stamp(p, id, "visit")
	end)
	on(sources.frontier.Held, function(id, players)
		for _, p in players do
			ES.stamp(p, id, "beacon")
		end
	end)
	on(sources.treasure.Found, function(id, players)
		for _, p in players do
			ES.stamp(p, id, "treasure")
		end
	end)
	on(sources.fishing.Caught, function(p, _fish, world)
		ES.stamp(p, "FR" .. world, "fish")
	end)
	on(sources.balloon.Landed, function(id, players)
		for _, p in players do
			ES.stamp(p, id, "balloon")
		end
	end)
	on(sources.chute.Landed, function(p, id)
		ES.stamp(p, id, "target")
	end)
	on(sources.zip.Rode, function(p, id)
		ES.stamp(p, id, "zip")
	end)
	on(sources.rally.Finished, function(p, id)
		ES.stamp(p, id, "race")
	end)
	Net.on("ExplorerBook", function(p: Player)
		return ES.book(p)
	end)
end

function ES:Destroy()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
end

return ES
