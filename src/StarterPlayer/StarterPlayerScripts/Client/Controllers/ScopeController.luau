--!strict
-- Phase E30 (owner: "not just a sniper without a scope"): aiming with a magnified optic (4x, 8x, thermal, a sniper's
-- built-in scope: effective adsFov <= Config/Interface-free threshold below) looks THROUGH the scope: a round view with
-- a black surround, a reticle with mil marks and the optic's name, the gun off screen. Thermal optics also tint the
-- view. Presentation only; the zoom itself is the camera FOV set by WeaponController from the same effective stats.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Theme = require(Shared.UI.Theme)

local S = {}
S.Deps = { "WeaponController", "ViewmodelController" }

local weapon, vm: any
local ZOOMED = 0.5 -- effective adsFov at or under this = a magnified optic (4x scope is 0.4, red dot 0.9)
local SHOW_AT = 0.85 -- aim progress at which the view switches to the scope

function S:Init(all)
	weapon, vm = all.WeaponController, all.ViewmodelController
end

local function line(parent: Instance, size: UDim2, pos: UDim2, alpha: number?)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size, f.Position = size, pos
	f.BackgroundColor3, f.BorderSizePixel = Color3.new(0, 0, 0), 0
	f.BackgroundTransparency = alpha or 0
	f.Parent = parent
	return f
end

function S:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "ScopeView", true, false, 8 -- over the HUD (1-6), under status effects and screens
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- the round view: a transparent circle whose very thick outline blacks out the rest of the screen
	local lens = Instance.new("Frame")
	lens.Name = "Lens"
	lens.AnchorPoint, lens.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	lens.BackgroundTransparency = 1
	lens.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = lens
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Transparency = Color3.new(0, 0, 0), 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = lens
	local edge = Instance.new("UIStroke") -- a thin dark ring just inside, like the scope tube's edge
	edge.Color, edge.Transparency, edge.Thickness = Color3.fromRGB(30, 30, 30), 0.3, 6
	local ring = Instance.new("Frame")
	ring.AnchorPoint, ring.Position, ring.Size =
		Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	ring.BackgroundTransparency = 1
	ring.Parent = lens
	local rc = corner:Clone()
	rc.Parent = ring
	edge.Parent = ring
	-- reticle: thick outer posts, thin centre cross, mil marks
	for _, d in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local horizontal = d[2] == 0
		line(
			lens,
			if horizontal then UDim2.fromScale(0.32, 0.012) else UDim2.fromScale(0.012, 0.32),
			UDim2.fromScale(0.5 + d[1] * 0.34, 0.5 + d[2] * 0.34)
		)
	end
	line(lens, UDim2.new(0.36, 0, 0, 1), UDim2.fromScale(0.5, 0.5))
	line(lens, UDim2.new(0, 1, 0.36, 0), UDim2.fromScale(0.5, 0.5))
	for i = -4, 4 do
		if i ~= 0 then
			line(lens, UDim2.new(0, 2, 0, 9), UDim2.fromScale(0.5 + i * 0.04, 0.5), 0.1)
			line(lens, UDim2.new(0, 9, 0, 2), UDim2.fromScale(0.5, 0.5 + i * 0.04), 0.1)
		end
	end
	local dot = line(lens, UDim2.fromOffset(4, 4), UDim2.fromScale(0.5, 0.5))
	dot.BackgroundColor3 = Color3.fromRGB(255, 50, 40)
	local name = Instance.new("TextLabel")
	name.AnchorPoint, name.Position, name.Size =
		Vector2.new(0.5, 0), UDim2.new(0.5, 0, 1, 14), UDim2.fromOffset(300, 24)
	name.BackgroundTransparency = 1
	name.Font, name.TextSize, name.TextColor3 = Theme.font(true), 16, Theme.Color.Amber
	name.Parent = lens

	local thermal: ColorCorrectionEffect? = nil
	local shown = false
	local hidden: { ScreenGui } = {}
	local function set(on: boolean, cfg: any?)
		if on == shown then
			return
		end
		shown = on
		gui.Enabled = on
		vm.setScoped(on)
		Players.LocalPlayer:SetAttribute("Scoped", on or nil) -- H6: a scope is always first person
		-- a clean sight picture: the HUD layers below the scope hide while looking through it, and come back after
		if on then
			for _, g in Players.LocalPlayer.PlayerGui:GetChildren() do
				if
					g:IsA("ScreenGui")
					and g ~= gui
					and g.Name ~= "TouchControls"
					and g.Enabled
					and g.DisplayOrder < gui.DisplayOrder
				then
					g.Enabled = false
					table.insert(hidden, g)
				end
			end
		else
			for _, g in hidden do
				if g.Parent then
					g.Enabled = true
				end
			end
			table.clear(hidden)
		end
		if on and cfg and cfg.thermal == 1 then
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "ScopeThermal"
			cc.Saturation, cc.Contrast, cc.Brightness = -1, 0.35, 0.05
			cc.TintColor = Color3.fromRGB(150, 255, 170)
			cc.Parent = Lighting
			thermal = cc
		elseif thermal then
			thermal:Destroy()
			thermal = nil
		end
	end

	RunService.RenderStepped:Connect(function()
		local me = Players.LocalPlayer
		local cam = Workspace.CurrentCamera
		local id = weapon.weaponId()
		local w = id and id ~= "" and Config.get("Weapons")[id]
		if
			not cam
			or not w
			or w.kind == "melee"
			or me:GetAttribute("Aiming") ~= true
			or me:GetAttribute("VehicleRole")
		then
			set(false)
			return
		end
		local cfg = weapon.cfg()
		if (cfg.adsFov or 1) > ZOOMED or vm.aimAmount() < SHOW_AT then
			set(false)
			return
		end
		local vp = cam.ViewportSize
		local d = math.floor(math.min(vp.X, vp.Y) * 0.92)
		lens.Size = UDim2.fromOffset(d, d)
		stroke.Thickness = math.ceil(math.max(vp.X, vp.Y)) -- covers everything outside the circle
		local att = cfg.optic and Config.get("Attachments")[cfg.optic]
		name.Text = if att then Loc.t(att.nameKey) else ""
		set(true, cfg)
	end)
end

return S
