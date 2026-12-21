--!strict
-- Codex entries. always = visible from the start; others unlock when the matching collectible id is collected.
local story = require(script.Parent.Story).data
local zombies = require(script.Parent.Zombies).data
local data = { characters = {}, locations = {}, infected = {}, documents = {}, audiologs = {}, timeline = {} }
for _, id in { "voss", "kessler", "anvil", "wrench", "tanaka", "okafor", "signal", "halvorsen", "lena" } do
	table.insert(data.characters, {
		id = "char_" .. id,
		titleKey = "char." .. id,
		textKey = "char." .. id .. ".d",
		always = id ~= "lena" and id ~= "halvorsen",
	})
end
for _, z in { "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S" } do
	table.insert(data.locations, {
		id = "zone_" .. z,
		titleKey = "zone." .. z,
		textKey = "loc." .. z .. ".d",
		always = z == "A" or z == "B",
	})
end
local ids = {}
for id in zombies do
	table.insert(ids, id)
end
table.sort(ids, function(a, b)
	local wa, wb = zombies[a].world or 0, zombies[b].world or 0
	return if wa == wb then a < b else wa < wb
end)
for _, id in ids do
	table.insert(data.infected, {
		id = "inf_" .. id,
		titleKey = "zombie." .. id,
		textKey = zombies[id].descKey or "zombie." .. id .. ".d",
		world = zombies[id].world,
		-- world creatures unlock on the first kill (StoryService)
		always = zombies[id].tier == "normal" and not zombies[id].world,
	})
end
for i = 1, 6 do
	table.insert(
		data.timeline,
		{ id = "tl_" .. i, titleKey = "tl." .. i, textKey = "tl." .. i .. ".d", always = i <= 2 or i >= 5 }
	)
end
for _, c in story.collectibles do
	if c.kind == "part" or c.kind == "beacon" then
		continue
	end
	local cat = c.kind == "audiolog" and "audiologs" or "documents"
	table.insert(data[cat], { id = c.id, titleKey = c.titleKey, textKey = c.textKey, always = false })
end
return {
	schema = {
		characters = "table",
		locations = "table",
		infected = "table",
		documents = "table",
		audiologs = "table",
		timeline = "table",
	},
	data = data,
}
