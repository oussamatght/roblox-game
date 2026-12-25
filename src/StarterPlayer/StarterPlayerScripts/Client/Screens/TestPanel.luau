--!strict
-- Phase E15: Test panel (testers only: Studio, or Balance.adminIds; the server re-checks every command). One click per
-- test step: free vehicles of every kind, any weapon, money / XP / god mode, teleport to any world, start any mission,
-- skip objectives, time of day, zombies. Every button sends the same Admin command as the chat commands
-- (docs/PLAYTEST.md); the result comes back as a toast.
-- E46: every other player ("PublicTester", Config/PublicTest) gets only the Vehicles and Weapons tabs: any vehicle,
-- any weapon in hand, full ammo. No yard, no "own every weapon", no money / world / mission tools.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)
local Catalogue = require(Shared.Logic.FreeTest)

-- short command -> vehicle id (the same aliases as AdminService)
local VEHICLES = {
	{ "car", "SEDAN" },
	{ "pickup", "PICKUP" },
	{ "bike", "SCOUT" },
	{ "jeep", "WOLFHOUND" },
	{ "truck", "MULE" },
	{ "apc", "BASTION" },
	{ "tank", "COBRA" },
	{ "heavytank", "TITAN" },
	{ "heli", "KESTREL" },
	{ "transport", "ALBATROSS" },
	{ "gunship", "HORNET_H" },
	{ "medevac", "GUARDIAN" },
	{ "plane", "SPARROW" },
	{ "cargo", "ATLAS" },
}
local CLASSES = { "pistol", "assault", "smg", "shotgun", "sniper", "lmg", "special", "melee" }

local function admin(cmd: string, a: string?, b: string?)
	Net.fire("Admin", cmd, a, b)
end

-- a wrapping grid of buttons
local function grid(parent: Instance, order: number, cellW: number): Frame
	local f = C.frame(
		parent,
		{ Size = UDim2.new(1, -12, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order }
	)
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(cellW, Theme.size(40))
	g.CellPadding = UDim2.fromOffset(6, 6)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.StartCorner = if Loc.isRtl() then Enum.StartCorner.TopRight else Enum.StartCorner.TopLeft
	g.HorizontalAlignment = Loc.isRtl() and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left
	g.Parent = f
	return f
end

local function button(parent: Instance, text: string, i: number, fn: () -> (), color: Color3?)
	local b = C.button(parent, text, fn, { LayoutOrder = i, TextSize = Theme.size(14), TextWrapped = true })
	if color then
		b.TextColor3 = color
	end
	return b
end

local function heading(parent: Instance, text: string, order: number)
	C.heading(parent, text, { Size = UDim2.new(1, -12, 0, Theme.size(30)), LayoutOrder = order })
end

local function note(parent: Instance, text: string, order: number)
	C.label(parent, text, {
		Size = UDim2.new(1, -12, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextColor3 = Theme.Color.TextDim,
		LayoutOrder = order,
	})
end

-- E64: the free shop. Categories on top, below everything in the chosen one; a tap gives it at once.
local chosen = "german"
local CONFIGS = {
	"Vehicles",
	"Weapons",
	"Attachments",
	"Ammo",
	"Items",
	"Shops",
	"Market",
	"Skills",
	"BaseUpgrades",
	"FortBuild",
	"Supplies",
}
local RIDES = { german = true, tanks = true, cars = true, air = true }
local function freeShop(content: Frame, ctx: any)
	local cfg = {}
	for _, name in CONFIGS do
		cfg[name] = Config.get(name)
	end
	local all = Catalogue.catalogue(cfg)
	local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
	note(list, Loc.t("test.free.hint"), 1)
	local top = grid(list, 2, 150)
	local below = C.frame(
		list,
		{ Size = UDim2.new(1, -12, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3 }
	)
	local status = C.label(list, "", {
		Name = "Status",
		Size = UDim2.new(1, -12, 0, Theme.size(24)),
		TextColor3 = Theme.Color.Amber,
		LayoutOrder = 2,
	})
	status.Parent = list
	local buttons: { [string]: TextButton } = {}
	local busy = false
	local function take(category: string, id: string, name: string)
		if busy then
			return
		end
		busy = true
		local ok, r = pcall(Net.invoke, "FreeTest", category, id)
		busy = false
		if not ok or type(r) ~= "table" then
			return
		end
		if r.ok and RIDES[category] then
			ctx.close()
			return
		end
		if status.Parent then
			status.Text = if r.ok
				then Loc.t("test.free.got", { name = name })
				else Loc.t(
					"test.free.no."
						.. (
							if Loc.has("test.free.no." .. tostring(r.reason))
								then tostring(r.reason)
								else "stock"
						)
				)
			status.TextColor3 = if r.ok then Theme.Color.Amber else Theme.Color.Red
		end
	end
	local function show(id: string)
		chosen = id
		for k, b in buttons do
			b.TextColor3 = if k == id then Theme.Color.Amber else Theme.text()
		end
		below:ClearAllChildren()
		local layout = Instance.new("UIListLayout")
		layout.SortOrder, layout.Padding = Enum.SortOrder.LayoutOrder, UDim.new(0, 6)
		layout.Parent = below
		for _, c in all do
			if c.id ~= id then
				continue
			end
			local title = Loc.t("test.free.c." .. id)
			heading(below, title .. "  (" .. #c.items .. ")", 1)
			if Catalogue.WHOLE[id] then
				button(grid(below, 2, 220), Loc.t("test.free.all"), 1, function()
					take(id, "*", title)
				end, Theme.Color.Amber)
			end
			local group, g, n = nil :: string?, nil :: Frame?, 2
			for i, it in c.items do
				if not g or it.group ~= group then
					group = it.group
					n += 2
					if group then
						heading(below, Loc.t(group), n)
					end
					g = grid(below, n + 1, 190)
				end
				button(g :: Frame, Loc.t(it.nameKey), i, function()
					take(id, it.id, Loc.t(it.nameKey))
				end)
			end
		end
	end
	for i, c in all do
		buttons[c.id] = button(top, Loc.t("test.free.c." .. c.id), i, function()
			show(c.id)
		end) :: TextButton
	end
	show(chosen)
end

return function(ctx: any)
	local full = Players.LocalPlayer:GetAttribute("Tester") == true
	local tabs = {
		{
			label = Loc.t("test.tab.free"),
			build = function(content: Frame)
				freeShop(content, ctx)
			end,
		},
		{
			label = Loc.t("test.tab.vehicles"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t("test.vehicleHint"), 1)
				local g = grid(list, 2, 200)
				local listed: { [string]: boolean } = {}
				for i, v in VEHICLES do
					listed[v[2]] = true
					button(g, Loc.t("veh." .. v[2]), i, function()
						admin("vehicle", v[1])
						ctx.close()
					end)
				end
				-- E46: and every other vehicle in Config (any vehicle, e.g. MARGARET), by id
				local extra = {}
				for id in Config.get("Vehicles").vehicles do
					if not listed[id] then
						table.insert(extra, id)
					end
				end
				table.sort(extra)
				for i, id in extra do
					button(g, Loc.t("veh." .. id), #VEHICLES + i, function()
						admin("vehicle", id)
						ctx.close()
					end)
				end
				if not full then
					return
				end
				heading(list, Loc.t("poi.testYard"), 3)
				note(list, Loc.t("test.yardHint"), 4)
				local y = grid(list, 5, 200)
				button(y, Loc.t("yard.return"), 1, function()
					admin("yard", "return")
				end)
			end,
		},
		{
			label = Loc.t("test.tab.weapons"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t(if full then "test.weaponHint" else "test.weaponHintPublic"), 1)
				local top = grid(list, 2, 220)
				if full then
					button(top, Loc.t("test.allWeapons"), 1, function()
						admin("allweapons")
					end, Theme.Color.Amber)
				end
				button(top, Loc.t("test.ammo"), 2, function()
					admin("ammo")
				end, Theme.Color.Amber)
				local weapons = Config.get("Weapons")
				for ci, cls in CLASSES do
					local ids = {}
					for id, w in weapons do
						if type(w) == "table" and w.category == cls then
							table.insert(ids, id)
						end
					end
					if #ids > 0 then
						table.sort(ids, function(a, b)
							return weapons[a].level < weapons[b].level
						end)
						heading(list, Loc.t("shop.wcat." .. cls) .. "  (" .. #ids .. ")", 10 + ci * 2)
						local g = grid(list, 11 + ci * 2, 190)
						for i, id in ids do
							button(g, Loc.t(weapons[id].nameKey), i, function()
								admin("weapon", id)
							end)
						end
					end
				end
			end,
		},
		{
			label = Loc.t("test.tab.player"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				local g = grid(list, 1, 200)
				local rows = {
					{ "test.money", "money", "10000" },
					{ "test.scrap", "scrap", "200" },
					{ "test.xp", "xp", "5000" },
					{ "test.heal", "heal" },
					{ "test.god", "god" },
					{ "test.ammo", "ammo" },
					{ "test.items", "item", "MEDKIT", "5" },
				}
				for i, r in rows do
					button(g, Loc.t(r[1]), i, function()
						admin(r[2], r[3], r[4])
					end)
				end
			end,
		},
		{
			label = Loc.t("test.tab.world"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				heading(list, Loc.t("test.travel"), 1)
				local g = grid(list, 2, 230)
				local zones = Config.get("Zones")
				local ids = {}
				for id in zones do
					table.insert(ids, id)
				end
				table.sort(ids, function(a, b)
					return (zones[a].world or 0) < (zones[b].world or 0)
				end)
				for i, id in ids do
					local z = zones[id]
					local w = if (z.world or 0) == 0
						then Loc.t("zone.hub")
						else Loc.t("zone.world", { n = z.world })
					button(g, w .. " · " .. Loc.t(z.nameKey), i, function()
						admin("goto", id)
						ctx.close()
					end)
				end
				heading(list, Loc.t("test.worldTools"), 3)
				local t = grid(list, 4, 200)
				local rows = {
					{ "test.day", "time", "12" },
					{ "test.night", "time", "0" },
					{ "test.clearWeather", "weather", "Clear" },
					{ "test.spawnZombies", "spawn", "Walker", "5" },
					{ "test.clearZombies", "clear" },
					{ "test.hurt", "hurt", "3000" },
					{ "test.noFilms", "nofilms" },
				}
				for i, r in rows do
					button(t, Loc.t(r[1]), i, function()
						admin(r[2], r[3], r[4])
					end)
				end
			end,
		},
		{
			label = Loc.t("test.tab.missions"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t("test.missionHint"), 1)
				local top = grid(list, 2, 220)
				button(top, Loc.t("test.skip"), 1, function()
					admin("skip")
				end, Theme.Color.Amber)
				button(top, Loc.t("test.board"), 2, function()
					ctx.open("Missions")
				end)
				local missions = Config.get("Missions")
				local ids = {}
				for id, m in missions do
					if type(m) == "table" and m.nameKey then
						table.insert(ids, id)
					end
				end
				table.sort(ids, function(a, b)
					local ma, mb = missions[a], missions[b]
					if ma.chapter ~= mb.chapter then
						return ma.chapter < mb.chapter
					end
					return ma.level < mb.level
				end)
				local chapter = -1
				local g: Frame = top
				for i, id in ids do
					local m = missions[id]
					if m.chapter ~= chapter then
						chapter = m.chapter
						heading(list, Loc.t("test.chapter", { n = chapter }), 10 + i * 2)
						g = grid(list, 11 + i * 2, 260)
					end
					button(
						g,
						Loc.t(m.nameKey) .. "  (" .. Loc.t("test.lvl", { n = m.level }) .. ")",
						i,
						function()
							admin("mission", id)
							ctx.close()
						end,
						m.main and Theme.Color.Amber or nil
					)
				end
			end,
		},
		{
			-- Phase H2: the story chapters: start, jump to the next goal, places inside
			label = Loc.t("test.tab.story"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t("test.storyHint"), 1)
				for i, def in Config.get("Chapters").list do
					heading(list, Loc.t("ch." .. def.id .. ".card"), i * 10)
					local g = grid(list, i * 10 + 1, 220)
					local rows = {
						{ "test.story.start", "start", def.id },
						{ "test.story.new", "new", def.id },
						{ "test.story.next", "next" },
						{ "test.story.leave", "leave" },
					}
					for j, r in rows do
						button(g, Loc.t(r[1]), j, function()
							admin("chapter", r[2], r[3])
							ctx.close()
						end, if j == 1 then Theme.Color.Amber else nil)
					end
					local places = grid(list, i * 10 + 2, 150)
					for j, goal in def.goals do
						button(places, tostring(j) .. " · " .. goal.mark, j, function()
							admin("chapter", "go", goal.mark)
							ctx.close()
						end)
					end
				end
			end,
		},
		{
			-- Phase E20: the 20 ecosystems
			label = Loc.t("test.tab.eco"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t("test.ecoHint"), 1)
				local top = grid(list, 2, 220)
				button(top, Loc.t("test.skip"), 1, function()
					admin("trial", "skip")
				end, Theme.Color.Amber)
				button(top, Loc.t("trial.leave"), 2, function()
					admin("trial", "leave")
					ctx.close()
				end)
				for i, w in Config.get("Ecosystems").worlds do
					heading(list, w.id .. " · " .. Loc.t(w.nameKey), 10 + i * 2)
					local g = grid(list, 11 + i * 2, 190)
					button(g, Loc.t("test.ecoShow"), 1, function()
						admin("eco", tostring(w.id))
						ctx.close()
					end)
					button(g, Loc.t("test.ecoTrial"), 2, function()
						admin("trial", tostring(w.id))
						ctx.close()
					end)
					button(g, Loc.t("zombie." .. w.boss), 3, function()
						admin("boss", w.boss)
						ctx.close()
					end, Theme.Color.Red)
				end
			end,
		},
		{
			-- Phase E48: the horror place of every world: its gate, the inside, its mission
			label = Loc.t("test.tab.horror"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t("test.horrorHint"), 1)
				button(grid(list, 2, 220), Loc.t("test.skip"), 1, function()
					admin("skip")
				end, Theme.Color.Amber)
				for i, s in Config.get("Horror").sites do
					local id = "H" .. s.world
					heading(list, s.world .. " · " .. Loc.t("hr." .. id), 10 + i * 2)
					local g = grid(list, 11 + i * 2, 190)
					for j, row in
						{ { "hr.gate", "Gate" }, { "test.inside", "Entry" }, { "hr.room.Den", "Den" } }
					do
						button(g, Loc.t(row[1]), j, function()
							admin("horror", tostring(s.world), row[2])
							ctx.close()
						end, if j == 3 then Theme.Color.Red else nil)
					end
					button(g, Loc.t("test.horrorMission"), 4, function()
						admin("mission", "horror_" .. s.world)
						ctx.close()
					end, Theme.Color.Amber)
				end
			end,
		},
		{
			-- Phase E49: the armoured giant of every world and its tank
			label = Loc.t("test.tab.siege"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t("test.siegeHint"), 1)
				for i, s in Config.get("Siege").sites do
					heading(list, s.world .. " · " .. Loc.t("zombie." .. s.mob), 10 + i * 2)
					local g = grid(list, 11 + i * 2, 190)
					button(g, Loc.t("veh." .. s.tank.id), 1, function()
						admin("siege", tostring(s.world), "Tank")
						ctx.close()
					end)
					button(g, Loc.t("test.horrorMission"), 2, function()
						admin("mission", "siege_" .. s.world)
						ctx.close()
					end, Theme.Color.Amber)
				end
			end,
		},
		{
			-- Phase E61: the base you build
			label = Loc.t("test.tab.base"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t("test.baseHint"), 1)
				local g = grid(list, 2, 230)
				for i, b in
					{
						{ "test.base.all1", "all", "1" },
						{ "test.base.all2", "all", "2" },
						{ "test.base.all3", "all", "3" },
						{ "test.base.hurt", "hurt" },
						{ "test.base.wreck", "wreck" },
						{ "test.base.clear", "clear" },
						{ "test.base.yard", "go", "yard1" },
						{ "test.base.field", "go", "field1" },
					}
				do
					button(g, Loc.t(b[1]), i, function()
						admin("basebuild", b[2], b[3])
						if b[2] == "go" then
							ctx.close()
						end
					end, if b[2] == "wreck" or b[2] == "hurt" then Theme.Color.Red else nil)
				end
				button(g, Loc.t("test.base.money"), 9, function()
					admin("credits", "20000")
					admin("scrap", "1000")
				end, Theme.Color.Amber)
				button(g, Loc.t("test.base.siege"), 10, function()
					admin("siege")
					ctx.close()
				end, Theme.Color.Amber)
			end,
		},
		{
			-- Phase E67 / E68: the land behind the old wall of every world and what there is to do
			label = Loc.t("test.tab.frontiers"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t("test.frontierHint"), 1)
				-- E71: every animal for free
				local pets = grid(list, 2, 150)
				button(pets, Loc.t("test.animal.all"), 0, function()
					admin("animal", "all")
				end, Theme.Color.Amber)
				button(pets, Loc.t("animal.off"), 1, function()
					admin("animal", "off")
				end)
				for i, id in Config.get("Animals").order do
					button(pets, Loc.t("animal." .. id), i + 1, function()
						admin("animal", id)
						ctx.close()
					end)
				end
				for i, s in Config.get("Frontiers").sites do
					heading(list, s.world .. " · " .. Loc.t("frontier." .. s.art), 10 + i * 2)
					local g = grid(list, 11 + i * 2, 150)
					for k, what in
						{
							"flag",
							"beacon",
							"balloon",
							"board",
							"dig",
							"pier",
							"village",
							"zip",
							"race",
							"chute",
							"animal",
							"folk",
						}
					do
						button(g, Loc.t("test.frontier." .. what), k, function()
							admin("frontier", tostring(s.world), what)
							ctx.close()
						end)
					end
				end
			end,
		},
		{
			-- Phase E63: the big surprise of every world
			label = Loc.t("test.tab.surprises"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t("test.surpriseHint"), 1)
				for i, s in Config.get("Surprises").sites do
					heading(list, s.world .. " · " .. Loc.t("surprise." .. s.model), 10 + i * 2)
					local g = grid(list, 11 + i * 2, 150)
					for k, what in { "go", "start", "win", "reset" } do
						button(g, Loc.t("test.surprise." .. what), k, function()
							admin("surprise", tostring(s.world), what)
							if what ~= "reset" then
								ctx.close()
							end
						end, if what == "start" then Theme.Color.Amber else nil)
					end
				end
			end,
		},
		{
			-- Phase E51: a nest, the gang camp and the survivors of every world
			label = Loc.t("test.tab.ruins"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t("test.ruinsHint"), 1)
				local top = grid(list, 2, 260)
				-- E58 bodies, E59 the enemy that comes back and the red night
				for i, cmd in { "fallen", "nemesis", "bloodmoon" } do
					button(top, Loc.t("test." .. cmd), i, function()
						admin(cmd)
						ctx.close()
					end, Theme.Color.Amber)
				end
				for w = 1, 18 do
					heading(list, Loc.t("zone.world", { n = w }), 10 + w * 2)
					local g = grid(list, 11 + w * 2, 150)
					for i, part in { "nest", "raiders", "haven" } do
						button(g, Loc.t("test.ruin." .. part), i, function()
							admin("ruin", tostring(w), part)
							ctx.close()
						end)
					end
					button(g, Loc.t("test.horrorMission"), 4, function()
						admin("mission", "purge_" .. w)
						ctx.close()
					end, Theme.Color.Amber)
				end
			end,
		},
		{ -- E54: every manga film
			label = Loc.t("test.tab.manga"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t("test.mangaHint"), 1)
				local g = grid(list, 2, 170)
				for i, film in Config.get("Manga").order do
					button(g, Loc.t("manga.t." .. film), i, function()
						admin("cs", "manga_" .. film)
						ctx.close()
					end)
				end
			end,
		},
		{
			label = Loc.t("test.tab.help"),
			build = function(content: Frame)
				local list = C.list(content, { Size = UDim2.fromScale(1, 1) })
				note(list, Loc.t("test.help.chat"), 1)
			end,
		},
	}
	if not full then
		tabs = if Config.get("PublicTest").free.enabled
			then { tabs[1], tabs[2], tabs[3] }
			else { tabs[2], tabs[3] }
	end
	C.tabs(ctx.root, tabs)
end
