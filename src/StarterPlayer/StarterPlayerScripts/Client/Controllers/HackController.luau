--!strict
-- AEGIS Data Core hack: memorise the shown arrow sequence, then repeat it (keyboard arrows/WASD, gamepad D-pad or
-- on-screen buttons). The server decides the sequence and checks the answer and timing.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)
local Net = require(Shared.Net.Client)

local H = {}
H.Deps = { "CameraController" }
local camera: any
local GLYPH = { U = "▲", D = "▼", L = "◀", R = "▶" }
local KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Up] = "U",
	[Enum.KeyCode.DPadUp] = "U",
	[Enum.KeyCode.Down] = "D",
	[Enum.KeyCode.DPadDown] = "D",
	[Enum.KeyCode.Left] = "L",
	[Enum.KeyCode.DPadLeft] = "L",
	[Enum.KeyCode.Right] = "R",
	[Enum.KeyCode.DPadRight] = "R",
}

function H:Init(all)
	camera = all.CameraController
end

function H:Start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "Hack", false, 30, false
	gui.Parent = player:WaitForChild("PlayerGui")
	local panel = C.panel(gui, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Theme.size(460), Theme.size(260)),
	})
	local title = C.heading(panel, Loc.t("hack.title"), { Size = UDim2.new(1, 0, 0, 36) })
	local seqLabel = C.label(panel, "", {
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 0, 60),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(40),
		Font = Theme.font(true),
		TextColor3 = Theme.Color.Glow,
	})
	local hint = C.label(panel, "", {
		Position = UDim2.fromOffset(0, 115),
		Size = UDim2.new(1, 0, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Color.TextDim,
	})
	local pad = C.row(panel, Theme.size(56), { Position = UDim2.new(0, 0, 1, -64) })
	local answer, need, accepting = "", 0, false
	local conn: RBXScriptConnection? = nil

	local function close()
		accepting = false
		gui.Enabled = false
		camera.setUiOpen(false, "hack")
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end
	local function push(dir: string)
		if not accepting then
			return
		end
		answer ..= dir
		local shown = {}
		for i = 1, #answer do
			shown[i] = GLYPH[string.sub(answer, i, i)]
		end
		seqLabel.Text = table.concat(shown, " ")
		if #answer >= need then
			accepting = false
			local ok = Net.invoke("HackSubmit", answer)
			hint.Text = Loc.t(ok and "puzzle.solved" or "puzzle.hackFailed")
			hint.TextColor3 = ok and Theme.Color.Green or Theme.Color.Red
			task.delay(1.2, close)
		end
	end
	for i, d in { "L", "U", "D", "R" } do
		C.button(pad, GLYPH[d], function()
			push(d)
		end, { Size = UDim2.fromOffset(Theme.size(80), Theme.size(48)), LayoutOrder = C.order(i) })
	end
	C.button(panel, "✕", close, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(32, 32),
	})

	Net.on("HackStart", function(seq: { string }, showSeconds: number)
		answer, need, accepting = "", #seq, false
		local shown = {}
		for i, d in seq do
			shown[i] = GLYPH[d] or "?"
		end
		title.Text = Loc.t("hack.title")
		seqLabel.Text = table.concat(shown, " ")
		hint.Text, hint.TextColor3 = Loc.t("hack.memorise"), Theme.Color.TextDim
		gui.Enabled = true
		camera.setUiOpen(true, "hack")
		task.delay(showSeconds, function()
			if not gui.Enabled then
				return
			end
			seqLabel.Text = ""
			hint.Text = Loc.t("hack.repeat")
			accepting = true
		end)
		if conn then
			conn:Disconnect()
		end
		conn = UserInputService.InputBegan:Connect(function(inp)
			local d = KEYS[inp.KeyCode]
			-- Phase E15b: the player's own walk keys (e.g. Z Q S D on AZERTY) also enter the sequence
			for dir, g in { f = "U", b = "D", l = "L", r = "R" } do
				if inp.KeyCode == camera.moveKey(dir) then
					d = g
				end
			end
			if d then
				push(d)
			elseif inp.KeyCode == Enum.KeyCode.Escape or inp.KeyCode == Enum.KeyCode.ButtonB then
				close()
			end
		end)
	end)
end

return H
