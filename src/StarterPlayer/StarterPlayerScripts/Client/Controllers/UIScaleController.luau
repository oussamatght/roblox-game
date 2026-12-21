--!strict
-- Phase E12: UI scaling. Computes the scale from the viewport (Logic/Interface.scale) times the player's "uiScale"
-- setting, then gives every pixel-sized top-level widget of our ScreenGuis an AutoScale UIScale (it scales about its
-- anchor, so corner HUD widgets stay in their corners). Full-screen frames are left alone; UIController lays its
-- screens out on a virtual root instead. Roblox-owned GUIs (touch sticks, chat) are never touched.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Theme = require(Shared.UI.Theme)
local Interface = require(Shared.Logic.Interface)

local U = {}
U.Deps = { "SettingsController" }
local settingsCtl: any
local skip: { [string]: boolean } = {}

function U:Init(all)
	settingsCtl = all.SettingsController
end

local function recompute()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	Theme.setScale(
		Interface.scale(cam.ViewportSize, settingsCtl.get("uiScale") or 1, Config.get("Interface").uiScale)
	)
end

local function consider(child: Instance)
	if
		child:IsA("GuiObject")
		and Interface.isOffsetSized(child.Size)
		and not child:GetAttribute("NoAutoScale")
	then
		Theme.applyScale(child)
	end
end

local function watchGui(g: Instance)
	if not g:IsA("ScreenGui") or skip[g.Name] or g:GetAttribute("NoAutoScale") then
		return
	end
	for _, c in g:GetChildren() do
		consider(c)
	end
	g.ChildAdded:Connect(function(c)
		task.defer(consider, c) -- builders set Size after parenting sometimes; look once it settles
	end)
end

-- number of AutoScale UIScales currently applied (debug overlay / tests)
function U.count(): number
	return #CollectionService:GetTagged("AutoScale")
end

function U:Start()
	for _, name in Config.get("Interface").uiScale.skip do
		skip[name] = true
	end
	Theme.ScaleChanged:Connect(function(s: number)
		for _, u in CollectionService:GetTagged("AutoScale") do
			(u :: UIScale).Scale = s
		end
		for _, g in CollectionService:GetTagged("VirtualRoot") do
			local base = g:GetAttribute("BaseSize")
			if typeof(base) == "UDim2" and g:IsA("GuiObject") then
				g.Size = Interface.virtualSize(base, s)
			end
		end
	end)
	recompute()
	local function hookCamera()
		local cam = Workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(recompute)
		end
		recompute()
	end
	hookCamera()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCamera)
	settingsCtl.Changed:Connect(function(key: string)
		if key == "uiScale" then
			recompute()
		end
	end)
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, g in pg:GetChildren() do
		watchGui(g)
	end
	pg.ChildAdded:Connect(watchGui)
end

return U
