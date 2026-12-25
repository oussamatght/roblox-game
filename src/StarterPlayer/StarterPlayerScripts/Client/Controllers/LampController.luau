--!strict
-- Phase E50 (owner: "add a lamp with infinite battery I can hold"): the lantern in the left hand in first person. It
-- follows the same switch as the flashlight ([L] / the light button). It swings as you walk and turn, and drops out of
-- the way while you reload or aim, because that hand is needed (ViewmodelController.lampAmount). The light itself is on
-- the server's lantern in the character's hand (StanceService), so other players see it as well.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Profile = require(Shared.Util.Profile)
local Spring = require(ReplicatedStorage.Shared.Logic.Spring)

local LC = {}
LC.Deps = { "ViewmodelController", "CameraController" }

local me = Players.LocalPlayer
local vm, camera: any
local model: Model? = nil
local swing = Spring.new(60, 6, Vector3.zero)
local lastYaw, walkT = 0, 0

function LC:Init(all)
	vm, camera = all.ViewmodelController, all.CameraController
end

local function build(): Model?
	local src = ReplicatedStorage:FindFirstChild("HandLampModel")
	if not src or not src:IsA("BasePart") then
		return nil
	end
	local cfg = Config.get("Balance").flashlight.lamp
	local m = Instance.new("Model")
	m.Name = "LampView"
	-- the hand is the origin: the lantern hangs under the fist
	local lamp = src:Clone()
	lamp.Name = "Lamp"
	lamp.Size = src.Size * cfg.scale
	lamp.CFrame = CFrame.new(0, -lamp.Size.Y * 0.47, 0)
	lamp.Anchored = true
	lamp.Parent = m
	local flame = Instance.new("Part")
	flame.Name, flame.Shape, flame.Material = "Flame", Enum.PartType.Ball, Enum.Material.Neon
	flame.Color = Color3.fromRGB(cfg.color[1], cfg.color[2], cfg.color[3])
	flame.Size = Vector3.one * lamp.Size.Y * 0.2
	flame.Anchored, flame.CanCollide, flame.CanQuery, flame.CanTouch, flame.CastShadow =
		true, false, false, false, false
	flame.Parent = m
	local glow = Instance.new("PointLight")
	glow.Range, glow.Brightness = 5, 0.9
	glow.Color = Color3.fromRGB(cfg.color[1], cfg.color[2], cfg.color[3])
	glow.Parent = lamp
	-- the fist closes around the handle; the arm comes in from the lower left
	-- E53: from the side, so the 3D arm does not fill the left of the screen
	vm.buildArm(m, -1, Vector3.new(-1.7, -1.25, 0.25), Vector3.zero, -Vector3.zAxis, Vector3.yAxis)
	local root = Instance.new("Part")
	root.Name, root.Transparency, root.Size = "Root", 1, Vector3.new(0.1, 0.1, 0.1)
	root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch = true, false, false, false
	root.CFrame = CFrame.identity
	root.Parent = m
	m.PrimaryPart = root
	return m
end

local function update(dt: number)
	local cam = Workspace.CurrentCamera
	local char = me.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local on = me:GetAttribute("FlashlightOn") == true
		and cam ~= nil
		and hum ~= nil
		and hum.SeatPart == nil
		and hum.Health > 0
		and not camera.isOverridden()
		and not camera.isThird()
		and me:GetAttribute("Carrying") == nil
		and vm.hasWeapon()
	local w = if on then vm.lampAmount() else 0
	-- our own server lantern is only for the others
	local own = char and char:FindFirstChild("HandLamp") :: BasePart?
	local shown = if camera.isThird() then 0 else 1
	if own and own.LocalTransparencyModifier ~= shown then
		own.LocalTransparencyModifier = shown
		local f = own:FindFirstChild("Flame") :: BasePart?
		if f then
			f.LocalTransparencyModifier = shown
		end
	end
	if w < 0.02 then
		if model then
			model.Parent = nil
		end
		return
	end
	local m = model
	if not m then
		m = build()
		model = m
		if not m then
			return
		end
	end
	local v = m :: Model
	if v.Parent ~= cam then
		v.Parent = cam
	end
	local cfg = Config.get("Balance").flashlight.lamp
	local cf = (cam :: Camera).CFrame
	local yaw = math.atan2(-cf.LookVector.X, -cf.LookVector.Z)
	local turn = math.atan2(math.sin(yaw - lastYaw), math.cos(yaw - lastYaw))
	lastYaw = yaw
	local speed = (hum :: Humanoid).MoveDirection.Magnitude * (hum :: Humanoid).WalkSpeed
	walkT += dt * (4 + speed * 0.4) * (if speed > 0.1 then 1 else 0.25)
	local amt = if speed > 0.1 then 1 else 0.25
	swing:impulse(Vector3.new(0, 0, turn * 3))
	local s = swing:step(dt)
	local bob = Vector3.new(math.sin(walkT) * 0.03, math.abs(math.cos(walkT)) * 0.035, 0) * amt
	local at = Vector3.new(cfg.pos[1], cfg.pos[2] + (1 - w) * cfg.lowered, cfg.pos[3])
	v:PivotTo(cf * CFrame.new(at + bob))
	-- the lantern itself hangs: it stays upright and swings from the hand
	local lamp = v:FindFirstChild("Lamp") :: BasePart
	local hand = cf * CFrame.new(at + bob)
	local pitch = math.asin(math.clamp(cf.LookVector.Y, -1, 1))
	lamp.CFrame = hand
		* CFrame.Angles(-pitch * 0.8 + math.sin(walkT) * 0.07 * amt, 0, math.clamp(s.Z, -0.7, 0.7))
		* CFrame.new(0, -lamp.Size.Y * 0.47, 0)
	local flame = v:FindFirstChild("Flame") :: BasePart
	flame.CFrame = lamp.CFrame * CFrame.new(0, -lamp.Size.Y * 0.12, 0)
	flame.Transparency = 0.15 + math.noise(walkT * 3, os.clock() * 4) * 0.2
end

function LC:Start()
	RunService:BindToRenderStep(
		"EchoLamp",
		Enum.RenderPriority.Camera.Value + 3,
		Profile.wrap("C/Lamp", update)
	)
end

return LC
