--!strict
-- First-person viewmodel: weapon + arms, hip/ADS offsets, mouse sway, walk bob, recoil spring, reload/equip/inspect motion.
-- Phase E19: motion comes from keyframed clips per weapon class (Config/ViewmodelAnim, Logic/VMAnim): equip, reload
-- and empty reload (the support arm drops to the belt and comes back with a fresh magazine or shell), inspect, the
-- pump / bolt after a shot, knife slashes and stabs, and a sprint carry per class that blends in and out.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Profile = require(ReplicatedStorage.Shared.Util.Profile)
local Spring = require(ReplicatedStorage.Shared.Logic.Spring)
local Config = require(ReplicatedStorage.Shared.Config)
local MeshTint = require(ReplicatedStorage.Shared.Util.MeshTint)
local VMAnim = require(ReplicatedStorage.Shared.Logic.VMAnim)
local GunFeel = require(ReplicatedStorage.Shared.Logic.GunFeel)
local Debris = game:GetService("Debris")
local ContentProvider = game:GetService("ContentProvider")

local VM = {}
VM.Deps = { "CameraController" }
local camera: any = nil

local lampW, leftGone = 0, 0 -- E50 hand lamp

function VM:Init(all)
	camera = all.CameraController
end

local model: Model? = nil
local current: Model? = nil -- the prefab on screen, re-posed when the base FOV or window shape changes
local solvedFov, solvedAspect = 0, 0
local muzzle: Attachment? = nil
local sway = Spring.new(90, 14, Vector3.zero)
local recoil = Spring.new(160, 15, Vector3.zero) -- x = pitch, y = up, z = back
local aim = 0
local scoped = false -- E30: looking through a magnified scope (ScopeController): the gun leaves the screen
local bobT = 0
-- E53 body motion the gun answers to (Logic/GunFeel)
local body = { side = 0, ahead = 0, fall = 0, walk = 0, air = false }
local sprinting = false
-- E19 animation state
local VA = Config.get("ViewmodelAnim")
type Clip = {
	keys: { any },
	start: number,
	length: number,
	delay: number,
	beats: { any }?, -- E53: moments that jolt the gun
	drop: boolean?, -- the old magazine falls out
	at: number, -- progress of the last frame
}
local mainClip: Clip? = nil -- equip / reload / inspect / melee swing
local actionClip: Clip? = nil -- pump / bolt after a shot
local animSet = "rifle"
local hasAction = false
local fireRpm = 600
local sprintW = 0
local meleeIndex, lastSwing = 0, 0
local leftParts: { BasePart } = {}
local leftRel: { CFrame } = {}
local leftShoulder = Vector3.zero
local leftRig: any = nil -- E53: 3D support arm: re-aimed every frame from a shoulder that stays with the body
local leftHandAt = Vector3.zero
local magPart: BasePart? = nil

-- Phase E14: hold pose, arms and colours come from Config/Viewmodel (see its header for the coordinate frame).
local VCFG = Config.get("Viewmodel")
local function v3(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end
local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end
local HOLD, ARMS, LOOK, CLASSES, MELEE = VCFG.hold, VCFG.arms, VCFG.look, VCFG.classes, VCFG.melee

-- E14b: solve the hip pose so two points on the barrel line (`g` right above the grip, and the muzzle `mz`, root
-- space) land on the class's screen points. `g` sits gripDepth in front of the eye on its screen ray; the muzzle is
-- found on its own ray at the true distance; the gun is turned so the barrel runs along that line, canted by hipRoll.
-- Screen rays use the player's base field of view, not the camera's current one: the menu and cutscene cameras
-- (and aiming) change FieldOfView, and a pose solved then came out a different size every deploy.
local function solveHip(vp: Vector2, fov: number, cls: any, g: Vector3, mz: Vector3): CFrame?
	if vp.X < 2 or vp.Y < 2 then
		return nil
	end
	local tanV = math.tan(math.rad(fov) / 2)
	local aspect = vp.X / vp.Y
	local function ray(sp: { number }): Vector3
		return Vector3.new((sp[1] * 2 - 1) * tanV * aspect, (1 - sp[2] * 2) * tanV, -1).Unit
	end
	local r1, r2 = ray(cls.bore), ray(cls.muzzle)
	local p1 = r1 * (cls.gripDepth / math.max(-r1.Z, 0.05))
	local v = mz - g
	local len = v.Magnitude
	if len < 0.05 then
		return nil
	end
	local b = r2:Dot(p1)
	local disc = b * b - p1:Dot(p1) + len * len
	local t2 = b + math.sqrt(math.max(disc, 0))
	local dir = (r2 * t2 - p1).Unit
	local f = v.Unit
	local u = (Vector3.yAxis - f * f:Dot(Vector3.yAxis)).Unit
	local up0 = CFrame.fromAxisAngle(dir, math.rad(HOLD.hipRoll)) * Vector3.yAxis
	local U = (up0 - dir * dir:Dot(up0)).Unit
	local from = CFrame.fromMatrix(Vector3.zero, f, u, f:Cross(u))
	local to = CFrame.fromMatrix(Vector3.zero, dir, U, dir:Cross(U))
	return CFrame.new(p1) * (to * from:Inverse()) * CFrame.new(-g)
end
local SLEEVE, SLEEVE_SHADE = rgb(LOOK.sleeve), rgb(LOOK.sleeveShade)
local GLOVE, KNUCKLE = rgb(LOOK.glove), rgb(LOOK.gloveKnuckle)

-- receiver (weapon root) relative to the camera at hip and at ADS; set per weapon from its visible bounding box
local hipRoot = CFrame.new(0.65, -1.05, -1.35)
local adsRoot = CFrame.new(0, -0.62, -1.15)
local HAND = ARMS.hand :: number

local function newPart(parent: Instance, name: string, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless =
		true, false, false, false, false, true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- a round sleeve segment from a to b (cylinders run along their X axis)
local function sleeve(parent: Instance, name: string, a: Vector3, b: Vector3, d: number, color: Color3)
	local p = newPart(parent, name, Enum.PartType.Cylinder)
	p.Size = Vector3.new((b - a).Magnitude, d, d)
	p.Color, p.Material = color, Enum.Material.Fabric
	p.CFrame = CFrame.lookAt((a + b) * 0.5, b) * CFrame.Angles(0, math.rad(90), 0)
end

local function joint(parent: Instance, name: string, at: Vector3, d: number, color: Color3)
	local p = newPart(parent, name, Enum.PartType.Ball)
	p.Size = Vector3.new(d, d, d)
	p.Color, p.Material = color, Enum.Material.Fabric
	p.CFrame = CFrame.new(at)
end

-- gloved hand wrapped around a bar running along `along` at `at`; `side` = +1 right hand, -1 left hand
local function glove(parent: Instance, name: string, at: Vector3, along: Vector3, up: Vector3, side: number)
	local right = along:Cross(up).Unit
	local frame = CFrame.fromMatrix(at, right, up, -along)
	-- palm on the outer side of the bar, fingers curling under it, thumb over the top
	local palm = newPart(parent, name)
	local k = HAND
	palm.Size = Vector3.new(0.14, 0.34, 0.36) * k
	palm.Color, palm.Material = GLOVE, Enum.Material.Fabric
	palm.CFrame = frame * CFrame.new(0.17 * side * k, -0.02 * k, 0)
	for f = 0, 3 do
		local finger = newPart(parent, name .. "Finger" .. f)
		finger.Size = Vector3.new(0.3, 0.08, 0.08) * k
		finger.Color, finger.Material = f % 2 == 0 and GLOVE or KNUCKLE, Enum.Material.Fabric
		finger.CFrame = frame * CFrame.new(0.02 * side * k, -0.15 * k, (-0.13 + f * 0.085) * k)
	end
	local thumb = newPart(parent, name .. "Thumb")
	thumb.Size = Vector3.new(0.26, 0.08, 0.08) * k
	thumb.Color, thumb.Material = GLOVE, Enum.Material.Fabric
	thumb.CFrame = frame
		* CFrame.new(-0.02 * side * k, 0.14 * k, -0.08 * k)
		* CFrame.Angles(0, math.rad(20 * side), 0)
	return palm
end

-- E53: the 3D forearm with its gloved hand closed around the grip (right) or under the handguard (left), and a sleeve on
-- to the off-screen shoulder. False while the model has not arrived from the server (the simple arm is drawn then).
type ArmRig = { mesh: BasePart, sleeve: BasePart?, side: number }
local lastRig: ArmRig? = nil -- the arm built last

-- where the forearm and the sleeve go for a hand and a shoulder in the same space
local function meshPose(
	side: number,
	shoulder: Vector3,
	hand: Vector3,
	along: Vector3,
	up: Vector3
): (CFrame?, CFrame?)
	local cfg = ARMS.mesh
	local dir = (hand - shoulder).Unit
	-- the palm faces the gun: from the right for the firing hand, from below for the support hand
	local back
	if side > 0 then
		local right = along:Cross(up)
		back = right - dir * right:Dot(dir)
	else
		back = along:Cross(dir)
	end
	if back.Magnitude < 0.05 then
		return nil, nil
	end
	back = back.Unit
	local rot = CFrame.fromMatrix(Vector3.zero, dir:Cross(back), dir, back)
	local mesh = CFrame.new(hand) * rot * CFrame.new(-v3(cfg.grip) * cfg.length)
	local cut = mesh.Position - dir * (cfg.length * (0.5 - cfg.overlap))
	return mesh, CFrame.new(cut - dir * ARMS.reach * 0.5) * rot * CFrame.Angles(math.pi, 0, 0)
end

local function meshArm(
	parent: Model,
	tag: string,
	side: number,
	shoulder: Vector3,
	hand: Vector3,
	along: Vector3,
	up: Vector3
): boolean
	local src = ReplicatedStorage:FindFirstChild("HandArmModel")
	if not src or not src:IsA("BasePart") then
		return false
	end
	local cfg = ARMS.mesh
	local meshCF, sleeveCF = meshPose(side, shoulder, hand, along, up)
	if not meshCF or not sleeveCF then
		return false
	end
	local p = src:Clone()
	p.Name, p.Anchored, p.CastShadow = tag .. "ArmMesh", true, false
	p.Size = src.Size * (cfg.length / src.Size.Y)
	p.CFrame = meshCF
	p.Parent = parent
	-- the sleeve goes on: the same mesh turned round, sleeve to sleeve, its hand end far off the screen
	local upper = src:Clone()
	upper.Name, upper.Anchored, upper.CastShadow = tag .. "UpperArm", true, false
	upper.Size = Vector3.new(p.Size.X, ARMS.reach, p.Size.Z)
	upper.Parent = parent
	upper.CFrame = sleeveCF
	lastRig = { mesh = p, sleeve = upper, side = side }
	-- where the hand is, for the magazine it carries
	local mark = newPart(parent, tag .. "Point")
	mark.Size, mark.Transparency, mark.CFrame = Vector3.one * 0.05, 1, CFrame.new(hand)
	return true
end

-- a full arm: sleeve from an off-screen shoulder to the elbow, forearm to a cuff ring, glove on the grip point
local function arm(parent: Model, side: number, shoulder: Vector3, hand: Vector3, along: Vector3, up: Vector3)
	local tag = side > 0 and "Right" or "Left"
	if meshArm(parent, tag, side, shoulder, hand, along, up) then
		return
	end
	local mid = (shoulder + hand) * 0.5
	local outward = up:Cross(along).Unit * side
	local elbow = mid - up * ARMS.elbowDrop + outward * ARMS.elbowOut
	local wrist = hand + (elbow - hand).Unit * 0.22 * HAND
	sleeve(parent, tag .. "UpperArm", shoulder, elbow, ARMS.upperArm, SLEEVE)
	joint(parent, tag .. "Elbow", elbow, ARMS.upperArm * 0.98, SLEEVE)
	sleeve(parent, tag .. "Forearm", elbow, wrist, ARMS.forearm, SLEEVE)
	sleeve(parent, tag .. "Cuff", wrist, wrist + (elbow - wrist).Unit * 0.12, ARMS.cuff, SLEEVE_SHADE)
	glove(parent, tag .. "Hand", hand, along, up, side)
end

local function visibleBox(m: Model, root: BasePart): (CFrame, Vector3)
	local minV, maxV = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in m:GetDescendants() do
		-- E30: fitted attachments don't change the gun's on-screen size
		if d:IsA("BasePart") and d.Transparency < 1 and not d:GetAttribute("AttachmentPart") then
			local cf = root.CFrame:ToObjectSpace(d.CFrame)
			local h = d.Size * 0.5
			for _, c in
				{
					Vector3.new(-1, -1, -1),
					Vector3.new(1, 1, 1),
					Vector3.new(-1, 1, 1),
					Vector3.new(1, -1, -1),
					Vector3.new(1, 1, -1),
					Vector3.new(-1, -1, 1),
					Vector3.new(1, -1, 1),
					Vector3.new(-1, 1, -1),
				}
			do
				local w = cf * (h * c)
				minV, maxV = minV:Min(w), maxV:Max(w)
			end
		end
	end
	if minV.X == math.huge then
		return CFrame.identity, root.Size
	end
	return CFrame.new((minV + maxV) * 0.5), maxV - minV
end

local function namedPart(m: Model, names: { string }): BasePart?
	for _, n in names do
		local p = m:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			return p
		end
	end
	return nil
end

-- first named procedural part (they stay in the model, transparent, under the generated art) in root space
local function namedPoint(m: Model, root: BasePart, names: { string }): Vector3?
	for _, n in names do
		local p = m:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			return root.CFrame:PointToObjectSpace(p.Position)
		end
	end
	return nil
end

local function baseFov(): number
	return if camera and camera.baseFov then camera.baseFov() else 75
end

local function aspectOf(cam: Camera?): number
	local vp = cam and cam.ViewportSize or Vector2.one
	return vp.X / math.max(vp.Y, 1)
end

local function play(clipDef: any, length: number?): Clip?
	if not clipDef then
		return nil
	end
	return {
		keys = clipDef.keys,
		start = os.clock(),
		length = length or clipDef.seconds or 1,
		delay = clipDef.delay or 0,
		beats = clipDef.beats,
		drop = clipDef.drop,
		at = 0,
	}
end

local function clips(): any
	return VA.clips[animSet] or VA.clips.rifle
end

-- rpm = the weapon's fire rate (picks the pump / bolt action); keepAnim = a re-pose, not a new weapon
-- E50: the hand lamp (LampController) needs the same uniform arm
VM.buildArm = arm

-- E50: 1 while the support hand holds the lamp up instead of the gun; reloading and aiming take the hand back
function VM.lampAmount(): number
	return lampW
end

function VM.setWeapon(prefab: Model?, rpm: number?, keepAnim: boolean?)
	current = prefab
	fireRpm = rpm or fireRpm
	leftGone = 0
	leftRig, lastRig = nil, nil
	table.clear(leftParts)
	table.clear(leftRel)
	magPart = nil
	if model then
		model:Destroy()
		model, muzzle = nil, nil
	end
	if not prefab then
		return
	end
	local m = prefab:Clone()
	local tint = rgb(LOOK.gunTint)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CastShadow, d.Massless = true, false, false, false, true
			-- E15: a weapon with its own finish (already untextured, coloured) keeps it
			if
				d.Name == "ArtMesh"
				and d:IsA("MeshPart")
				and LOOK.gunFinish == "metal"
				and d.TextureID ~= ""
			then
				MeshTint.set(d, nil)
				d.TextureID = ""
				d.Color, d.Material = tint, Enum.Material.Metal
			end
		end
	end
	local root = m.PrimaryPart :: BasePart
	local category = m:GetAttribute("Category")
	local isMelee = category == "melee"
	-- E14b: shrink the world-size model to its first-person size (Model:ScaleTo scales about the pivot, so the
	-- muzzle attachment and the hidden procedural parts used for the hands scale with it)
	local boxCF, boxSize = visibleBox(m, root)
	local cls = CLASSES[category] or CLASSES.default
	local factor = if isMelee then MELEE.scale else cls.length / math.max(boxSize.Z, 0.05)
	m:ScaleTo(m:GetScale() * factor)
	MeshTint.refit(m) -- tinted meshes do not follow ScaleTo by themselves
	boxCF, boxSize = visibleBox(m, root)
	local c, sz = boxCF.Position, boxSize
	local cam = Workspace.CurrentCamera
	local grip = namedPoint(m, root, ARMS.gripParts)
		or Vector3.new(c.X, c.Y + sz.Y * ARMS.gripY, c.Z + sz.Z * ARMS.gripZ)
	local anchor = Vector3.new(c.X, c.Y + sz.Y / 2, c.Z + sz.Z / 2)
	if isMelee then
		hipRoot = CFrame.new(v3(MELEE.pos))
			* CFrame.Angles(math.rad(MELEE.pitch), math.rad(MELEE.yaw), math.rad(MELEE.roll))
		adsRoot = hipRoot
	else
		local mzAtt = root:FindFirstChild("Muzzle")
		local mz = if mzAtt and mzAtt:IsA("Attachment")
			then mzAtt.Position
			else Vector3.new(c.X, c.Y + sz.Y * 0.3, c.Z - sz.Z / 2)
		local boreAboveGrip = Vector3.new(mz.X, mz.Y, grip.Z)
		solvedFov, solvedAspect = baseFov(), aspectOf(cam)
		hipRoot = (cam and solveHip(cam.ViewportSize, solvedFov, cls, boreAboveGrip, mz))
			or CFrame.new(0.55, -0.35, -0.6) * CFrame.new(-anchor)
		-- ADS: the top-centre of the gun's rear end sits just under the eye, the gun pointing straight ahead
		local rear = cls.adsRear or HOLD.adsRear -- E53: pistols are held out at arm's length
		adsRoot = CFrame.new(0, -HOLD.adsDrop, rear) * CFrame.new(-anchor)
		-- E30: with a sight fitted, aiming looks through it (its dot / ring / eyepiece on the eye line)
		local sight = namedPoint(m, root, { "Att_Dot", "Att_HoloRing", "Att_ScopeEye", "Att_ThermalScreen" })
		if sight then
			adsRoot = CFrame.new(0, 0, rear) * CFrame.new(-Vector3.new(sight.X, sight.Y, anchor.Z))
		end
	end
	-- build the arms in root space from camera-space shoulders (at the hip pose)
	local toRoot = hipRoot:Inverse()
	local rootWorld = (cam and cam.CFrame or CFrame.identity) * hipRoot
	m:PivotTo(rootWorld)
	local function world(v: Vector3): Vector3
		return rootWorld:PointToWorldSpace(v)
	end
	local along = rootWorld.LookVector
	local up = rootWorld.UpVector
	local rShoulder = world(toRoot * v3(ARMS.rightShoulder))
	local lShoulder = world(toRoot * v3(ARMS.leftShoulder))
	if isMelee then
		-- fist around the handle, just behind the guard
		local handle = namedPoint(m, root, { "Handle" }) or Vector3.zero
		arm(m, 1, rShoulder, world(handle), along, up)
	else
		local fore
		if category == "pistol" then
			-- two-handed pistol grip: the support hand wraps the firing hand from the left
			fore = grip + Vector3.new(-0.11, -0.03, -0.05)
		else
			-- hold the handguard from below: under its bottom face (and under the art's lower edge there), in front
			-- of the magazine, never out by the muzzle where the hand would look tiny and hide behind the gun
			local mzY = root:FindFirstChild("Muzzle") :: Attachment?
			local boreY = if mzY then mzY.Position.Y else c.Y + sz.Y * 0.3
			local part = namedPart(m, ARMS.foreParts)
			local fy, fz = c.Y + sz.Y * ARMS.foreY, c.Z + sz.Z * ARMS.foreZ
			if part then
				local pc = root.CFrame:PointToObjectSpace(part.Position)
				fy = pc.Y - math.min(part.Size.X, part.Size.Y, part.Size.Z) * 0.5 - 0.06 * HAND
				fz = pc.Z
			end
			fore = Vector3.new(
				c.X,
				math.min(fy, boreY - sz.Y * ARMS.foreDrop),
				math.clamp(fz, c.Z - sz.Z * ARMS.foreTo, c.Z - sz.Z * ARMS.foreFrom)
			)
		end
		arm(m, 1, rShoulder, world(grip), along, up)
		lastRig = nil
		arm(m, -1, lShoulder, world(fore), along, up)
		leftRig, leftHandAt = lastRig, fore
	end
	-- E19: the support arm is posed on its own (it swings at the shoulder during reloads); remember its parts in
	-- gun space, and give it a fresh magazine (or a shotgun shell) that shows only while the clip says so
	animSet = VMAnim.set(VA.sets, category)
	hasAction = VMAnim.action(VA.actions, animSet, fireRpm)
	if not isMelee then
		leftShoulder = toRoot * v3(ARMS.leftShoulder)
		local handAt: Vector3? = nil
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Left" then
				table.insert(leftParts, d)
				table.insert(leftRel, root.CFrame:ToObjectSpace(d.CFrame))
				if d.Name == "LeftHand" or d.Name == "LeftPoint" then
					handAt = root.CFrame:PointToObjectSpace(d.Position)
				end
			end
		end
		local pc = VA.props
		local mag = newPart(m, "ReloadMag")
		local src = m:FindFirstChild("Magazine")
		local scale = m:GetScale()
		if animSet == "shotgun" then
			mag.Size = v3(pc.shell) * scale
			mag.Color, mag.Material = rgb(pc.shellColor), Enum.Material.Plastic
		elseif src and src:IsA("BasePart") then
			mag.Size = src.Size
			mag.Color, mag.Material = rgb(pc.magColor), Enum.Material.Metal
		else
			mag.Size = v3(pc.magFallback) * scale
			mag.Color, mag.Material = rgb(pc.magColor), Enum.Material.Metal
		end
		mag.Transparency = 1
		local at = (handAt or Vector3.zero) - Vector3.new(0, mag.Size.Y * 0.5 + pc.handDrop * scale, 0)
		table.insert(leftParts, mag)
		table.insert(leftRel, CFrame.new(at))
		magPart = mag
	end
	m.Name = "Viewmodel"
	m.Parent = Workspace.CurrentCamera
	model = m
	muzzle = root:FindFirstChild("Muzzle") :: Attachment?
	if not keepAnim then
		mainClip = play(clips().equip)
		actionClip = nil
	end
end

function VM.kick(strength: number)
	recoil:impulse(Vector3.new(0.05 * strength, 0.02 * strength, 0.12 * strength))
	sway:impulse(Vector3.new((math.random() - 0.5) * 0.4, 0, 0))
	-- E19: pump shotguns rack and bolt-action rifles work the bolt after each shot
	if hasAction then
		actionClip = play(clips().fire)
	end
end

-- E19: one knife / melee swing; consecutive swings cycle slash, slash, stab (interval = time between swings)
function VM.swing(interval: number)
	local now = os.clock()
	local attacks = clips().attacks
	if not attacks then
		return
	end
	meleeIndex = if now - lastSwing > VA.melee.comboReset then 1 else meleeIndex % #attacks + 1
	lastSwing = now
	mainClip = play(attacks[meleeIndex], VMAnim.meleeLength(VA.melee, interval))
	sway:impulse(Vector3.new((math.random() - 0.5) * 0.3, 0, 0))
end

function VM.setAim(v: number)
	aim = v
end

function VM.setSprinting(on: boolean)
	sprinting = on
end

-- empty = the magazine was empty (the clip adds the charging handle / slide / pump)
-- shells (E53) = how many go in one by one; 0 or nil = a magazine
function VM.playReload(duration: number, empty: boolean?, shells: number?)
	local c = clips()
	if shells and shells > 0 then
		local keys, beats = VMAnim.shells(VA.shells, shells, empty == true)
		mainClip = play({ keys = keys, beats = beats }, duration)
		actionClip = nil
		return
	end
	mainClip = play(if empty then c.reloadEmpty or c.reload else c.reload, duration)
	actionClip = nil
end

function VM.inspect()
	if not mainClip then
		mainClip = play(clips().inspect)
	end
end

-- E30: the scope view is on (hide the gun and arms)
function VM.setScoped(on: boolean)
	scoped = on
end

function VM.aimAmount(): number
	return aim
end

function VM.muzzleCFrame(): CFrame?
	if scoped then
		return nil -- the gun is off screen: shots start at the camera
	end
	if camera and camera.isThird() then
		local char = Players.LocalPlayer.Character
		local held = char and char:FindFirstChild("HeldWeapon")
		local root = held and held:IsA("Model") and held.PrimaryPart
		local tip = root and root:FindFirstChild("Muzzle")
		return if tip and tip:IsA("Attachment") then tip.WorldCFrame else nil
	end
	return muzzle and muzzle.WorldCFrame
end

function VM.hasWeapon(): boolean
	return muzzle ~= nil
end

-- E53: the empty magazine leaves the gun and falls to the ground (only on this screen)
local function dropMagazine()
	local mag, m = magPart, model
	local root = m and m.PrimaryPart
	if not mag or not root then
		return
	end
	local src = (m :: Model):FindFirstChild("Magazine")
	local p = Instance.new("Part")
	p.Name = "SpentMagazine"
	p.Size, p.Color, p.Material = mag.Size, mag.Color, mag.Material
	p.CFrame = if src and src:IsA("BasePart")
		then src.CFrame
		else root.CFrame * CFrame.new(0, -mag.Size.Y, -0.1)
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.AssemblyLinearVelocity = root.CFrame:VectorToWorldSpace(Vector3.new(-0.3, -1, 0)) * VA.feel.drop.speed
	p.AssemblyAngularVelocity = Vector3.new(3, 1, 2)
	p.Parent = Workspace:FindFirstChild("VFX") or Workspace
	Debris:AddItem(p, VA.feel.drop.seconds)
end

function VM:Start()
	-- E53: the 3D arm comes from the server; the first gun is drawn again with it once its texture is there
	task.spawn(function()
		local src = ReplicatedStorage:WaitForChild("HandArmModel", 60)
		if src then
			pcall(function()
				ContentProvider:PreloadAsync({ src })
			end)
			if current then
				VM.setWeapon(current, fireRpm, true)
			end
		end
	end)
	RunService:BindToRenderStep(
		"EchoViewmodel",
		Enum.RenderPriority.Camera.Value + 2,
		Profile.wrap("C/ViewmodelPose", function(dt)
			local cam = Workspace.CurrentCamera
			if not model or not cam then
				return
			end
			-- Phase E14: hidden behind the main menu, in cutscenes and while seated (vehicles have their own view)
			local char0 = Players.LocalPlayer.Character
			local hum0 = char0 and char0:FindFirstChildOfClass("Humanoid")
			local hidden = (camera and camera.isOverridden())
				or (hum0 ~= nil and hum0.SeatPart ~= nil)
				or scoped
				or (camera and camera.isThird()) -- H6: the body holds the gun
				or Players.LocalPlayer:GetAttribute("Carrying") ~= nil -- E41: a supply crate in the hands
			local wantParent = if hidden then nil else cam
			if model.Parent ~= wantParent then
				model.Parent = wantParent
			end
			if hidden then
				return
			end
			-- E14b: the hip pose is solved for one field of view and window shape; re-pose (keeping the equip
			-- progress) when the FOV setting changes or the window is resized
			if
				current
				and cam.ViewportSize.Y >= 2
				and (baseFov() ~= solvedFov or math.abs(aspectOf(cam) - solvedAspect) > 0.02)
			then
				VM.setWeapon(current, fireRpm, true)
				if not model then
					return
				end
			end
			local delta = UserInputService:GetMouseDelta()
			sway.target = Vector3.new(-delta.X * 0.0016, -delta.Y * 0.0016, 0)
			local s = sway:step(dt)
			local r = recoil:step(dt)
			local char = Players.LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local speed = hum and hum.MoveDirection.Magnitude * hum.WalkSpeed or 0
			bobT += dt * (speed > 0.1 and (6 + speed * 0.35) or 0)
			local feel = VA.feel
			local rootPart = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local v = if rootPart then rootPart.AssemblyLinearVelocity else Vector3.zero
			local rel = cam.CFrame:VectorToObjectSpace(Vector3.new(v.X, 0, v.Z)) / feel.runSpeed
			local ease = 1 - math.exp(-feel.follow * dt)
			local airborne = hum ~= nil and hum.FloorMaterial == Enum.Material.Air
			body.side += (math.clamp(rel.X, -1, 1) - body.side) * ease
			body.ahead += (math.clamp(-rel.Z, -1, 1) - body.ahead) * ease
			body.walk += ((if speed > 0.1 and not airborne then 1 else 0) - body.walk) * ease
			if body.air and not airborne then
				recoil:impulse(Vector3.new(-0.02, -feel.land, 0) * math.clamp(-body.fall, 0, 60))
			end
			body.air = airborne
			body.fall += ((if airborne then v.Y else 0) - body.fall) * (1 - math.exp(-14 * dt))
			local raised, arc = GunFeel.raise(feel, aim)
			local motion = GunFeel.add(arc, GunFeel.breath(feel, os.clock(), aim))
			motion = GunFeel.add(
				motion,
				GunFeel.walk(feel, bobT, body.walk * (1 + (VA.sprintBob - 1) * sprintW), aim)
			)
			motion = GunFeel.add(motion, GunFeel.drag(feel, body.side, body.ahead, body.fall, aim))
			-- E19: layered clips: main (equip / reload / inspect / swing) + after-shot action + sprint carry
			local now = os.clock()
			local sample = VMAnim.zero()
			local main = mainClip
			if main then
				local k = (now - main.start) / main.length
				if k >= 1 then
					mainClip = nil
				else
					sample = VMAnim.sample(main.keys, k)
					local hit = GunFeel.beats(main.beats, main.at, k)
					if hit > 0 then
						recoil:impulse(Vector3.new(0.35, 0.4, 0.25) * hit * feel.beat)
					end
					if main.drop and main.at < feel.drop.at and k >= feel.drop.at then
						dropMagazine()
					end
					main.at = k
				end
			end
			local act = actionClip
			if act then
				local k = (now - act.start - act.delay) / act.length
				if k >= 1 then
					actionClip = nil
				elseif k >= 0 then
					local w = if aim > 0.5 then VA.adsWeight else 1
					sample = VMAnim.add(sample, VMAnim.sample(act.keys, k), w)
					local hit = GunFeel.beats(act.beats, act.at, k)
					if hit > 0 then
						recoil:impulse(Vector3.new(0.3, 0.2, 0.3) * hit * feel.beat * w)
					end
					act.at = k
				end
			end
			local wantSprint = if sprinting and mainClip == nil then 1 else 0
			sprintW += (wantSprint - sprintW) * math.min(1, VA.sprintBlend * dt)
			if sprintW > 0.001 then
				local sp = VA.sprint[animSet] or VA.sprint.rifle
				sample =
					VMAnim.add(sample, VMAnim.sample({ { t = 0, pos = sp.pos, rot = sp.rot } }, 0), sprintW)
			end
			local lampUp = Players.LocalPlayer:GetAttribute("FlashlightOn") == true
				and aim < 0.3
				and mainClip == nil
				and actionClip == nil
			lampW += ((if lampUp then 1 else 0) - lampW) * math.min(1, 9 * dt)
			local gone = if lampW > 0.5 then 1 else 0
			if gone ~= leftGone then
				leftGone = gone
				for _, p in leftParts do
					if p ~= magPart and p.Name ~= "LeftPoint" then
						p.Transparency = gone
					end
				end
			end
			local dip = VMAnim.gunCFrame(sample)
			local offset = hipRoot:Lerp(adsRoot, raised)
			camera.setRoll(math.rad(sample.rot.Z * feel.viewRoll))
			local cf = cam.CFrame
				* offset
				* GunFeel.cframe(motion)
				* CFrame.Angles(s.Y, s.X, 0)
				* CFrame.new(0, r.Y, r.Z)
				* CFrame.Angles(r.X, 0, 0)
				* dip
			model:PivotTo(cf)
			-- the support arm (and the magazine in its hand) swing on their own during reloads and pumps
			local mag = magPart
			if mag then
				local show = if sample.mag > 0.5 then 0 else 1
				if mag.Transparency ~= show then
					mag.Transparency = show
				end
			end
			local lr = leftRig
			if lr and leftGone == 0 then
				local rootCF = (model.PrimaryPart :: BasePart).CFrame
				local swing = VMAnim.armCFrame(sample, leftShoulder)
				local meshCF, sleeveCF = meshPose(
					-1,
					cam.CFrame:PointToWorldSpace(v3(ARMS.leftShoulder)),
					(rootCF * swing):PointToWorldSpace(leftHandAt),
					rootCF.LookVector,
					rootCF.UpVector
				)
				if meshCF and sleeveCF then
					lr.mesh.CFrame = meshCF
					lr.sleeve.CFrame = sleeveCF
				end
				if mag then
					mag.CFrame = rootCF * swing * leftRel[#leftRel]
				end
			elseif
				#leftParts > 0
				and (sample.arm.Magnitude > 0.01 or sample.apos.Magnitude > 0.0001 or sample.mag > 0.5)
			then
				local rootCF = (model.PrimaryPart :: BasePart).CFrame * VMAnim.armCFrame(sample, leftShoulder)
				local cfs = table.create(#leftParts)
				for i, rel in leftRel do
					cfs[i] = rootCF * rel
				end
				Workspace:BulkMoveTo(leftParts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end)
	)
	-- hide the server-attached third-person weapon on our own character
	-- Phase E12 perf: the part list is rebuilt only when the held weapon changes, not walked every frame
	local heldModel: Instance? = nil
	local heldParts: { BasePart } = {}
	local heldWatch: RBXScriptConnection? = nil
	local function collect(held: Instance)
		table.clear(heldParts)
		for _, d in held:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(heldParts, d)
			end
		end
	end
	RunService.RenderStepped:Connect(Profile.wrap("C/Viewmodel", function()
		local char = Players.LocalPlayer.Character
		local held = char and char:FindFirstChild("HeldWeapon")
		if held ~= heldModel then
			heldModel = held
			if heldWatch then
				heldWatch:Disconnect()
				heldWatch = nil
			end
			table.clear(heldParts)
			if held then
				collect(held)
				heldWatch = held.DescendantAdded:Connect(function()
					collect(held)
				end)
			end
		end
		local show = if camera and camera.isThird() then 0 else 1
		for _, part in heldParts do
			if part.LocalTransparencyModifier ~= show then
				part.LocalTransparencyModifier = show
			end
		end
	end))
end

return VM
