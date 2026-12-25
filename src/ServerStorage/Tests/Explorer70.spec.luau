--!strict
-- Phase E70: the Explorer's Book (Config/Explorer).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local L = require(Shared.Logic.Explorer)
local Schema = require(Shared.Logic.ProfileSchema)

return function(t)
	local cfg = Config.get("Explorer")

	t.test("explorer: every stamp has a name and says how to get it", function()
		t.eq(#cfg.stamps, 8, "stamps")
		for _, k in cfg.stamps do
			t.ok(Loc.has("stamp." .. k) and Loc.has("stamp." .. k .. ".d"), k)
		end
	end)

	t.test("explorer: what was done before the book counts, unknown marks do not", function()
		local story = Schema.default().story
		t.eq(L.count(cfg, L.stamps(story, "FR1")), 0, "new player")
		story.frontiers["seen:FR1"], story.frontiers.FR1 = true, true
		story.treasures.FR1 = 2
		story.runs.FR1 = { medal = "done", foot = 80 }
		t.eq(L.count(cfg, L.stamps(story, "FR1")), 4, "old progress")
		story.stamps.FR1 = { zip = true, page = true, visit = true }
		t.eq(L.count(cfg, L.stamps(story, "FR1")), 5, "with one more stamp")
		t.eq(L.count(cfg, L.stamps(story, "FR2")), 0, "another land")
		story.stamps = nil :: any
		t.eq(L.count(cfg, L.stamps(story, "FR1")), 4, "a save without a book")
		local old = Schema.default()
		old.story.stamps = nil :: any
		t.ok(Schema.migrate(old).story.stamps ~= nil, "old save")
	end)

	t.test("explorer: a page pays more than its stamps, later worlds more", function()
		t.ok(L.pagePay(cfg, 1) > cfg.stamp.credits * #cfg.stamps, "page")
		t.ok(L.pagePay(cfg, 18) > L.pagePay(cfg, 1), "later")
	end)
end
