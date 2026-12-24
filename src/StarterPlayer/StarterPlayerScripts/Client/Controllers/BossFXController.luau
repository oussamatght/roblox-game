--!strict
-- Presentation for region-boss mechanics (server stays authoritative; these are cues only): sonic cone wave +
-- disorientation blur/sway, ice shard spikes, freeze-zone discs, blizzard whiteout, tentacle columns, tidal surge
-- ring, Stalker reveal flash, Leviathan dive/surface splashes. Driven by Net "BossState" kinds and player attributes.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Net = require(Shared.Net.Client)
local Loc = require(Shared.Localization)

local FX = {}
FX.Deps = { "HUDController", "CameraController" }

local folder: Folder
local hud, cam: any

local ICE = Color3.fromRGB(175, 215, 240)
local WATER = Color3.fromRGB(60, 120, 130)

local function fxPart(
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat
	p.Shape = shape or Enum.PartType.Block
	p.Parent = folder
	return p
end

local function fade(p: BasePart, seconds: number, grow: Vector3?)
	local goal: { [string]: any } = { Transparency = 1 }
	if grow then
		goal.Size = grow
	end
	TweenService:Create(p, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
		:Play()
	task.delay(seconds + 0.05, function()
		p:Destroy()
	end)
end

local function ring(pos: Vector3, radius: number, color: Color3, seconds: number)
	local p = fxPart(
		Vector3.new(0.4, 2, 2),
		CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	p.Transparency = 0.3
	fade(p, seconds, Vector3.new(0.4, radius * 2, radius * 2))
end

local function near(pos: Vector3, r: number): boolean
	local c = Workspace.CurrentCamera
	return c ~= nil and (c.CFrame.Position - pos).Magnitude < r
end

local HANDLERS: { [string]: (...any) -> () } = {
	sonicWarn = function(pos: Vector3)
		ring(pos + Vector3.new(0, 3, 0), 6, Color3.fromRGB(255, 120, 120), 1.1)
	end,
	sonic = function(origin: Vector3, look: Vector3)
		-- expanding translucent cone made of three widening slabs
		for i = 1, 3 do
			task.delay(i * 0.06, function()
				local d = i * 18
				local p = fxPart(
					Vector3.new(4, 4, 2),
					CFrame.lookAt(origin + look * d, origin + look * (d + 1)),
					Color3.fromRGB(255, 200, 200),
					Enum.Material.ForceField
				)
				fade(p, 0.5, Vector3.new(d * 1.3, d * 0.6, 3))
			end)
		end
		if near(origin, 90) then
			cam.addShake(0.6)
		end
	end,
	shatter = function(pos: Vector3)
		if near(pos, 90) then
			hud.toast(Loc.t("boss.shatter.warn"), Color3.fromRGB(255, 180, 120))
		end
	end,
	shard = function(pos: Vector3)
		for k = 1, 4 do
			local a = k / 4 * math.pi * 2
			local p = fxPart(
				Vector3.new(1, 6, 1),
				CFrame.new(pos + Vector3.new(math.cos(a), 2.5, math.sin(a)))
					* CFrame.Angles(math.cos(a) * 0.3, 0, math.sin(a) * 0.3),
				ICE,
				Enum.Material.Ice
			)
			fade(p, 1.6)
		end
		if near(pos, 40) then
			cam.addShake(0.25)
		end
	end,
	freezeZone = function(pos: Vector3, radius: number, seconds: number)
		local p = fxPart(
			Vector3.new(0.3, radius * 2, radius * 2),
			CFrame.new(pos + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			ICE,
			Enum.Material.Ice,
			Enum.PartType.Cylinder
		)
		p.Transparency = 0.35
		task.delay(seconds - 1, function()
			fade(p, 1)
		end)
	end,
	blizzard = function(pos: Vector3, seconds: number)
		if not near(pos, 160) then
			return
		end
		Workspace:SetAttribute("Blizzard", true)
		hud.toast(Loc.t("boss.blizzard"), ICE)
		local atm = Lighting:FindFirstChildOfClass("Atmosphere")
		if atm then
			local before = atm.Density
			TweenService:Create(atm, TweenInfo.new(1), { Density = math.min(before + 0.3, 0.9) }):Play()
			task.delay(seconds, function()
				TweenService:Create(atm, TweenInfo.new(2), { Density = before }):Play()
			end)
		end
		task.delay(seconds, function()
			Workspace:SetAttribute("Blizzard", nil)
		end)
	end,
	tentacle = function(pos: Vector3)
		-- cylinders extend along X, so roll 90 degrees to stand the tentacle upright
		local p = fxPart(
			Vector3.new(14, 2.2, 2.2),
			CFrame.new(pos + Vector3.new(0, 7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(50, 70, 60),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		fade(p, 1.2)
		ring(pos, 5, WATER, 0.6)
	end,
	surgeWarn = function(pos: Vector3)
		ring(pos, 10, WATER, 1.5)
	end,
	surge = function(pos: Vector3)
		ring(pos + Vector3.new(0, 1.5, 0), 45, WATER, 0.8)
		if near(pos, 60) then
			cam.addShake(0.8)
		end
	end,
	submerge = function(pos: Vector3)
		ring(pos, 14, WATER, 1)
		if near(pos, 140) then
			hud.toast(Loc.t("boss.submerged"), WATER)
		end
	end,
	surface = function(pos: Vector3)
		ring(pos, 16, WATER, 0.8)
		if near(pos, 60) then
			cam.addShake(0.9)
		end
	end,
	revealed = function(pos: Vector3)
		local p = fxPart(
			Vector3.new(6, 6, 6),
			CFrame.new(pos + Vector3.new(0, 3, 0)),
			Color3.fromRGB(230, 240, 255),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		p.Transparency = 0.4
		fade(p, 0.4, Vector3.new(14, 14, 14))
		if near(pos, 60) then
			hud.toast(Loc.t("boss.revealed"), Color3.fromRGB(230, 240, 255))
		end
	end,
	stalkWarn = function(pos: Vector3)
		if near(pos, 12) then
			cam.addShake(0.2) -- only the prey feels it coming
		end
	end,
	howl = function(pos: Vector3)
		if near(pos, 150) then
			cam.addShake(0.3)
		end
	end,
	overload = function(pos: Vector3)
		ring(pos + Vector3.new(0, 2, 0), 30, Color3.fromRGB(90, 200, 220), 1)
	end,
	-- Phase E20: the boss is spent after a full rotation and takes extra damage for a moment
	exposed = function(pos: Vector3)
		ring(pos, 12, Color3.fromRGB(120, 255, 150), 0.8)
		if near(pos, 150) then
			hud.toast(Loc.t("boss.exposed"), Color3.fromRGB(120, 255, 150))
		end
	end,
	-- existing boss kinds now get cues too
	slam = function(pos: Vector3)
		ring(pos, 26, Color3.fromRGB(200, 170, 140), 0.6)
		if near(pos, 50) then
			cam.addShake(0.8)
		end
	end,
	vent = function(pos: Vector3)
		local p = fxPart(
			Vector3.new(14, 3, 3),
			CFrame.new(pos + Vector3.new(0, 7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(255, 120, 40),
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		)
		p.Transparency = 0.25
		fade(p, 0.7, Vector3.new(18, 6, 6))
	end,
}

-- Phase E55: dust ring under the foot of a heavy boss (ZombieAnimController)
function FX.dust(pos: Vector3, radius: number)
	local p = fxPart(
		Vector3.new(0.5, radius, radius),
		CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(120, 108, 92),
		Enum.Material.Sand,
		Enum.PartType.Cylinder
	)
	p.Transparency = 0.55
	fade(p, 0.55, Vector3.new(0.3, radius * 2.4, radius * 2.4))
end

function FX:Init(all)
	hud, cam = all.HUDController, all.CameraController
	folder = Instance.new("Folder")
	folder.Name = "BossFX"
	folder.Parent = Workspace
end

function FX:Start()
	local player = Players.LocalPlayer
	Net.on("BossState", function(kind: string, ...)
		local h = HANDLERS[kind]
		if h then
			h(...)
		end
	end)
	-- disorientation (Screamer): blur + slow camera sway while the server-set timer runs
	local blur = Instance.new("BlurEffect")
	blur.Size = 0
	blur.Parent = Lighting
	local t = 0
	RunService:BindToRenderStep(
		"BossDisorient",
		Enum.RenderPriority.Camera.Value + 2,
		Profile.wrap("C/BossFX", function(dt)
			local untilT = player:GetAttribute("Disoriented")
			local on = typeof(untilT) == "number"
			blur.Size += ((on and 10 or 0) - blur.Size) * math.min(dt * 6, 1)
			if on then
				t += dt
				local c = Workspace.CurrentCamera
				if c then
					c.CFrame *= CFrame.Angles(0, 0, math.sin(t * 2.2) * 0.04)
				end
			end
		end)
	)
end

return FX
