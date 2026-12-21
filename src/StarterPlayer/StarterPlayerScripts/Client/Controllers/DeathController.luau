--!strict
-- Downed / death overlay. Reads the Downed attribute (set by ReviveService) and Humanoid.Died; shows bleed-out timer.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)
local Config = require(Shared.Config)
local Net = require(Shared.Net.Client)

local D = {}
D.Deps = { "HUDController" }

function D:Start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.IgnoreGuiInset = "DeathOverlay", false, 15, true
	gui.Parent = player:WaitForChild("PlayerGui")
	local tint = C.frame(gui, {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Color.Red,
		BackgroundTransparency = 1,
		Visible = false,
	})
	local title = C.label(tint, "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(600, 60),
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Theme.font(true),
		TextSize = 36,
		TextColor3 = Theme.Color.Red,
	})
	local sub = C.label(tint, "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(600, 40),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	-- Phase E9: what this death cost (from DeathService), shown until respawn
	local report = C.label(tint, "", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.58),
		Size = UDim2.fromOffset(600, 90),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		TextColor3 = Theme.Color.Text,
	})
	local diedAt = 0
	local respawnIn = 0
	Net.on("DeathReport", function(r: any)
		diedAt, respawnIn = os.clock(), r.respawnIn or 0
		local lines = { Loc.t("coop.rules", { mode = "coop.mode." .. tostring(r.mode) }) }
		if (r.lost or 0) > 0 then
			table.insert(lines, Loc.t("coop.lost", { n = r.lost }))
		end
		if (r.dropped or 0) > 0 then
			table.insert(lines, Loc.t("coop.dropped", { n = r.dropped }))
		end
		if (r.weakened or 0) > 0 then
			table.insert(lines, Loc.t("coop.weakenedNext", { s = r.weakened }))
		end
		table.insert(lines, Loc.t(r.safehouse and "coop.atSafehouse" or "coop.atFort"))
		report.Text = table.concat(lines, "\n")
	end)
	local bleedMax = Config.get("Balance").downedBleedSeconds
	local bar = C.progress(tint, 1, Theme.Color.Red, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.6),
		Size = UDim2.fromOffset(320, 12),
	})
	RunService.RenderStepped:Connect(Profile.wrap("C/Death", function()
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local downed = player:GetAttribute("Downed") == true
		local dead = hum ~= nil and hum.Health <= 0
		tint.Visible = downed or dead
		tint.BackgroundTransparency = (downed or dead) and 0.75 or 1
		bar.Visible = downed
		report.Visible = dead
		if downed then
			local left = math.max(0, (player:GetAttribute("BleedUntil") or 0) - workspace:GetServerTimeNow())
			title.Text = Loc.t("death.downed")
			sub.Text = Loc.t("death.bleed", { s = math.ceil(left) })
			local fill = bar:FindFirstChild("Fill") :: Frame
			fill.Size = UDim2.fromScale(math.clamp(left / bleedMax, 0, 1), 1)
		elseif dead then
			title.Text = Loc.t("death.dead")
			local wait = math.max(0, respawnIn - (os.clock() - diedAt))
			sub.Text = Loc.t("coop.redeploy") .. (wait > 0 and string.format("  %ds", math.ceil(wait)) or "")
		end
	end))
end

return D
