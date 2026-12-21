--!strict
-- Modular R6-style infected rigs from <= 60 parts: HumanoidRootPart + Torso/Head/Arms/Legs + outfit + per-type extras.
-- Animated client-side by ZombieAnimController (Motor6D.Transform), so the server stays cheap.
local Palette = require(script.Parent.Palette)
local B = require(script.Parent.Build)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Creature = require(script.Parent.CreatureArt)
local C, M = Palette.Color, Palette.Mat

local Z = {}

local OUTFITS: { [string]: any } = {
	civilian = {
		shirts = {
			Color3.fromRGB(110, 70, 60),
			Color3.fromRGB(60, 80, 100),
			Color3.fromRGB(100, 100, 70),
			Color3.fromRGB(80, 60, 90),
		},
		pants = { C.DarkSteel, C.Dirt, Color3.fromRGB(40, 50, 70) },
	},
	military = { shirts = { C.Olive }, pants = { C.DarkOlive }, vest = C.DarkSteel, helmet = C.DarkOlive },
	medical = { shirts = { C.White, Color3.fromRGB(120, 170, 170) }, pants = { C.Steel } },
	worker = { shirts = { C.Rust, C.Khaki }, pants = { C.DarkSteel }, vest = C.Amber },
	white = { shirts = { C.White }, pants = { C.White } },
}

local function scaled(cf: CFrame, s: number): CFrame
	return (cf - cf.Position) + cf.Position * s
end

local function joint(
	parent: BasePart,
	p0: BasePart,
	p1: BasePart,
	name: string,
	c0: CFrame,
	c1: CFrame,
	s: number
)
	local m = Instance.new("Motor6D")
	m.Name, m.Part0, m.Part1 = name, p0, p1
	m.C0, m.C1 = scaled(c0, s), scaled(c1, s)
	m.Parent = parent
end

local function limb(model: Model, name: string, size: Vector3, color: Color3, mat: Enum.Material): Part
	local p = B.part(
		model,
		size,
		CFrame.new(),
		{ name = name, color = color, mat = mat, canCollide = false, anchored = false }
	)
	p.Massless = true
	return p
end

function Z.build(id: string, cfg: any, outfitKey: string?, rng: Random?): Model
	local r = rng or Random.new()
	local s: number = cfg.scale
	local kin: string = cfg.kin or id -- E20: world creatures share the archetype's silhouette when they have no body
	local art = Creature.find(cfg)
	local o = OUTFITS[outfitKey or cfg.outfit] or OUTFITS.civilian
	local skin = C.Skin:Lerp(C.Dirt, r:NextNumber(0, 0.35)):Lerp(Color3.fromRGB(110, 130, 110), 0.25)
	local shirt = o.shirts[r:NextInteger(1, #o.shirts)]
	local pants = o.pants[r:NextInteger(1, #o.pants)]
	local m = B.model(nil, id, id)

	local hrp = B.part(
		m,
		Vector3.new(2, 2, 1) * s,
		CFrame.new(),
		{ name = "HumanoidRootPart", transparency = 1, anchored = false, canCollide = true }
	)
	local legLen = (art and 2 or kin == "Leaper" and 2.6 or (kin == "Crawler" and 1.1 or 2)) * s
	local armLen = (not art and kin == "Crawler" and 2.6 or 2) * s
	local torso = limb(m, "Torso", Vector3.new(2, 2, 1) * s, shirt, M.Fabric)
	torso.CanCollide = true
	local head =
		limb(m, "Head", Vector3.new(1.2, 1.2, 1.2) * s * (kin == "Screamer" and 1.35 or 1), skin, M.Plastic)
	local rArm = limb(m, "Right Arm", Vector3.new(1, armLen / s, 1) * s, skin, M.Plastic)
	local lArm = limb(m, "Left Arm", Vector3.new(1, armLen / s, 1) * s, skin, M.Plastic)
	local rLeg = limb(m, "Right Leg", Vector3.new(1, legLen / s, 1) * s, pants, M.Fabric)
	local lLeg = limb(m, "Left Leg", Vector3.new(1, legLen / s, 1) * s, pants, M.Fabric)
	if kin == "Stalker" then
		for _, p in { torso, head, rArm, lArm, rLeg, lLeg } do
			p.Transparency = 0.55
		end
	end

	local rootC = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
	joint(hrp, hrp, torso, "RootJoint", rootC, rootC, s)
	torso.Name = "Torso"
	joint(
		torso,
		torso,
		head,
		"Neck",
		CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
		CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
		s
	)
	joint(
		torso,
		torso,
		rArm,
		"Right Shoulder",
		CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		CFrame.new(-0.5, 0.5 + (armLen / s - 2) / 2, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		s
	)
	joint(
		torso,
		torso,
		lArm,
		"Left Shoulder",
		CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		CFrame.new(0.5, 0.5 + (armLen / s - 2) / 2, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		s
	)
	local hipC1 = (legLen / s) / 2
	joint(
		torso,
		torso,
		rLeg,
		"Right Hip",
		CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		CFrame.new(0.5, hipC1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		s
	)
	joint(
		torso,
		torso,
		lLeg,
		"Left Hip",
		CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		CFrame.new(-0.5, hipC1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		s
	)

	-- Extras are welded to the torso/head (no collisions, massless).
	local function extra(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		mat: Enum.Material?,
		parent: BasePart?,
		shape: Enum.PartType?
	): Part
		local p = B.part(m, size * s, (parent or torso).CFrame * scaled(offset, s), {
			name = name,
			color = color,
			mat = mat or M.Plastic,
			canCollide = false,
			anchored = false,
			shape = shape,
		})
		p.Massless = true
		B.weld(parent or torso, p)
		return p
	end
	if o.vest and not art then
		extra("Vest", Vector3.new(2.2, 1.6, 1.2), CFrame.new(0, 0.1, 0), o.vest, M.Fabric)
	end
	if o.helmet and not art then
		extra("Helmet", Vector3.new(1.4, 0.6, 1.4), CFrame.new(0, 0.7, 0), o.helmet, M.Metal, head)
	end
	-- Choir veins (glow accent). Brightened client-side near Conductors.
	local veins = extra("Veins", Vector3.new(0.12, 1.6, 0.05), CFrame.new(0.4, 0.1, -0.52), C.Glow, M.Neon)
	veins.Transparency = 0.8
	veins:SetAttribute("Veins", true)

	if art then
		-- E20: textured creature body; the boxes above stay as the invisible physics rig
		local world = cfg.world and Config.get("Ecosystems").worlds[cfg.world]
		local ext = Creature.apply(m, art, cfg, s, world)
		veins.Parent = nil
		for i = 1, cfg.plates or 0 do
			local h = ext.Y * 0.8 / cfg.plates
			local plate = extra(
				"Plate" .. i,
				Vector3.new(ext.X * 0.75, h * 0.9, 0.16),
				CFrame.new(0, ext.Y * 0.4 - (i - 0.5) * h, -ext.Z / 2 - 0.1),
				C.Steel,
				M.Metal
			)
			plate:SetAttribute("Plate", i)
		end
		-- per-type silhouette
	elseif kin == "Brute" then
		extra("PadL", Vector3.new(1.4, 0.8, 1.4), CFrame.new(-1.3, 1, 0), C.DarkSteel, M.Metal)
		extra("PadR", Vector3.new(1.4, 0.8, 1.4), CFrame.new(1.3, 1, 0), C.DarkSteel, M.Metal)
	elseif kin == "Armored" or cfg.plates then
		local n = cfg.plates or 1
		for i = 1, n do
			local plate = extra(
				"Plate" .. i,
				Vector3.new(2.4, 1.2, 0.3),
				CFrame.new(0, 1.2 - (i - 1) * 1.1, -0.65),
				C.Steel,
				M.Metal
			)
			plate:SetAttribute("Plate", i)
		end
		if kin == "Juggernaut" then
			extra("Helmet", Vector3.new(1.6, 1.0, 1.6), CFrame.new(0, 0.2, 0), C.DarkSteel, M.Metal, head)
		end
	elseif kin == "Bloater" then
		extra(
			"Belly",
			Vector3.new(2.8, 2.4, 2.2),
			CFrame.new(0, -0.3, -0.4),
			Color3.fromRGB(110, 130, 80),
			M.Plastic,
			torso,
			Enum.PartType.Ball
		)
	elseif kin == "Spitter" then
		extra(
			"Throat",
			Vector3.new(1.0, 0.9, 1.0),
			CFrame.new(0, -0.7, -0.3),
			Color3.fromRGB(120, 170, 60),
			M.Neon,
			head,
			Enum.PartType.Ball
		)
	elseif kin == "Screamer" then
		extra("Mouth", Vector3.new(0.8, 0.9, 0.2), CFrame.new(0, -0.2, -0.65), C.Black, M.Plastic, head)
	elseif kin == "Conductor" then
		extra("Coat", Vector3.new(2.4, 1.8, 1.3), CFrame.new(0, -1.4, 0.05), C.Black, M.Fabric)
		extra(
			"Halo",
			Vector3.new(1.8, 0.1, 1.8),
			CFrame.new(0, 1.2, 0),
			C.Glow,
			M.Neon,
			head,
			Enum.PartType.Cylinder
		)
	elseif id == "Abomination" then
		local sac = extra(
			"Sac",
			Vector3.new(1.8, 1.8, 1.8),
			CFrame.new(0, 0.4, 0.9),
			Color3.fromRGB(150, 60, 90),
			M.Neon,
			torso,
			Enum.PartType.Ball
		)
		sac:SetAttribute("WeakPoint", true)
		extra("ArmExtraL", Vector3.new(1, 2.4, 1), CFrame.new(-1.6, -0.8, 0), skin, M.Plastic)
		extra("ArmExtraR", Vector3.new(1, 2.4, 1), CFrame.new(1.6, -0.8, 0), skin, M.Plastic)
	elseif id == "Prototype" then
		extra("Gown", Vector3.new(2.3, 2.6, 1.3), CFrame.new(0, -1.9, 0), C.White, M.Fabric)
		extra(
			"Halo",
			Vector3.new(2.2, 0.1, 2.2),
			CFrame.new(0, 1.2, 0),
			C.Glow,
			M.Neon,
			head,
			Enum.PartType.Cylinder
		)
	elseif id == "TheStalker" then
		-- gaunt, long-limbed hunter: elongated claws, hunched spine ridge, pale eyes
		extra("ClawL", Vector3.new(0.3, 1.4, 0.3), CFrame.new(-1.5, -2.2, -0.2), C.Black, M.Plastic)
		extra("ClawR", Vector3.new(0.3, 1.4, 0.3), CFrame.new(1.5, -2.2, -0.2), C.Black, M.Plastic)
		for i = 1, 3 do
			extra(
				"Spine" .. i,
				Vector3.new(0.3, 0.5, 0.5),
				CFrame.new(0, 0.9 - i * 0.6, 0.6),
				C.Bone,
				M.Plastic
			)
		end
		extra(
			"Eyes",
			Vector3.new(0.8, 0.15, 0.1),
			CFrame.new(0, 0.15, -0.62),
			Color3.fromRGB(220, 230, 255),
			M.Neon,
			head
		)
	elseif id == "TheScreamer" then
		-- bloated throat sac and torn flight-suit collar; the sac glows before the sonic cone
		local sac = extra(
			"ThroatSac",
			Vector3.new(1.6, 1.3, 1.4),
			CFrame.new(0, -0.9, -0.5),
			Color3.fromRGB(170, 90, 100),
			M.Neon,
			head,
			Enum.PartType.Ball
		)
		sac:SetAttribute("WeakPoint", true)
		extra("Jaw", Vector3.new(1.0, 1.1, 0.25), CFrame.new(0, -0.35, -0.65), C.Black, M.Plastic, head)
		extra("Collar", Vector3.new(2.4, 0.5, 1.4), CFrame.new(0, 1.05, 0), C.Olive, M.Fabric)
	elseif id == "FrozenBeast" then
		-- hulking frost-crusted brute: ice crown, shoulder shards, glowing core (weak point)
		local ice = Color3.fromRGB(175, 215, 240)
		extra(
			"ShardL",
			Vector3.new(0.8, 2.0, 0.8),
			CFrame.new(-1.3, 1.6, 0.2) * CFrame.Angles(0, 0, math.rad(25)),
			ice,
			M.Ice
		)
		extra(
			"ShardR",
			Vector3.new(0.8, 2.0, 0.8),
			CFrame.new(1.3, 1.6, 0.2) * CFrame.Angles(0, 0, math.rad(-25)),
			ice,
			M.Ice
		)
		extra(
			"ShardBack",
			Vector3.new(0.7, 1.6, 0.7),
			CFrame.new(0, 1.3, 0.7) * CFrame.Angles(math.rad(-30), 0, 0),
			ice,
			M.Ice
		)
		extra("Crown", Vector3.new(1.5, 0.5, 1.5), CFrame.new(0, 0.8, 0), ice, M.Ice, head)
		local core = extra(
			"Core",
			Vector3.new(1.1, 1.1, 1.1),
			CFrame.new(0, 0.2, -0.55),
			Color3.fromRGB(120, 200, 255),
			M.Neon,
			torso,
			Enum.PartType.Ball
		)
		core:SetAttribute("WeakPoint", true)
	elseif id == "Leviathan" then
		-- drowned colossus: barnacled shell, gill frills, dragging tendrils
		local kelp = Color3.fromRGB(50, 70, 60)
		extra(
			"Shell",
			Vector3.new(2.8, 2.2, 1.4),
			CFrame.new(0, 0.2, 0.55),
			Color3.fromRGB(70, 80, 75),
			M.Slate
		)
		extra("GillL", Vector3.new(0.2, 1.0, 1.0), CFrame.new(-0.7, -0.2, 0), kelp, M.Fabric, head)
		extra("GillR", Vector3.new(0.2, 1.0, 1.0), CFrame.new(0.7, -0.2, 0), kelp, M.Fabric, head)
		for i = 1, 4 do
			extra(
				"Tendril" .. i,
				Vector3.new(0.35, 2.6, 0.35),
				CFrame.new(-1.2 + (i - 1) * 0.8, -2.2, 0.3),
				kelp,
				M.Plastic
			)
		end
		local maw = extra(
			"Maw",
			Vector3.new(0.9, 0.6, 0.3),
			CFrame.new(0, -0.3, -0.62),
			Color3.fromRGB(60, 160, 150),
			M.Neon,
			head
		)
		maw:SetAttribute("WeakPoint", true)
	elseif id == "QuarryColossus" then
		-- Phase E15: walking rock pile fused with crusher machinery; glowing seam in the chest is the weak point
		local stone, dust = Color3.fromRGB(112, 104, 94), Color3.fromRGB(150, 138, 120)
		extra("BackRock", Vector3.new(3.0, 2.4, 1.6), CFrame.new(0, 0.4, 0.7), stone, M.Slate)
		extra(
			"ShoulderL",
			Vector3.new(1.4, 1.2, 1.4),
			CFrame.new(-1.5, 0.9, 0) * CFrame.Angles(0, 0, 0.3),
			stone,
			M.Slate
		)
		extra(
			"ShoulderR",
			Vector3.new(1.4, 1.2, 1.4),
			CFrame.new(1.5, 0.9, 0) * CFrame.Angles(0, 0, -0.3),
			stone,
			M.Slate
		)
		extra("Brow", Vector3.new(1.3, 0.4, 0.6), CFrame.new(0, 0.35, -0.35), dust, M.Slate, head)
		extra(
			"JawPlate",
			Vector3.new(1.0, 0.35, 0.5),
			CFrame.new(0, -0.45, -0.3),
			Color3.fromRGB(70, 72, 76),
			M.Metal,
			head
		)
		for i = 1, 3 do
			extra(
				"Tooth" .. i,
				Vector3.new(0.5, 0.25, 0.9),
				CFrame.new(0, 1.3 - i * 0.5, 0.9),
				Color3.fromRGB(80, 82, 86),
				M.Metal
			)
		end
		local seam = extra(
			"Seam",
			Vector3.new(0.5, 1.2, 0.2),
			CFrame.new(0, 0.1, -0.52),
			Color3.fromRGB(255, 140, 50),
			M.Neon,
			torso
		)
		seam:SetAttribute("WeakPoint", true)
	end

	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.MaxHealth, hum.Health = 100, 100
	hum.WalkSpeed = cfg.speed
	hum.HipHeight = 0
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	hum.AutoJumpEnabled = false
	hum.Parent = m
	for _, st in
		{
			Enum.HumanoidStateType.FallingDown,
			Enum.HumanoidStateType.Ragdoll,
			Enum.HumanoidStateType.GettingUp,
			Enum.HumanoidStateType.Swimming,
			Enum.HumanoidStateType.Climbing,
		}
	do
		hum:SetStateEnabled(st, false)
	end
	m:SetAttribute("State", "Idle")
	m:SetAttribute("Scale", s)
	B.artSwap(m, cfg)
	return B.finish(m, hrp, { "Zombie" })
end

return Z
