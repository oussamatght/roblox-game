--!strict
-- E47: real 3D bodies for the vehicles (ServerStorage/ArtLibrary/Vehicles/<Id>, see docs/ASSET_MANIFEST.md). The part
-- vehicle built by ModelFactory/Vehicles stays the working machine: chassis, seats, lamps, turret and rotor motors.
-- This module removes its boxy panels and hangs the textured meshes on the same joints. Library pieces are authored in
-- studs around the chassis centre and named by job: Body, Track (fixed), Wheel (spins), Turret, Gun (aim), Hub (rotor).
local ServerStorage = game:GetService("ServerStorage")
local MeshTint = require(game:GetService("ReplicatedStorage").Shared.Util.MeshTint)

local A = {}

-- working parts of the part-built vehicle that stay (hidden ones only carry lights and joints)
local KEEP = {
	Chassis = true,
	RestSkid = true,
	TurretRing = true,
	Mantlet = true,
	GunShield = true,
	WinchArm = true,
	WinchHook = true,
	SlingHook = true,
	RotorHub = true,
	Blade = true,
	Headlight = true,
	Taillight = true,
}
local HIDE = { Headlight = true, Taillight = true }

-- where each mesh has its rotor mast top (studs from the chassis centre)
local MAST: { [string]: Vector3 } = {
	KESTREL = Vector3.new(0, 7.5, -1.2),
	ALBATROSS = Vector3.new(0, 9.4, -2.6),
	HORNET_H = Vector3.new(0, 8.2, -1.2),
	GUARDIAN = Vector3.new(0, 13.6, -3),
}
-- roof mount of the machine gun on the wheeled armour
local ROOF_GUN: { [string]: Vector3 } = {
	WOLFHOUND = Vector3.new(0, 5.6, 1),
	BASTION = Vector3.new(0, 4.3, 1),
}
local GUN_LENGTH = 4.8

-- average paint colour of each texture: a paint job multiplies the texture by (wanted colour / this)
local BASE: { [string]: Color3 } = {
	SEDAN = Color3.fromRGB(74, 112, 134),
	PICKUP = Color3.fromRGB(176, 160, 128),
	MULE = Color3.fromRGB(132, 116, 84),
	GUARDIAN = Color3.fromRGB(158, 138, 104),
	MARGARET = Color3.fromRGB(140, 66, 44),
	ATLAS = Color3.fromRGB(186, 178, 164),
	SPARROW = Color3.fromRGB(92, 102, 114),
}
local BASE_DEFAULT = Color3.fromRGB(74, 84, 54)
local TINT_MAX = 3.5
-- the game's bright sky washes the textures out: factory paint is drawn a little deeper
local FACTORY = Vector3.new(0.62, 0.62, 0.6)
local BURNT = Vector3.new(0.2, 0.17, 0.15)

local function folder(name: string): Instance?
	local lib = ServerStorage:FindFirstChild("ArtLibrary")
	return lib and lib:FindFirstChild(name)
end

function A.find(id: string): Model?
	local f = folder("Vehicles")
	local m = f and f:FindFirstChild(id)
	return if m and m:IsA("Model") and m:FindFirstChildWhichIsA("MeshPart") then m else nil
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = a, b, b
end

local function dress(p: BasePart, query: boolean)
	p.Anchored, p.CanCollide, p.CanTouch, p.Massless = false, false, false, true
	p.CanQuery = query
	p.CollisionGroup = "Vehicle"
end

-- moves a joint's child (and what is welded to it) to `cf`, keeping the joint's rest pose there
local function reseat(joint: Motor6D, cf: CFrame)
	local p0, p1 = joint.Part0 :: BasePart, joint.Part1 :: BasePart
	p1.CFrame = cf
	joint.C0, joint.C1 = p0.CFrame:ToObjectSpace(cf), CFrame.identity
end

function A.apply(m: Model, chassis: BasePart, id: string, art: Model)
	for _, d in m:GetDescendants() do
		local name = d.Name
		-- planes keep their folding gear and the fans that spin in the engines
		local plane = d:GetAttribute("GearPart") or string.sub(name, 1, 4) == "Prop"
		if d:IsA("BasePart") and not d:IsA("Seat") and not KEEP[name] and not plane then
			d:Destroy()
		elseif d:IsA("BasePart") and HIDE[d.Name] then
			d.Transparency = 1
		end
	end
	for _, j in chassis:GetChildren() do
		if j:IsA("Motor6D") and (not j.Part1 or not j.Part1:IsDescendantOf(m)) then
			j:Destroy()
		end
	end
	local base = chassis.CFrame
	local ring = m:FindFirstChild("TurretRing") :: BasePart?
	local mantlet = m:FindFirstChild("Mantlet") :: BasePart?
	local yaw = chassis:FindFirstChild("TurretYaw") :: Motor6D?
	local pitch = ring and ring:FindFirstChild("GunPitch") :: Motor6D?
	local hub = m:FindFirstChild("RotorHub") :: BasePart?
	local rotor = chassis:FindFirstChild("Rotor") :: Motor6D?
	local turretArt, gunArt = art:FindFirstChild("Turret"), art:FindFirstChild("Gun")

	-- tanks: the turret joints move to where this body has its turret ring and gun mount
	if ring and mantlet and yaw and pitch then
		if turretArt and gunArt then
			local t, g = turretArt :: BasePart, gunArt :: BasePart
			-- E64: without a turret only the gun swings, around its own root
			local fixed = m:GetAttribute("FixedTurret") == true
			local root = g.Position + Vector3.new(0, 0, g.Size.Z / 2)
			reseat(yaw, base * CFrame.new(if fixed then root else t.Position))
			reseat(pitch, base * CFrame.new(g.Position + Vector3.new(0, 0, g.Size.Z / 2)))
			ring.Transparency, mantlet.Transparency = 1, 1
			local muzzle = mantlet:FindFirstChild("Muzzle")
			if muzzle and muzzle:IsA("Attachment") then
				muzzle.Position = Vector3.new(0, 0, -g.Size.Z)
			end
		else
			local at = ROOF_GUN[id]
			if at then
				local shield = m:FindFirstChild("GunShield") :: BasePart?
				reseat(yaw, base * CFrame.new(at))
				reseat(pitch, base * CFrame.new(at + Vector3.new(0, 0.7, -1)))
				if shield then
					shield.CFrame = ring.CFrame * CFrame.new(0, 1, -1.2)
				end
			end
			-- a real machine gun mesh instead of the cylinder barrel
			local guns = folder("Weapons")
			local lmg = guns and guns:FindFirstChild("LMG")
			local src = lmg and lmg:FindFirstChildWhichIsA("MeshPart")
			if src then
				local p = src:Clone()
				p.Name, p.Size = "MountedGun", src.Size * (GUN_LENGTH / src.Size.Z)
				p.CFrame = mantlet.CFrame * CFrame.new(0, 0.1, -GUN_LENGTH * 0.28)
				dress(p, false)
				weld(mantlet, p)
				p.Parent = m
			end
		end
	end
	if hub and rotor then
		local at = MAST[id]
		if at then
			local old = hub.CFrame
			local to = base * CFrame.new(at)
			local blades = {}
			for _, d in m:GetChildren() do
				if d.Name == "Blade" and d:IsA("BasePart") then
					table.insert(blades, { d, old:ToObjectSpace(d.CFrame) })
				end
			end
			reseat(rotor, to)
			for _, b in blades do
				(b[1] :: BasePart).CFrame = to * (b[2] :: CFrame)
			end
		end
	end

	local wheels = 0
	for _, src in art:GetChildren() do
		if not src:IsA("MeshPart") then
			continue
		end
		local p = src:Clone()
		p.CFrame = base * src.CFrame
		dress(p, src.Name == "Body" or src.Name == "Turret" or src.Name == "Track")
		p:SetAttribute("Art", true)
		if src.Name == "Wheel" then
			wheels += 1
			p.Name = "Wheel" .. wheels
			local j = Instance.new("Motor6D")
			j.Name, j.Part0, j.Part1 = p.Name, chassis, p
			j.C0 = src.CFrame
			j.Parent = chassis
		elseif src.Name == "Turret" and ring and not m:GetAttribute("FixedTurret") then
			weld(ring, p)
		elseif src.Name == "Gun" and mantlet then
			weld(mantlet, p)
		elseif src.Name == "Hub" and hub then
			hub.Transparency = 1
			weld(hub, p)
		else
			weld(chassis, p)
		end
		if src.Name == "Body" or src.Name == "Turret" or src.Name == "Gun" then
			p:SetAttribute("Paint", true)
		end
		p.Parent = m
	end
	m:SetAttribute("ArtSource", art.Name)
	A.paint(m, id, nil)
end

function A.paint(m: Model, id: string, color: Color3?)
	local b = BASE[id] or BASE_DEFAULT
	local mult = if color then MeshTint.ratio(color, b, TINT_MAX) * FACTORY.X ^ 0.5 else FACTORY
	for _, d in m:GetChildren() do
		if d:IsA("MeshPart") and d:GetAttribute("Paint") then
			MeshTint.set(d, mult)
		end
	end
end

-- a destroyed vehicle: every mesh turns to scorched metal
function A.burn(m: Model)
	for _, d in m:GetChildren() do
		if d:IsA("MeshPart") and d:GetAttribute("Art") then
			MeshTint.set(d, BURNT)
		end
	end
end

return A
