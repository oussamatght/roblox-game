--!strict
-- Dawn Protocol HUD strip: wave number, countdown to the next wave and this week's modifier.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)
local Net = require(Shared.Net.Client)

local D = {}

function D:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "Dawn", false, 6, false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local panel = C.panel(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 60),
		Size = UDim2.fromOffset(Theme.size(360), Theme.size(64)),
	})
	local wave = C.label(panel, "", {
		Size = UDim2.new(1, 0, 0.55, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Theme.font(true),
		TextSize = Theme.size(20),
		TextColor3 = Theme.Color.Amber,
	})
	local sub = C.label(panel, "", {
		Position = UDim2.fromScale(0, 0.55),
		Size = UDim2.new(1, 0, 0.45, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Color.TextDim,
	})
	local nextAt, mod = 0, ""
	Net.on("DawnState", function(st: any)
		gui.Enabled = st ~= nil
		if st then
			wave.Text = Loc.t("dawn.hud", { n = st.wave })
			nextAt, mod = os.clock() + st.nextIn, Loc.t(st.modifier)
		end
	end)
	RunService.Heartbeat:Connect(Profile.wrap("C/Dawn", function()
		if gui.Enabled then
			sub.Text = Loc.t("dawn.next", { s = math.max(0, math.ceil(nextAt - os.clock())) })
				.. "  ·  "
				.. mod
		end
	end))
end

return D
