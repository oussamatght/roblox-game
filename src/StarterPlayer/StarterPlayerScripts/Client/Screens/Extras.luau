--!strict
-- Phase H4: Extras in the main menu: papers found, films, the book of the infected and everything the old menu had.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.UI.Components)
local Theme = require(Shared.UI.Theme)
local Loc = require(Shared.Localization)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)

return function(ctx: any)
	local list = C.list(ctx.root, { Size = UDim2.fromScale(1, 1) })
	local g = C.frame(
		list,
		{ LayoutOrder = 1, Size = UDim2.new(1, -12, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }
	)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding = UDim2.new(0.32, 0, 0, Theme.size(48)), UDim2.new(0.01, 0, 0, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = g
	local names = { "Story", "Codex", "Guide", "Operator", "Missions", "Worlds", "Explorer", "Animals" }
	local me = Players.LocalPlayer
	if me:GetAttribute("Tester") or me:GetAttribute("PublicTester") then
		table.insert(names, 1, "TestPanel")
	end
	for i, name in names do
		C.button(g, Loc.t(if name == "TestPanel" then "extras.test" else "pause.open." .. name), function()
			ctx.open(name)
		end, {
			Name = name,
			LayoutOrder = i,
			TextColor3 = if name == "TestPanel" then Theme.Color.Amber else nil,
		})
	end
	task.spawn(function()
		local res = Net.invoke("ChapterList")
		if not res or not list.Parent then
			return
		end
		for i, c in res.chapters do
			local def = Config.get("Chapters").list[i]
			local n = 0
			for _ in c.docs do
				n += 1
			end
			C.heading(
				list,
				Loc.t(
					"extras.papers",
					{ chapter = Loc.t("ch." .. c.id .. ".card"), n = n, total = c.totalDocs }
				),
				{
					LayoutOrder = i * 10 + 1,
					Size = UDim2.new(1, -12, 0, Theme.size(34)),
					TextSize = Theme.size(18),
				}
			)
			for j, d in def.docs do
				local have = c.docs[d.id] == true
				C.button(
					list,
					if have then Loc.t("ch." .. c.id .. ".doc." .. d.id .. ".t") else Loc.t("extras.missing"),
					function()
						if have then
							ctx.open("Document", { chapter = c.id, doc = d.id })
						end
					end,
					{
						LayoutOrder = i * 10 + 1 + j,
						Size = UDim2.new(1, -12, 0, Theme.size(36)),
						TextColor3 = if have then Theme.text() else Theme.Color.TextDim,
						TextSize = Theme.size(16),
					}
				)
			end
		end
	end)
end
