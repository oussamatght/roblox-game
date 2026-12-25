--!strict
-- H6: every player's body really holds its gun: the arms reach for the grip and the barrel (two-bone reach, on this
-- machine only) and, for the own body in third person, the gun points where the crosshair is. The lantern hangs from
-- the left hand. Works with both kinds of avatar joints (Motor6D and AnimationConstraint).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local GunHold = require(Shared.Logic.GunHold)
local Profile = require(Shared.Util.Profile)

local BH = {}
BH.Deps = { "CameraController" }

type Joint = { object: any, a0: CFrame, a1: CFrame, parent: BasePart }
type Arm = { shoulder: Joint, elbow: Joint, wrist: Joint, upper: number, lower: number, side: number }
type Rig = {
	character: Model,
	hum: Humanoid,
	torso: BasePart,
	right: Arm,
	left: Arm,
	weapon: Instance?,
	pose: string,
	fore: Vector3?,
	c0: CFrame,
	w: number,
	leftW: number,
	up: number,
}

local camera: any
local me = Players.LocalPlayer
local CFG = Config.get("ThirdPerson").hold
local ARMS = Config.get("Viewmodel").arms
local rigs: { [Player]: Rig } = {}

function BH:Init(all)
	camera = all.CameraController
end

local function v3(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function joint(part: Instance?, name: string): Joint?
	local o = part and part:FindFirstChild(name)
	if o and o:IsA("Motor6D") and o.Part0 then
		return { object = o, a0 = o.C0, a1 = o.C1, parent = o.Part0 }
	end
	if o and o:IsA("AnimationConstraint") then
		local a, b = o.Attachment0, o.Attachment1
		if a and b and a.Parent and a.Parent:IsA("BasePart") then
			return { object = o, a0 = a.CFrame, a1 = b.CFrame, parent = a.Parent }
		end
	end
	return nil
end

local function arm(char: Model, name: string): Arm?
	local s = joint(char:FindFirstChild(name .. "UpperArm"), name .. "Shoulder")
	local e = joint(char:FindFirstChild(name .. "LowerArm"), name .. "Elbow")
	local w = joint(char:FindFirstChild(name .. "Hand"), name .. "Wrist")
	if not s or not e or not w then
		return nil
	end
	return {
		shoulder = s,
		elbow = e,
		wrist = w,
		upper = (e.a0.Position - s.a1.Position).Magnitude,
		lower = (w.a0.Position - e.a1.Position).Magnitude,
		side = if name == "Right" then 1 else -1,
	}
end

local function build(char: Model): Rig?
	local hum = char:FindFirstChildOfClass("Humanoid")
	local torso = char:FindFirstChild("UpperTorso")
	local r, l = arm(char, "Right"), arm(char, "Left")
	if not hum or not torso or not torso:IsA("BasePart") or not r or not l then
		return nil
	end
	return {
		character = char,
		hum = hum,
		torso = torso,
		right = r,
		left = l,
		weapon = nil,
		pose = "ready",
		fore = nil,
		c0 = CFrame.identity,
		w = 0,
		leftW = 0,
		up = 0,
	}
end

-- reads the gun once: what it is and where the other hand goes
local function readGun(rig: Rig, gun: Instance?)
	rig.weapon, rig.fore = gun, nil
	local root = gun and gun:IsA("Model") and gun.PrimaryPart
	local hold = root and root:FindFirstChild("Hold")
	if not gun or not root or not hold or not hold:IsA("Weld") then
		rig.weapon = nil
		return
	end
	rig.c0 = hold.C0
	local kind = gun:GetAttribute("Hold")
	rig.pose = if type(kind) == "string" then kind else "rifle"
	if rig.pose == "rifle" then
		for _, name in ARMS.foreParts do
			local p = gun:FindFirstChild(name, true)
			if p and p:IsA("BasePart") then
				local at = root.CFrame:PointToObjectSpace(p.Position)
				rig.fore = at - Vector3.new(0, math.min(p.Size.X, p.Size.Y, p.Size.Z) / 2, 0)
				break
			end
		end
	end
end

-- puts one arm so that its hand is at `hand`; w blends from the walking animation
local function place(a: Arm, torso: CFrame, facing: CFrame, hand: CFrame, w: number)
	local from = torso * a.shoulder.a0.Position
	local pole = facing:VectorToWorldSpace(v3(CFG.elbow) * Vector3.new(a.side, 1, -1))
	local elbowAt, wristAt =
		GunHold.reach(from, hand * a.wrist.a1.Position, a.upper, a.lower, pole, CFG.reach)
	local front = facing.UpVector + facing.LookVector
	local up = GunHold.limb(elbowAt - from, front)
	local upperCF = up + (from - up * a.shoulder.a1.Position)
	local lo = GunHold.limb(wristAt - elbowAt, front)
	local lowerCF = lo + (elbowAt - lo * a.elbow.a1.Position)
	local handCF = hand.Rotation + (wristAt - hand.Rotation * a.wrist.a1.Position)
	for _, j in
		{
			{ a.shoulder, torso, upperCF },
			{ a.elbow, upperCF, lowerCF },
			{ a.wrist, lowerCF, handCF },
		} :: { { any } }
	do
		local info = j[1] :: Joint
		local goal = GunHold.joint(j[2], info.a0, info.a1, j[3])
		info.object.Transform = info.object.Transform:Lerp(goal, w)
	end
	return handCF
end

local function pose(player: Player, rig: Rig, dt: number)
	local char = rig.character
	local gun = char:FindFirstChild("HeldWeapon")
	if gun ~= rig.weapon then
		readGun(rig, gun)
	end
	local lamp = char:FindFirstChild("HandLamp")
	local free = rig.hum.Health > 0
		and rig.hum.SeatPart == nil
		and not player:GetAttribute("Downed")
		and not player:GetAttribute("Carrying")
		and not player:GetAttribute("Mount")
	local step = math.min(1, CFG.blend * dt)
	rig.w += ((if free and rig.weapon then 1 else 0) - rig.w) * step
	rig.leftW += ((if free and (lamp or (rig.weapon and rig.pose ~= "melee")) then 1 else 0) - rig.leftW) * step
	if rig.w < 0.02 and rig.leftW < 0.02 then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local look = root.CFrame.LookVector
	local up = 0
	if player == me then
		local _, dir = camera.aim()
		look = dir
		if camera.aimAmount() > 0.1 or os.clock() - camera.lastShot() < CFG.relax then
			up = 1
		end
	end
	rig.up += (up - rig.up) * step
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		return
	end
	local pitch =
		math.clamp(math.asin(math.clamp(look.Y, -1, 1)), -math.rad(CFG.maxPitch), math.rad(CFG.maxPitch))
	local level = CFrame.lookAt(Vector3.zero, flat)
	local facing = level * CFrame.Angles(pitch, 0, 0)
	local torso = rig.torso.CFrame
	local palm = Vector3.new(0, -CFG.palm, 0)
	local rightHand: CFrame? = nil
	if rig.weapon and rig.w > 0.02 then
		local a = rig.right
		local length = a.upper + a.lower
		local melee = rig.pose == "melee"
		local raised = if melee then 0 else rig.up
		local top = if rig.pose == "pistol" then CFG.pistol else CFG.aim
		local at = (if melee then v3(CFG.melee) else v3(CFG.ready)):Lerp(v3(top), raised)
		local frame = level:Lerp(facing, raised)
		local barrel = frame
			* CFrame.Angles(
				math.rad(if melee then 40 else CFG.readyPitch) * (1 - raised),
				math.rad(CFG.readyYaw) * (1 - raised),
				0
			)
		local turn = barrel * CFrame.Angles(math.rad(90), 0, 0)
		local goal = torso * a.shoulder.a0.Position
			+ frame:VectorToWorldSpace(Vector3.new(at.X, at.Y, -at.Z) * length)
		rightHand = place(a, torso, frame, turn + (goal - turn * palm), rig.w)
	end
	if rig.leftW > 0.02 then
		local a = rig.left
		if lamp then
			local at = v3(CFG.lamp)
			local hang = GunHold.limb(-Vector3.yAxis, level.LookVector)
			local goal = torso * a.shoulder.a0.Position
				+ level:VectorToWorldSpace(Vector3.new(at.X, at.Y, -at.Z) * (a.upper + a.lower))
			place(a, torso, level, hang + goal, rig.leftW)
		elseif rightHand then
			local gunCF = rightHand * rig.c0
			local turn = rightHand.Rotation
			-- a pistol is held with both hands around the grip
			local goal = if rig.fore
				then gunCF * rig.fore
				else rightHand * (palm + Vector3.new(-0.28, 0.1, 0.05))
			place(a, torso, facing, turn + (goal - turn * palm), rig.leftW)
		end
	end
end

function BH:Start()
	Players.PlayerRemoving:Connect(function(p)
		rigs[p] = nil
	end)
	-- after the animations of this frame, before physics
	RunService.PreSimulation:Connect(Profile.wrap("C/BodyHold", function(dt)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local rig: Rig? = rigs[p]
			if rig and rig.character ~= char then
				rigs[p], rig = nil, nil
			end
			if char and not rig then
				rig = build(char)
				if rig then
					rigs[p] = rig
				end
			end
			if
				rig
				and rig.torso.Parent
				and (rig.torso.Position - cam.CFrame.Position).Magnitude < CFG.range
				and (p ~= me or camera.isThird())
			then
				pose(p, rig, dt)
			end
		end
	end))
end

return BH
