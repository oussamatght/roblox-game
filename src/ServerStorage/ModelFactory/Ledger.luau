--!strict
-- Phase E11: Black Ledger security units (procedural, fictional). Ceiling/pole turret (~10 parts) and patrol drone
-- (~9 parts). Both expose: Body (rotates to aim, combat root), Eye (red sensor, muzzle) and Laser (lock-on beam,
-- hidden until a unit locks on). Everything is anchored; BlackLedgerService moves them.
local Palette = require(script.Parent.Palette)
local B = require(script.Parent.Build)
local C, M = Palette.Color, Palette.Mat

local L = {}
local RED = Color3.fromRGB(220, 40, 30)

local function laser(m: Model): BasePart
	return B.part(
		m,
		Vector3.new(0.12, 0.12, 1),
		CFrame.new(),
		{ name = "Laser", color = RED, mat = M.Neon, canCollide = false, canQuery = false, transparency = 1 }
	)
end

-- ceiling = hangs from a ceiling at cf (sublevels); otherwise stands on a pole at cf (surface checkpoint).
function L.turret(parent: Instance, cf: CFrame, ceiling: boolean): Model
	local m = B.model(parent, "LedgerTurret")
	local dir = ceiling and -1 or 1
	if ceiling then
		B.part(m, Vector3.new(3, 0.4, 3), cf, { name = "Mount", color = C.DarkSteel, mat = M.Metal })
		B.part(
			m,
			Vector3.new(0.8, 1.6, 0.8),
			cf * CFrame.new(0, -1, 0),
			{ name = "Stem", color = C.Steel, mat = M.Metal }
		)
	else
		B.part(
			m,
			Vector3.new(2.4, 0.5, 2.4),
			cf * CFrame.new(0, 0.25, 0),
			{ name = "Mount", color = C.DarkSteel, mat = M.Metal }
		)
		B.part(
			m,
			Vector3.new(0.9, 5.5, 0.9),
			cf * CFrame.new(0, 3, 0),
			{ name = "Stem", color = C.Steel, mat = M.Metal }
		)
	end
	local bodyCF = cf * CFrame.new(0, ceiling and -2.4 or 6.4, 0)
	local body = B.part(
		m,
		Vector3.new(2.2, 1.6, 2.4),
		bodyCF,
		{ name = "Body", color = Color3.fromRGB(40, 44, 48), mat = M.Metal }
	)
	B.part(
		m,
		Vector3.new(2.3, 0.25, 2.5),
		bodyCF * CFrame.new(0, 0.6 * dir, 0),
		{ name = "Plate", color = C.Amber, mat = M.Metal, canCollide = false }
	)
	for _, x in { -0.45, 0.45 } do
		B.part(
			m,
			Vector3.new(0.3, 0.3, 2.2),
			bodyCF * CFrame.new(x, -0.1, -2),
			{ name = "Barrel", color = C.Black, mat = M.Metal, canCollide = false }
		)
	end
	local eye = B.part(
		m,
		Vector3.new(0.5, 0.5, 0.2),
		bodyCF * CFrame.new(0, 0.35, -1.25),
		{ name = "Eye", color = RED, mat = M.Neon, canCollide = false }
	)
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = RED, 8, 1
	glow.Parent = eye
	laser(m)
	m:SetAttribute("LocKey", "ledger.turret")
	return B.finish(m, body, { "BlackLedger" })
end

function L.drone(parent: Instance, cf: CFrame): Model
	local m = B.model(parent, "LedgerDrone")
	local body = B.part(
		m,
		Vector3.new(1.8, 0.8, 1.8),
		cf,
		{ name = "Body", color = Color3.fromRGB(40, 44, 48), mat = M.Metal }
	)
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		local arm = cf * CFrame.Angles(0, a, 0)
		B.part(
			m,
			Vector3.new(0.25, 0.2, 1.8),
			arm * CFrame.new(0, 0.2, -1.4),
			{ name = "Arm", color = C.Steel, mat = M.Metal, canCollide = false }
		)
		B.cylinder(
			m,
			0.9,
			0.08,
			arm * CFrame.new(0, 0.35, -2.3),
			{ name = "Rotor", color = C.Black, mat = M.Plastic, canCollide = false }
		)
	end
	local eye = B.part(
		m,
		Vector3.new(0.45, 0.45, 0.2),
		cf * CFrame.new(0, -0.1, -0.95),
		{ name = "Eye", color = RED, mat = M.Neon, canCollide = false }
	)
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = RED, 6, 1
	glow.Parent = eye
	laser(m)
	m:SetAttribute("LocKey", "ledger.drone")
	return B.finish(m, body, { "BlackLedger" })
end

return L
