--!strict
-- Phase E18: a Fort resident rig built on the client (presentation only, ~20 anchored parts, no collision, not
-- hit by raycasts). Same proportions as the server's ModelFactory/Npc. Each part is listed with the joint it hangs
-- from and its offset from that joint, so FortLifeController can pose the body with one Workspace:BulkMoveTo call.
-- Joints (rig origin = between the feet, facing -Z): root, head (neck), armL / armR (shoulders), legL / legR (hips).
local R = {}

export type Rig = {
	model: Model,
	parts: { BasePart },
	joint: { string },
	offset: { CFrame },
	head: BasePart,
	crate: BasePart?,
	torch: SpotLight?,
	sparks: ParticleEmitter?,
	sparkLight: PointLight?,
}

R.JOINTS = {
	root = CFrame.new(0, 0, 0),
	head = CFrame.new(0, 4, 0),
	armL = CFrame.new(-1.5, 3.9, 0),
	armR = CFrame.new(1.5, 3.9, 0),
	legL = CFrame.new(-0.5, 2, 0),
	legR = CFrame.new(0.5, 2, 0),
}

local MAT = Enum.Material
local BLACK = Color3.fromRGB(28, 28, 30)

function R.build(
	parent: Instance,
	name: string,
	look: {
		uniform: Color3,
		vest: Color3,
		skin: Color3,
		hat: string,
		rifle: boolean?,
		armband: boolean?,
		crate: boolean?,
		torch: boolean?,
		sparks: boolean?,
		gloves: boolean?,
	}
): Rig
	local m = Instance.new("Model")
	m.Name = "Resident_" .. name
	local rig: Rig = { model = m, parts = {}, joint = {}, offset = {}, head = nil :: any }
	local function add(
		joint: string,
		size: Vector3,
		off: CFrame,
		color: Color3,
		mat: Enum.Material?,
		pname: string?
	): Part
		local p = Instance.new("Part")
		p.Name = pname or "Part"
		p.Size, p.Color, p.Material = size, color, mat or MAT.Fabric
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CastShadow = size.Magnitude > 1.2
		p.CFrame = R.JOINTS[joint] * off
		p.Parent = m
		table.insert(rig.parts, p)
		table.insert(rig.joint, joint)
		table.insert(rig.offset, off)
		return p
	end
	-- body
	add("root", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0), look.uniform, nil, "Torso")
	add("root", Vector3.new(2.12, 1.4, 1.16), CFrame.new(0, 3.25, 0), look.vest, nil, "Vest")
	add("root", Vector3.new(2.06, 0.3, 1.06), CFrame.new(0, 2.1, 0), BLACK, MAT.Leather, "Belt")
	-- head and face (procedural, no decals)
	rig.head =
		add("head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 0.6, 0), look.skin, MAT.SmoothPlastic, "Head")
	for _, x in { -0.25, 0.25 } do
		add(
			"head",
			Vector3.new(0.16, 0.13, 0.05),
			CFrame.new(x, 0.72, -0.61),
			BLACK,
			MAT.SmoothPlastic,
			"Eye"
		)
	end
	add(
		"head",
		Vector3.new(0.38, 0.06, 0.05),
		CFrame.new(0, 0.32, -0.61),
		Color3.fromRGB(90, 60, 55),
		MAT.SmoothPlastic,
		"Mouth"
	)
	if look.hat == "helmet" then
		add(
			"head",
			Vector3.new(1.45, 0.6, 1.45),
			CFrame.new(0, 1.3, 0.02),
			look.vest,
			MAT.SmoothPlastic,
			"Helmet"
		)
		add(
			"head",
			Vector3.new(1.6, 0.12, 1.6),
			CFrame.new(0, 1.04, 0.02),
			look.vest,
			MAT.SmoothPlastic,
			"Rim"
		)
	elseif look.hat == "cap" then
		add("head", Vector3.new(1.3, 0.35, 1.3), CFrame.new(0, 1.3, 0), look.uniform, nil, "Cap")
		add("head", Vector3.new(1.3, 0.1, 0.5), CFrame.new(0, 1.15, -0.8), look.uniform, nil, "Brim")
	elseif look.hat == "beret" then
		add(
			"head",
			Vector3.new(1.35, 0.25, 1.35),
			CFrame.new(0.1, 1.28, 0) * CFrame.Angles(0, 0, math.rad(-12)),
			Color3.fromRGB(120, 30, 30),
			nil,
			"Beret"
		)
	elseif look.hat == "chef" then
		add(
			"head",
			Vector3.new(1.1, 1.1, 1.1),
			CFrame.new(0, 1.7, 0),
			Color3.fromRGB(245, 245, 240),
			nil,
			"ChefHat"
		)
	elseif look.hat == "hood" then
		add("head", Vector3.new(1.36, 1.05, 1.2), CFrame.new(0, 0.9, 0.12), look.vest, nil, "Hood")
	end
	-- arms with hands (or gloves)
	local hand = if look.gloves then BLACK else look.skin
	for _, side in { "armL", "armR" } do
		add(side, Vector3.new(1, 2, 1), CFrame.new(0, -0.95, 0), look.uniform, nil, "Arm")
		add(side, Vector3.new(0.9, 0.4, 0.9), CFrame.new(0, -2.05, 0), hand, MAT.SmoothPlastic, "Hand")
	end
	if look.armband then
		add(
			"armL",
			Vector3.new(1.04, 0.35, 1.04),
			CFrame.new(0, -0.35, 0),
			Color3.fromRGB(190, 30, 30),
			nil,
			"Armband"
		)
	end
	-- legs and boots
	for _, side in { "legL", "legR" } do
		add(side, Vector3.new(1, 2, 1), CFrame.new(0, -1, 0), look.uniform, nil, "Leg")
		add(side, Vector3.new(1.05, 0.5, 1.2), CFrame.new(0, -1.75, -0.1), BLACK, MAT.Leather, "Boot")
	end
	-- carried / worn props
	if look.rifle then
		-- slung across the chest (fictional generic rifle shape)
		add(
			"root",
			Vector3.new(0.3, 3.2, 0.35),
			CFrame.new(0, 3.1, -0.78) * CFrame.Angles(0, 0, math.rad(52)),
			BLACK,
			MAT.Metal,
			"Rifle"
		)
	end
	if look.crate then
		local c = add(
			"root",
			Vector3.new(1.8, 1.3, 1.3),
			CFrame.new(0, 3.1, -1.45),
			Color3.fromRGB(96, 104, 60),
			MAT.Wood,
			"Crate"
		)
		c.Transparency = 1
		rig.crate = c
	end
	if look.torch then
		local t =
			add("root", Vector3.new(0.3, 0.3, 0.4), CFrame.new(0.55, 3.6, -0.7), BLACK, MAT.Metal, "Torch")
		local light = Instance.new("SpotLight")
		light.Face, light.Angle, light.Range, light.Brightness = Enum.NormalId.Front, 45, 34, 2.2
		light.Color = Color3.fromRGB(255, 240, 210)
		light.Enabled = false
		light.Parent = t
		rig.torch = light
	end
	if look.sparks then
		local tip =
			add("armR", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, -2.35, -0.2), BLACK, MAT.Metal, "WeldTip")
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- built-in engine texture, not an asset id
		pe.Rate, pe.Lifetime, pe.Speed, pe.SpreadAngle =
			0, NumberRange.new(0.2, 0.5), NumberRange.new(6, 14), Vector2.new(70, 70)
		pe.Size = NumberSequence.new(0.18, 0)
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 220, 140), Color3.fromRGB(255, 140, 40))
		pe.LightEmission, pe.Acceleration = 1, Vector3.new(0, -40, 0)
		pe.Parent = tip
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Enabled = Color3.fromRGB(170, 200, 255), 12, 0, true
		light.Parent = tip
		rig.sparks, rig.sparkLight = pe, light
	end
	m.Parent = parent
	return rig
end

-- world CFrame of every part for a root CFrame and joint transforms (rotation applied at each joint)
function R.solve(rig: Rig, root: CFrame, rot: { [string]: CFrame }): { CFrame }
	local out = table.create(#rig.parts)
	local jointWorld: { [string]: CFrame } = {}
	for name, j in R.JOINTS do
		jointWorld[name] = root * j * (rot[name] or CFrame.identity)
	end
	for i, off in rig.offset do
		out[i] = jointWorld[rig.joint[i]] * off
	end
	return out
end

return R
