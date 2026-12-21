--!strict
-- Downed / death overlay. Reads the Downed attribute (set by ReviveService) and Humanoid.Died.
-- E40: no bleed-out timer. While downed the player picks "Wait for revive" or "Give up" (die, respawn at base);
-- after giving up a "Rejoin teammate" button stays on screen for Config/Coop.downed.rejoinWindow seconds (also in
-- the Pause menu, so a gamepad can reach it).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)
local Net = require(Shared.Net.Client)
local Config = require(Shared.Config)

local D = {}
D.Deps = { "HUDController" }
D.LazyDeps = { "InputController", "CameraController" } -- device for gamepad focus; free the cursor while downed

local input, camera: any
local busy = false

function D:Init(all)
	input, camera = all.InputController, all.CameraController
end

-- seconds left to rejoin a teammate (0 = not available)
function D.rejoinLeft(): number
	local t = Players.LocalPlayer:GetAttribute("RejoinUntil")
	return if type(t) == "number" then math.max(0, t - Workspace:GetServerTimeNow()) else 0
end

function D.rejoin()
	if busy or D.rejoinLeft() <= 0 then
		return
	end
	busy = true
	task.spawn(function()
		Net.invoke("RejoinTeammate") -- the server sends a notice when it refuses
		busy = false
	end)
end

local function choose(choice: string)
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		Net.invoke("DownedChoice", choice)
		busy = false
	end)
end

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
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(600, 60),
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Theme.font(true),
		TextSize = 36,
		TextColor3 = Theme.Color.Red,
	})
	local sub = C.label(tint, "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.new(0.9, 0, 0, 56),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
	})
	-- Phase E9: what this death cost (from DeathService), shown until respawn
	local report = C.label(tint, "", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.55),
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

	-- E40: the two downed choices (big touch-size buttons; a gamepad gets focus on the first one)
	local choices = C.frame(tint, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.55),
		Size = UDim2.fromOffset(520, 56),
		BackgroundTransparency = 1,
	})
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 16)
	layout.SortOrder = Enum.SortOrder.LayoutOrder -- "Wait" first (default sorts by name)
	layout.Parent = choices
	local waitBtn = C.button(choices, Loc.t("downed.wait"), function()
		choose("wait")
	end, { Size = UDim2.fromOffset(250, 56), LayoutOrder = 1 })
	-- giving up needs a second press within `giveUpConfirm` seconds (no accidental button press sends you home)
	local confirmUntil = 0
	local giveUpConfirm = Config.get("Coop").downed.giveUpConfirm
	local giveBtn: TextButton
	giveBtn = C.button(choices, Loc.t("downed.giveUp"), function()
		if os.clock() < confirmUntil then
			confirmUntil = 0
			choose("giveup")
			return
		end
		confirmUntil = os.clock() + giveUpConfirm
		giveBtn.Text = Loc.t("downed.giveUpConfirm")
		task.delay(giveUpConfirm, function()
			if os.clock() >= confirmUntil then
				giveBtn.Text = Loc.t("downed.giveUp")
			end
		end)
	end, { Size = UDim2.fromOffset(250, 56), LayoutOrder = 2, TextColor3 = Theme.Color.Red })
	waitBtn.TextWrapped, giveBtn.TextWrapped = true, true
	waitBtn.Name, giveBtn.Name = "WaitForRevive", "GiveUp"
	choices.Name = "DownedChoices"

	-- E40: rejoin a teammate after giving up (HUD button; Left Alt frees the mouse on PC, the Pause menu has it too)
	local rejoinBtn = C.button(gui, "", D.rejoin, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -150),
		Size = UDim2.fromOffset(320, 48),
		Visible = false,
		TextColor3 = Theme.Color.Amber,
	})
	rejoinBtn.Name = "RejoinTeammate"

	local reviveSeconds = Config.get("Balance").reviveSeconds
	local cursorHeld = false
	local wasDowned = false
	RunService.RenderStepped:Connect(Profile.wrap("C/Death", function()
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local downed = player:GetAttribute("Downed") == true
		local dead = hum ~= nil and hum.Health <= 0
		tint.Visible = downed or dead
		tint.BackgroundTransparency = (downed or dead) and 0.75 or 1
		choices.Visible = downed
		report.Visible = dead and not downed
		if camera and downed ~= cursorHeld then
			cursorHeld = downed
			camera.setUiOpen(downed, "downed") -- the buttons need a free mouse
		end
		if downed then
			local waiting = player:GetAttribute("DownedChoice") == "wait"
			title.Text = Loc.t("death.downed")
			sub.Text = Loc.t(waiting and "downed.waiting" or "downed.choose", { s = reviveSeconds })
			waitBtn.Visible = not waiting
			if not wasDowned and input and input.device() == "gamepad" then
				GuiService.SelectedObject = waitBtn
			end
		elseif dead then
			title.Text = Loc.t("death.dead")
			local wait = math.max(0, respawnIn - (os.clock() - diedAt))
			sub.Text = Loc.t("coop.redeploy") .. (wait > 0 and string.format("  %ds", math.ceil(wait)) or "")
		end
		if
			wasDowned
			and not downed
			and GuiService.SelectedObject
			and GuiService.SelectedObject:IsDescendantOf(gui)
		then
			GuiService.SelectedObject = nil
		end
		wasDowned = downed
		local left = D.rejoinLeft()
		rejoinBtn.Visible = left > 0 and not downed and not dead
		if rejoinBtn.Visible then
			local text = Loc.t("rejoin.button", { s = math.ceil(left) })
			if rejoinBtn.Text ~= text then
				rejoinBtn.Text = text
			end
		end
	end))
end

return D
