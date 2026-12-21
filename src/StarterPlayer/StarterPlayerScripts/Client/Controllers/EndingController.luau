--!strict
-- Finale vote (Cure / Seal / Burn) with countdown and live tally; result is announced, then the ending cutscene plays.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)
local Net = require(Shared.Net.Client)

local E = {}
E.Deps = { "CameraController" }
local camera: any
local CHOICES = { "cure", "seal", "burn" }

function E:Init(all)
	camera = all.CameraController
end

function E:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "EndingVote", false, 40, false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local shade = C.frame(
		gui,
		{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Color.Black, BackgroundTransparency = 0.35 }
	)
	local title = C.heading(shade, Loc.t("ending.title"), {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.12),
		Size = UDim2.fromOffset(700, 44),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local timer = C.label(shade, "", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromOffset(400, 28),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Color.Amber,
	})
	local row = C.row(shade, Theme.size(260), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.55),
		Size = UDim2.fromOffset(Theme.size(900), Theme.size(260)),
	})
	local counts: { [string]: TextLabel } = {}
	local cards: { [string]: TextButton } = {}
	for i, c in CHOICES do
		local card = C.button(row, "", function()
			Net.fire("EndingVote", c)
			for k, b in cards do
				b.BackgroundColor3 = k == c and Theme.Color.Steel or Theme.Color.PanelLight
			end
		end, { Size = UDim2.fromOffset(Theme.size(280), Theme.size(250)), LayoutOrder = C.order(i) })
		cards[c] = card
		C.label(card, Loc.t("ending." .. c), {
			Position = UDim2.fromOffset(10, 10),
			Size = UDim2.new(1, -20, 0, 34),
			Font = Theme.font(true),
			TextSize = Theme.size(24),
			TextColor3 = Theme.Color.Amber,
		})
		C.label(card, Loc.t("ending." .. c .. ".d"), {
			Position = UDim2.fromOffset(10, 50),
			Size = UDim2.new(1, -20, 1, -100),
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = Theme.text(),
		})
		counts[c] = C.label(card, "0", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, -8),
			Size = UDim2.new(1, -20, 0, 30),
			Font = Theme.font(true),
			TextSize = Theme.size(22),
		})
	end
	local closesAt = 0
	Net.on("EndingVoteOpen", function(seconds: number)
		closesAt = os.clock() + seconds
		title.Text = Loc.t("ending.title")
		for _, b in cards do
			b.BackgroundColor3 = Theme.Color.PanelLight
			b.Active = true
		end
		for _, l in counts do
			l.Text = "0"
		end
		gui.Enabled = true
		camera.setUiOpen(true, "ending")
		C.focusFirst(row)
		task.spawn(function()
			while gui.Enabled and os.clock() < closesAt do
				timer.Text = Loc.t("ending.timer", { s = math.ceil(closesAt - os.clock()) })
				task.wait(0.25)
			end
		end)
	end)
	Net.on("EndingVoteState", function(tally: { [string]: number }, result: string?)
		for c, l in counts do
			l.Text = tostring(tally[c] or 0)
		end
		if result then
			title.Text = Loc.t("ending.result", { ending = "ending." .. result })
			timer.Text = ""
			task.delay(2.5, function()
				gui.Enabled = false
				camera.setUiOpen(false, "ending")
			end)
		end
	end)
end

return E
