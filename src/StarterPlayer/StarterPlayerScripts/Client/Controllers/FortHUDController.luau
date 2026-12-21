--!strict
-- Fort HUD (Phase E4): Gate Assault banner (state, wave, countdown, gate integrity bar) from Workspace attributes,
-- and the obstacle-course / range-drill timers from the local player's attributes. Presentation only.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)
local Config = require(Shared.Config)

local F = {}

function F:Start()
	local lp = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "FortHUD", false, 6
	gui.Parent = lp:WaitForChild("PlayerGui")

	-- siege banner (top centre, under the Dawn strip position)
	local siege = C.panel(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 60),
		Size = UDim2.fromOffset(Theme.size(380), Theme.size(74)),
		Visible = false,
	})
	local title = C.label(siege, "", {
		Size = UDim2.new(1, 0, 0.42, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Theme.font(true),
		TextSize = Theme.size(19),
		TextColor3 = Theme.Color.Amber,
	})
	local sub = C.label(siege, "", {
		Position = UDim2.fromScale(0, 0.4),
		Size = UDim2.new(1, 0, 0.3, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Color.TextDim,
	})
	local barBg = C.frame(siege, {
		Position = UDim2.new(0.06, 0, 0.74, 0),
		Size = UDim2.new(0.88, 0, 0.16, 0),
		BackgroundColor3 = Theme.Color.Black,
		BackgroundTransparency = 0.2,
	})
	local bar = C.frame(
		barBg,
		{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Color.Green, BackgroundTransparency = 0 }
	)
	local barText = C.label(barBg, "", {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(12),
		ZIndex = 3,
	})

	-- training timer (top right)
	local timer = C.panel(gui, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 140),
		Size = UDim2.fromOffset(Theme.size(220), Theme.size(58)),
		Visible = false,
	})
	local tTitle = C.label(timer, "", {
		Size = UDim2.new(1, -12, 0.45, 0),
		Position = UDim2.fromOffset(6, 0),
		Font = Theme.font(true),
		TextColor3 = Theme.Color.Amber,
	})
	local tBody = C.label(timer, "", {
		Position = UDim2.new(0, 6, 0.45, 0),
		Size = UDim2.new(1, -12, 0.55, 0),
		TextSize = Theme.size(20),
		Font = Theme.font(true),
	})

	local function clock(sec: number): string
		sec = math.max(0, sec)
		return string.format("%d:%02d", math.floor(sec / 60), math.floor(sec % 60))
	end

	RunService.Heartbeat:Connect(Profile.wrap("C/FortHUD", function()
		local now = Workspace:GetServerTimeNow()
		-- siege
		local state = Workspace:GetAttribute("SiegeState") or ""
		siege.Visible = state ~= ""
		if siege.Visible then
			local wave, waves =
				Workspace:GetAttribute("SiegeWave") or 0, Workspace:GetAttribute("SiegeWaves") or 0
			local left = (Workspace:GetAttribute("SiegeNextAt") or now) - now
			if state == "warn" then
				title.Text = Loc.t("siege.hud.title")
				sub.Text = Loc.t(
					wave == 0 and "siege.hud.incoming" or "siege.hud.next",
					{ s = clock(left), n = wave + 1, total = waves }
				)
			elseif state == "wave" then
				title.Text = Loc.t("siege.hud.title")
				sub.Text = Loc.t("siege.hud.wave", { n = wave, total = waves })
			else
				title.Text = Loc.t("siege.hud.breached")
				sub.Text = Loc.t("siege.hud.fallback")
			end
			local hp = Workspace:GetAttribute("GateHealth") or 0
			bar.Size = UDim2.fromScale(math.clamp(hp, 0, 1), 1)
			bar.BackgroundColor3 = hp > 0.5 and Theme.Color.Green
				or hp > 0.25 and Theme.Color.Amber
				or Theme.Color.Red
			barText.Text = Loc.t("siege.hud.gate", { p = math.floor(hp * 100 + 0.5) })
		end
		-- course / drill (course has priority; both cannot run at once in practice)
		local cStart = lp:GetAttribute("CourseStartAt")
		local dEnd = lp:GetAttribute("DrillEndsAt")
		if cStart then
			local course = Config.get("FortDefense").course
			timer.Visible = true
			local pen = lp:GetAttribute("CoursePenalty") or 0
			tTitle.Text = Loc.t("course.hud", {
				n = math.min(lp:GetAttribute("CourseCp") or 1, #course.checkpoints),
				total = #course.checkpoints,
			})
			tBody.Text = string.format("%.1f s", now - cStart + pen)
				.. (pen > 0 and string.format("  (+%d)", pen) or "")
			tBody.TextColor3 = (now - cStart + pen) <= course.par and Theme.Color.Text or Theme.Color.Amber
		elseif dEnd and dEnd > now then
			timer.Visible = true
			tTitle.Text = Loc.t(lp:GetAttribute("DrillElite") and "drill.hud.elite" or "drill.hud")
			tBody.Text =
				Loc.t("drill.hud.body", { s = clock(dEnd - now), score = lp:GetAttribute("DrillScore") or 0 })
			tBody.TextColor3 = Theme.Color.Text
		else
			timer.Visible = false
		end
	end))
end

return F
