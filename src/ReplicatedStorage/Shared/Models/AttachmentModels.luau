--!strict
-- Phase E30: fitted attachments drawn on the gun (owner: "make the attachments of the weapons real, I see the result").
-- Procedural parts (no asset ids) placed at the gun's Optic / Muzzle / UnderRail attachment points, sized from the gun's
-- length. Used on the first-person viewmodel (WeaponController) and the third-person gun (InventoryService.wear), and
-- for the built-in scope of sniper-class guns (Config/Weapons.builtinOptic). Parts are anchored and tagged with the
-- attribute AttachmentPart; callers weld or move them with the gun like its other parts.
local AM = {}

local BLACK = Color3.fromRGB(28, 29, 31)
local DARK = Color3.fromRGB(48, 50, 53)
local STEEL = Color3.fromRGB(96, 100, 106)

type Ctx = { m: Model, k: number }

local function part(
	c: Ctx,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3?,
	mat: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = "Att_" .. name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless =
		true, false, false, false, false, true
	p.Size = size * c.k
	p.Color = color or BLACK
	p.Material = mat or Enum.Material.Metal
	if shape then
		p.Shape = shape
	end
	p.CFrame = cf
	p:SetAttribute("AttachmentPart", true)
	p.Parent = c.m
	return p
end

-- a cylinder along the gun's Z axis (Roblox cylinders run along X)
local function tube(
	c: Ctx,
	name: string,
	d: number,
	len: number,
	cf: CFrame,
	color: Color3?,
	mat: Enum.Material?
): Part
	return part(
		c,
		name,
		Vector3.new(len, d, d),
		cf * CFrame.Angles(0, math.rad(90), 0),
		color,
		mat,
		Enum.PartType.Cylinder
	)
end

local function off(c: Ctx, base: CFrame, x: number, y: number, z: number): CFrame
	return base * CFrame.new(x * c.k, y * c.k, z * c.k)
end

local function scope(c: Ctx, o: CFrame, len: number, bell: number, tint: Color3)
	local top = off(c, o, 0, 0.32, 0)
	tube(c, "ScopeTube", 0.2, len, top)
	tube(c, "ScopeBell", bell, 0.28, off(c, top, 0, 0, -len / 2 - 0.1))
	tube(c, "ScopeEye", 0.24, 0.2, off(c, top, 0, 0, len / 2 + 0.06))
	tube(c, "ScopeLens", bell * 0.86, 0.02, off(c, top, 0, 0, -len / 2 - 0.25), tint, Enum.Material.Glass)
	part(
		c,
		"ScopeTurret",
		Vector3.new(0.12, 0.12, 0.12),
		off(c, top, 0, 0.14, 0),
		DARK,
		nil,
		Enum.PartType.Cylinder
	)
	part(
		c,
		"ScopeWindage",
		Vector3.new(0.12, 0.12, 0.12),
		off(c, top, 0.14, 0, 0),
		DARK,
		nil,
		Enum.PartType.Cylinder
	)
	for i, z in { -len * 0.3, len * 0.3 } do
		part(c, "ScopeRing" .. i, Vector3.new(0.14, 0.2, 0.08), off(c, o, 0, 0.18, z), STEEL)
	end
end

local BUILD: { [string]: (Ctx, CFrame) -> () } = {
	reddot = function(c, o)
		part(c, "DotBase", Vector3.new(0.16, 0.08, 0.32), off(c, o, 0, 0.06, 0))
		part(c, "DotHood", Vector3.new(0.18, 0.2, 0.05), off(c, o, 0, 0.18, -0.12))
		part(
			c,
			"DotLens",
			Vector3.new(0.14, 0.15, 0.01),
			off(c, o, 0, 0.2, -0.1),
			Color3.fromRGB(150, 200, 220),
			Enum.Material.Glass
		).Transparency =
			0.6
		part(
			c,
			"Dot",
			Vector3.new(0.025, 0.025, 0.01),
			off(c, o, 0, 0.21, -0.11),
			Color3.fromRGB(255, 40, 40),
			Enum.Material.Neon
		)
	end,
	holo = function(c, o)
		part(c, "HoloBody", Vector3.new(0.22, 0.1, 0.4), off(c, o, 0, 0.06, 0))
		part(c, "HoloPostL", Vector3.new(0.03, 0.22, 0.05), off(c, o, -0.1, 0.2, -0.14))
		part(c, "HoloPostR", Vector3.new(0.03, 0.22, 0.05), off(c, o, 0.1, 0.2, -0.14))
		part(c, "HoloTop", Vector3.new(0.23, 0.03, 0.05), off(c, o, 0, 0.32, -0.14))
		part(
			c,
			"HoloGlass",
			Vector3.new(0.18, 0.18, 0.01),
			off(c, o, 0, 0.2, -0.14),
			Color3.fromRGB(140, 220, 200),
			Enum.Material.Glass
		).Transparency =
			0.55
		part(
			c,
			"HoloRing",
			Vector3.new(0.01, 0.06, 0.06),
			off(c, o, 0, 0.21, -0.15) * CFrame.Angles(0, math.rad(90), 0),
			Color3.fromRGB(255, 60, 60),
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		)
	end,
	scope4 = function(c, o)
		scope(c, o, 0.85, 0.28, Color3.fromRGB(120, 170, 210))
	end,
	scope8 = function(c, o)
		scope(c, o, 1.25, 0.36, Color3.fromRGB(90, 150, 200))
	end,
	thermal = function(c, o)
		part(c, "ThermalBody", Vector3.new(0.28, 0.28, 0.72), off(c, o, 0, 0.3, 0), DARK)
		tube(
			c,
			"ThermalLens",
			0.3,
			0.12,
			off(c, o, 0, 0.3, -0.42),
			Color3.fromRGB(40, 90, 60),
			Enum.Material.Glass
		)
		part(
			c,
			"ThermalScreen",
			Vector3.new(0.16, 0.12, 0.02),
			off(c, o, 0, 0.3, 0.37),
			Color3.fromRGB(90, 255, 140),
			Enum.Material.Neon
		)
		part(c, "ThermalMount", Vector3.new(0.14, 0.12, 0.4), off(c, o, 0, 0.1, 0), STEEL)
	end,
	suppressor = function(c, mz)
		tube(c, "Suppressor", 0.2, 0.95, off(c, mz, 0, 0, -0.47))
		tube(c, "SuppressorCap", 0.17, 0.04, off(c, mz, 0, 0, -0.96), STEEL)
	end,
	compensator = function(c, mz)
		tube(c, "Compensator", 0.15, 0.28, off(c, mz, 0, 0, -0.14))
		for i = 1, 3 do
			part(
				c,
				"CompPort" .. i,
				Vector3.new(0.05, 0.04, 0.04),
				off(c, mz, 0, 0.07, -0.05 - i * 0.06),
				STEEL
			)
		end
	end,
	brake = function(c, mz)
		part(c, "Brake", Vector3.new(0.22, 0.14, 0.32), off(c, mz, 0, 0, -0.16))
		for i = 1, 3 do
			part(
				c,
				"BrakeSlot" .. i,
				Vector3.new(0.24, 0.05, 0.04),
				off(c, mz, 0, 0, -0.06 - i * 0.07),
				STEEL
			)
		end
	end,
	grip = function(c, u)
		part(c, "Grip", Vector3.new(0.14, 0.5, 0.16), off(c, u, 0, -0.27, 0), BLACK, Enum.Material.Plastic)
		part(c, "GripClamp", Vector3.new(0.16, 0.06, 0.24), off(c, u, 0, -0.03, 0), STEEL)
	end,
	-- the stabilizer: a heavy foregrip with folded bipod legs and a weighted end cap
	stabilizer = function(c, u)
		part(c, "StabGrip", Vector3.new(0.17, 0.48, 0.2), off(c, u, 0, -0.27, 0), DARK, Enum.Material.Plastic)
		part(c, "StabClamp", Vector3.new(0.2, 0.07, 0.34), off(c, u, 0, -0.03, 0), STEEL)
		tube(c, "StabWeight", 0.16, 0.1, off(c, u, 0, -0.53, 0) * CFrame.Angles(math.rad(90), 0, 0), STEEL)
		for i, x in { -0.08, 0.08 } do
			part(c, "StabLeg" .. i, Vector3.new(0.04, 0.04, 0.6), off(c, u, x, -0.12, -0.26), BLACK)
			part(c, "StabFoot" .. i, Vector3.new(0.07, 0.03, 0.07), off(c, u, x, -0.12, -0.57), DARK)
		end
	end,
	laser = function(c, u)
		part(c, "Laser", Vector3.new(0.12, 0.12, 0.3), off(c, u, 0, -0.1, -0.05), DARK)
		part(
			c,
			"LaserEye",
			Vector3.new(0.04, 0.04, 0.01),
			off(c, u, 0, -0.1, -0.21),
			Color3.fromRGB(255, 30, 30),
			Enum.Material.Neon
		)
	end,
	flashlight = function(c, u)
		tube(c, "Torch", 0.14, 0.32, off(c, u, 0.14, -0.04, 0.05))
		tube(
			c,
			"TorchLens",
			0.12,
			0.02,
			off(c, u, 0.14, -0.04, -0.12),
			Color3.fromRGB(255, 245, 210),
			Enum.Material.Neon
		)
	end,
	extmag = function(c, m)
		part(
			c,
			"ExtMag",
			Vector3.new(0.2, 0.42, 0.32),
			off(c, m, 0, -0.95, 0.05),
			BLACK,
			Enum.Material.Plastic
		)
		part(c, "ExtMagBase", Vector3.new(0.22, 0.06, 0.34), off(c, m, 0, -1.18, 0.05), DARK)
	end,
	fastmag = function(c, m)
		part(
			c,
			"FastMagA",
			Vector3.new(0.18, 0.4, 0.3),
			off(c, m, -0.1, -0.9, 0.05),
			BLACK,
			Enum.Material.Plastic
		)
		part(
			c,
			"FastMagB",
			Vector3.new(0.18, 0.4, 0.3),
			off(c, m, 0.1, -0.9, 0.05),
			BLACK,
			Enum.Material.Plastic
		)
		part(
			c,
			"FastMagTape",
			Vector3.new(0.4, 0.08, 0.32),
			off(c, m, 0, -0.85, 0.05),
			Color3.fromRGB(70, 90, 140),
			Enum.Material.Fabric
		)
	end,
}
AM.LOOKS = BUILD

local POINT = { optic = "Optic", muzzle = "Muzzle", under = "UnderRail", light = "UnderRail", mag = "Optic" }

local function findPoint(m: Model, name: string): Attachment?
	for _, d in m:GetDescendants() do
		if d:IsA("Attachment") and d.Name == name then
			return d
		end
	end
	return nil
end

-- removes what fit() added
function AM.clear(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("AttachmentPart") then
			d:Destroy()
		end
	end
end

-- draws `fitted` ({ [slot] = attachmentId }, Logic/Stats.fitted) on the gun model. attCfg = Config.Attachments.
-- Returns how many parts were added. Melee and guns without the attachment points get nothing.
function AM.fit(m: Model, fitted: { [string]: string }, attCfg: any): number
	AM.clear(m)
	local _, size = m:GetBoundingBox()
	local c: Ctx = { m = m, k = math.clamp(math.max(size.Z, size.X) / 3.4, 0.45, 1.25) }
	local before = #m:GetDescendants()
	for slot, attId in fitted do
		local att = attCfg[attId]
		local build = att and BUILD[att.look]
		local point = findPoint(m, POINT[slot] or "")
		if build and point then
			build(c, point.WorldCFrame)
		end
	end
	return #m:GetDescendants() - before
end

return AM
