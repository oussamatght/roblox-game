--!strict
-- Phase E41: carrying a vehicle supply crate (SupplyService). Shows the crate in your hands (first person), a hint line,
-- turns the vehicles' Refuel / Reload prompts on only while you carry one (with the right word for the crate), and
-- puts the crate away on the Drop key or when you pick a weapon slot.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)
local C = require(Shared.UI.Components)
local ItemModels = require(Shared.Models.ItemModels)
local Net = require(Shared.Net.Client)
local Profile = require(Shared.Util.Profile)

local SC = {}
SC.Deps = { "InputController" }

local input: any
local prompts: { [ProximityPrompt]: boolean } = {}
local state: any = nil
SC.state = function(): any
	return state
end

function SC:Init(all)
	input = all.InputController
end

local function carrying(): string?
	local id = Players.LocalPlayer:GetAttribute("Carrying")
	return if type(id) == "string" then id else nil
end

local function watchPrompt(p: Instance)
	if p:IsA("ProximityPrompt") and p.Name == "SupplyPrompt" then
		prompts[p] = true
		p.Enabled = carrying() ~= nil
		-- the Reload key loads the crate (the Enter prompt keeps Interact); follows rebinding
		local k = input.keyFor("Reload")
		if k and (Enum.KeyCode :: any)[k] then
			p.KeyboardKeyCode = (Enum.KeyCode :: any)[k]
		end
		local pad = input.padFor("Reload")
		if pad and (Enum.KeyCode :: any)[pad] then
			p.GamepadKeyCode = (Enum.KeyCode :: any)[pad]
		end
		p.Destroying:Connect(function()
			prompts[p] = nil
		end)
	end
end

-- prompts only for someone with a crate in hand; the action word follows the crate (Refuel / Reload)
local function syncPrompts()
	local id = carrying()
	local crate = id and Config.get("Supplies").crates[id]
	local action = if crate and crate.kind == "fuel" then "supply.refuel" else "supply.reload"
	for p in prompts do
		p.Enabled = id ~= nil
		local att = p.Parent
		if att and id then
			att:SetAttribute("ActionKey", action) -- local only; InteractController localizes it
		end
	end
end

function SC.carry(id: string?)
	task.spawn(function()
		Net.invoke("SupplyCarry", id)
	end)
end

function SC:Start()
	local player = Players.LocalPlayer
	local vehicles = Workspace:WaitForChild("Vehicles", 30)
	if vehicles then
		for _, d in vehicles:GetDescendants() do
			watchPrompt(d)
		end
		vehicles.DescendantAdded:Connect(watchPrompt)
	end
	task.spawn(function()
		state = Net.invoke("SupplyState")
	end)
	Net.on("SupplyChanged", function(s: any)
		state = s
	end)

	-- hint line above the hotbar
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "SupplyHint", false, 6
	gui.Parent = player:WaitForChild("PlayerGui")
	local hint = C.label(gui, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -120),
		Size = UDim2.new(0.8, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Color.Amber,
		TextStrokeTransparency = 0.4,
		Visible = false,
	})

	-- first-person copy of the crate in front of the camera (the world copy is welded to the hand by the server)
	local view: Model? = nil
	local viewId: string? = nil
	local function setView(id: string?)
		if view then
			view:Destroy()
			view = nil
		end
		viewId = id
		if id then
			local m = ItemModels.forItem("supply", id)
			if m then
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CastShadow = false
					end
				end
				m.Name = "HeldSupply"
				m:ScaleTo(0.6) -- small in the corner of the view, not blocking the aim point
				view = m
			end
		end
	end

	local function refresh()
		local id = carrying()
		syncPrompts()
		if id ~= viewId then
			setView(id)
		end
		local crate = id and Config.get("Supplies").crates[id]
		hint.Visible = crate ~= nil
		if crate and id then
			local kind = Config.get("Supplies").kinds[crate.kind]
			hint.Text = Loc.t("supply.hint", {
				name = crate.nameKey,
				n = player:GetAttribute("CarryLeft") or crate.amount,
				unit = kind.unitKey,
				drop = input.label("DropWeapon"),
			})
		end
	end
	player:GetAttributeChangedSignal("Carrying"):Connect(refresh)
	player:GetAttributeChangedSignal("CarryLeft"):Connect(refresh)
	refresh()

	-- X puts the crate away; picking a weapon slot does too (and the weapon comes back)
	input.ActionBegan:Connect(function(a: string)
		if not carrying() then
			return
		end
		if a == "DropWeapon" or string.match(a, "^Slot%d$") or a == "NextWeapon" or a == "PrevWeapon" then
			SC.carry(nil)
		end
	end)

	RunService.RenderStepped:Connect(Profile.wrap("C/Supply", function()
		local m = view
		local cam = Workspace.CurrentCamera
		if not m or not cam then
			return
		end
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local show = hum ~= nil and hum.Health > 0 and hum.SeatPart == nil
		local want = if show then cam else nil
		if m.Parent ~= want then
			m.Parent = want
		end
		if show then
			m:PivotTo(cam.CFrame * CFrame.new(1.3, -1.6, -3.4) * CFrame.Angles(math.rad(8), math.rad(-20), 0))
		end
	end))
end

return SC
