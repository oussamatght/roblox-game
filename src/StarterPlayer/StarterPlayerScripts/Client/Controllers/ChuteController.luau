--!strict
-- Phase E69: flies the parachute (Config/Thrills.chute). It opens by itself when the player falls fast from high up, so it
-- needs no key and works on a phone; the move keys steer, jump lets go. The server allows it and shows the canopy
-- (ChuteService, player attribute "Chute").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Logic = require(Shared.Logic.Thrills)
local Net = require(Shared.Net.Client)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)

local CC = {}
CC.Deps = {}
local conns: { RBXScriptConnection } = {}

function CC:Start()
	local player = Players.LocalPlayer
	local cfg = Config.get("Thrills").chute
	local params = RaycastParams.new()
	params.IgnoreWater = false
	local function height(root: BasePart): number
		params.FilterDescendantsInstances = { player.Character :: Instance }
		local hit = Workspace:Raycast(root.Position, Vector3.new(0, -300, 0), params)
		return if hit then hit.Distance - 3 else 300
	end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "ChuteHint", false, 11
	gui.Parent = player:WaitForChild("PlayerGui")
	local label = C.label(gui, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -206),
		Size = UDim2.fromOffset(460, 24),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = Theme.size(16),
		Font = Theme.font(true),
		TextStrokeTransparency = 0.3,
		Visible = false,
	})
	local nextTry, openedAt, flat = 0, 0, Vector3.zero
	local wasOpen = false
	table.insert(
		conns,
		RunService.Heartbeat:Connect(function(dt: number)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local open = player:GetAttribute("Chute") == true
			if open ~= wasOpen then
				wasOpen = open
				openedAt = os.clock()
				label.Visible = open
				label.Text = Loc.t("thrill.chute.hint")
				if open and root then
					flat = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
				elseif not open then
					nextTry = os.clock() + cfg.again
				end
			end
			if not root or not hum or hum.Health <= 0 then
				return
			end
			local vel = root.AssemblyLinearVelocity
			if open then
				local want = hum.MoveDirection * cfg.glide
				if want.Magnitude < 1 then
					local look = (root.CFrame.LookVector * Vector3.new(1, 0, 1))
					want = if look.Magnitude > 0.1 then look.Unit * cfg.drift else Vector3.zero
				end
				local k = 1 - math.exp(-cfg.turn * dt)
				flat = flat:Lerp(want, k)
				local down = vel.Y + (-cfg.sink - vel.Y) * (1 - math.exp(-6 * dt))
				-- what gravity takes away in the next step is given back, else the fall stays three times too fast
				root.AssemblyLinearVelocity = Vector3.new(flat.X, down + Workspace.Gravity * dt, flat.Z)
			elseif
				vel.Y < -cfg.minFall
				and os.clock() >= nextTry
				and hum:GetState() == Enum.HumanoidStateType.Freefall
				and not player:GetAttribute("Zip")
				and not player:GetAttribute("VehicleRole")
				and Logic.opens(cfg, height(root), -vel.Y)
			then
				nextTry = os.clock() + 0.6
				Net.fire("Chute", true)
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.JumpRequest:Connect(function()
			if player:GetAttribute("Chute") and os.clock() - openedAt > 0.8 then
				openedAt = os.clock()
				Net.fire("Chute", false)
			end
		end)
	)
end

function CC:Destroy()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
end

return CC
