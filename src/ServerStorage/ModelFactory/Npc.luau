--!strict
-- Static story NPC (anchored, ~14 parts): fatigues, plate carrier, cap/beret, radio. Uniform colour from Palette.
local Palette = require(script.Parent.Palette)
local B = require(script.Parent.Build)
local C, M = Palette.Color, Palette.Mat

local Npc = {}

local ServerStorage = game:GetService("ServerStorage")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

-- Phase E54: the 3D body of an NPC (Config/Story.npcArt, ArtLibrary/Creatures), standing on `cf`, facing -Z like the
-- box figure. The boxes stay as invisible collision. nil when there is no body for this name.
function Npc.dress(m: Model, cf: CFrame, who: string): Model?
	local cfg = Config.get("Story").npcArt
	local key = cfg.bodies[who]
	for _, rule in cfg.rules do
		key = key or (string.find(who, rule[1]) and rule[2])
	end
	local lib = ServerStorage:FindFirstChild("ArtLibrary")
	local art = key and lib and lib.Creatures:FindFirstChild(key)
	if not art then
		return nil
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = 1
			d.CastShadow = false
		end
	end
	local k = cfg.height / (art:GetAttribute("Height") :: number)
	local body = Instance.new("Model")
	body.Name = "Body"
	for _, p in art:GetChildren() do
		if p:IsA("MeshPart") then
			local c = p:Clone()
			c.Size = p.Size * k
			c.CFrame = cf * CFrame.new(p.Position * k) * p.CFrame.Rotation
			c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch = true, false, false, false
			c.Parent = body
		end
	end
	body.Parent = m
	return body
end

-- who: name of the body when it is not the model's name (escorts)
function Npc.build(parent: Instance, cf: CFrame, name: string, uniform: Color3, who: string?): Model
	local m = B.model(parent, "Npc_" .. name)
	local root = B.part(
		m,
		Vector3.new(2, 2, 1),
		cf * CFrame.new(0, 3, 0),
		{ name = "HumanoidRootPart", transparency = 1, canCollide = false }
	)
	B.part(
		m,
		Vector3.new(2, 2, 1),
		cf * CFrame.new(0, 3, 0),
		{ name = "Torso", color = uniform, mat = M.Fabric }
	)
	B.part(
		m,
		Vector3.new(2.15, 1.5, 1.25),
		cf * CFrame.new(0, 3.2, 0),
		{ name = "Vest", color = C.DarkOlive, mat = M.Fabric }
	)
	B.part(
		m,
		Vector3.new(0.5, 0.6, 0.3),
		cf * CFrame.new(0.55, 3.4, -0.68),
		{ name = "Pouch", color = C.DarkOlive, mat = M.Fabric }
	)
	B.part(
		m,
		Vector3.new(0.35, 0.7, 0.25),
		cf * CFrame.new(-0.6, 3.5, -0.66),
		{ name = "Radio", color = C.Black, mat = M.Plastic }
	)
	B.part(
		m,
		Vector3.new(1.2, 1.2, 1.2),
		cf * CFrame.new(0, 4.6, 0),
		{ name = "Head", color = C.Skin, mat = M.Plastic }
	)
	-- simple procedural face (no decal ids): eyes, brows, mouth on the front (-Z) of the head
	for _, x in { -0.25, 0.25 } do
		B.part(
			m,
			Vector3.new(0.16, 0.13, 0.05),
			cf * CFrame.new(x, 4.72, -0.61),
			{ name = "Eye", color = C.Black, mat = M.Plastic, canCollide = false }
		)
		B.part(
			m,
			Vector3.new(0.26, 0.06, 0.05),
			cf * CFrame.new(x, 4.9, -0.61),
			{ name = "Brow", color = Color3.fromRGB(60, 45, 35), mat = M.Plastic, canCollide = false }
		)
	end
	B.part(
		m,
		Vector3.new(0.38, 0.06, 0.05),
		cf * CFrame.new(0, 4.32, -0.61),
		{ name = "Mouth", color = Color3.fromRGB(90, 60, 55), mat = M.Plastic, canCollide = false }
	)
	B.part(
		m,
		Vector3.new(1.3, 0.35, 1.3),
		cf * CFrame.new(0, 5.3, 0),
		{ name = "Cap", color = uniform, mat = M.Fabric }
	)
	B.part(
		m,
		Vector3.new(1.3, 0.1, 0.5),
		cf * CFrame.new(0, 5.15, -0.8),
		{ name = "Brim", color = uniform, mat = M.Fabric }
	)
	for _, x in { -1.5, 1.5 } do
		B.part(
			m,
			Vector3.new(1, 2, 1),
			cf * CFrame.new(x, 3, 0),
			{ name = "Arm", color = uniform, mat = M.Fabric }
		)
		B.part(
			m,
			Vector3.new(0.9, 0.4, 0.9),
			cf * CFrame.new(x, 1.9, 0),
			{ name = "Glove", color = C.Black, mat = M.Fabric }
		)
	end
	for _, x in { -0.5, 0.5 } do
		B.part(
			m,
			Vector3.new(1, 2, 1),
			cf * CFrame.new(x, 1, 0),
			{ name = "Leg", color = uniform, mat = M.Fabric }
		)
		B.part(
			m,
			Vector3.new(1.05, 0.5, 1.2),
			cf * CFrame.new(x, 0.25, -0.1),
			{ name = "Boot", color = C.Black, mat = M.Fabric }
		)
	end
	Npc.dress(m, cf, who or name)
	return B.finish(m, root, { "Npc" })
end

-- Phase E55: joints for the six parts of a 3D body, named and turned like the infected's rig (ModelFactory/Zombies), so
-- ZombieAnimController can make it walk. A limb turns about its own top end, the head about its base.
local ROOT = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local RIGHT = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
local LEFT = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
local JOINTS: { [string]: { any } } = {
	head = { "Neck", ROOT, -0.4 },
	["right arm"] = { "Right Shoulder", RIGHT, 0.36 },
	["left arm"] = { "Left Shoulder", LEFT, 0.36 },
	["right leg"] = { "Right Hip", RIGHT, 0.42 },
	["left leg"] = { "Left Hip", LEFT, 0.42 },
}
local function motor(name: string, p0: BasePart, p1: BasePart, at: CFrame)
	local j = Instance.new("Motor6D")
	j.Name, j.Part0, j.Part1 = name, p0, p1
	j.C0, j.C1 = p0.CFrame:ToObjectSpace(at), p1.CFrame:ToObjectSpace(at)
	j.Parent = p0
end

-- Phase E8: the same NPC as an unanchored Humanoid that can walk (escort survivors). Parts are welded to the root;
-- only the root collides. HipHeight keeps the boots on the ground (root centre is 3 studs up, 2 tall).
function Npc.walker(
	parent: Instance,
	cf: CFrame,
	name: string,
	uniform: Color3,
	who: string?
): (Model, Humanoid)
	local m = Npc.build(parent, cf, name, uniform, who)
	local root = m.PrimaryPart :: BasePart
	local torso = m:FindFirstChild("Torso") :: BasePart
	local body = m:FindFirstChild("Body")
	local jointed: { [Instance]: boolean } = {}
	if body then
		motor("RootJoint", root, torso, root.CFrame * ROOT)
		jointed[torso] = true
		for part, def in JOINTS do
			local limb = body:FindFirstChild(part) :: BasePart?
			if limb then
				motor(def[1], torso, limb, limb.CFrame * CFrame.new(0, limb.Size.Y * def[3], 0) * def[2])
				jointed[limb] = true
			end
		end
		local chest = body:FindFirstChild("torso") :: BasePart?
		if chest then
			motor("Chest", torso, chest, chest.CFrame)
			jointed[chest] = true
		end
		m:SetAttribute("Gait", "civil")
		m:AddTag("Walker")
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			if d ~= root then
				d.CanCollide, d.Massless = false, true
			end
			if d ~= root and not jointed[d] then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = root, d
				w.Parent = d
			end
		end
	end
	root.CanCollide = true
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.HipHeight = 2
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	for _, st in
		{
			Enum.HumanoidStateType.FallingDown,
			Enum.HumanoidStateType.Ragdoll,
			Enum.HumanoidStateType.GettingUp,
			Enum.HumanoidStateType.Swimming,
			Enum.HumanoidStateType.Climbing,
			Enum.HumanoidStateType.Dead,
		}
	do
		hum:SetStateEnabled(st, false)
	end
	hum.Parent = m
	if root:IsDescendantOf(workspace) then
		root:SetNetworkOwner(nil)
	end
	return m, hum
end

return Npc
