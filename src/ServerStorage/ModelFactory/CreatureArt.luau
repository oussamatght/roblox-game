--!strict
-- Phase E20: textured creature bodies (ServerStorage/ArtLibrary/Creatures/<Key>, see docs/ASSET_MANIFEST.md) on the
-- zombie rig. The procedural boxes stay as the invisible physics rig; every mesh is welded to its limb and the shoulder,
-- hip and neck joints move to where this body has them. The same body serves several worlds: small glowing props
-- (crystals, coils, chains...) in the world's colours are added for its theme. The colour map is MeshPart.TextureID (a
-- SurfaceAppearance made outside Studio's importer cannot be published, so it is not used).
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local B = require(script.Parent.Build)

local A = {}

local LIMBS = {
	["head"] = { "Head", "Neck" },
	["left arm"] = { "Left Arm", "Left Shoulder" },
	["right arm"] = { "Right Arm", "Right Shoulder" },
	["left leg"] = { "Left Leg", "Left Hip" },
	["right leg"] = { "Right Leg", "Right Hip" },
}
local RIG_HEIGHT = 5.2 -- feet to crown of the box rig at scale 1

function A.find(cfg: any): Model?
	local lib = ServerStorage:FindFirstChild("ArtLibrary")
	local folder = lib and lib:FindFirstChild("Creatures")
	local found = cfg.art and folder and folder:FindFirstChild(cfg.art)
	return if found and found:IsA("Model") then found else nil
end

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- Theme props. at(x, y, z) is in half sizes of the torso (1 = its surface); size in studs at scale 1.
type Put = (Vector3, Vector3, CFrame?, any?, Enum.Material?, Enum.PartType?) -> ()
local function props(kind: string, put: Put, glow: Color3)
	local metal, M = Color3.fromRGB(92, 84, 78), Enum.Material
	local function ridge(n: number, size: Vector3, color: Color3, mat: Enum.Material, tilt: number)
		for i = 1, n do
			local y = 0.85 - (i - 1) * (1.5 / math.max(n - 1, 1))
			put(Vector3.new(0, y, 1), size, CFrame.Angles(math.rad(tilt), 0, 0), color, mat)
		end
	end
	local function shoulders(size: Vector3, color: Color3, mat: Enum.Material, lean: number)
		for _, x in { -1, 1 } do
			put(Vector3.new(x * 0.8, 0.95, 0), size, CFrame.Angles(0, 0, math.rad(-lean * x)), color, mat)
		end
	end
	if kind == "spikes" then -- rebar and asphalt
		ridge(3, Vector3.new(0.12, 0.9, 0.12), metal, M.CorrodedMetal, 55)
	elseif kind == "pipes" then
		shoulders(Vector3.new(0.3, 0.9, 0.3), metal, M.DiamondPlate, 12)
		put(Vector3.new(0, 0.2, 1), Vector3.new(0.9, 0.3, 0.2), nil, glow, M.Neon)
	elseif kind == "roots" then
		shoulders(Vector3.new(0.18, 1.1, 0.18), Color3.fromRGB(74, 58, 40), M.Wood, 35)
		ridge(2, Vector3.new(0.9, 0.3, 0.4), Color3.fromRGB(70, 96, 48), M.Grass, 0)
	elseif kind == "straps" then
		put(Vector3.new(0, 0.3, 1), Vector3.new(0.9, 1.1, 0.35), nil, Color3.fromRGB(88, 92, 62), M.Fabric)
		put(Vector3.new(0.5, 0.9, 1), Vector3.new(0.15, 0.15, 0.4), nil, glow, M.Neon)
	elseif kind == "crystals" then
		shoulders(Vector3.new(0.3, 1.1, 0.3), glow, M.Ice, 28)
		ridge(3, Vector3.new(0.26, 0.9, 0.26), glow, M.Ice, 40)
	elseif kind == "fins" then
		ridge(3, Vector3.new(0.08, 0.8, 0.8), glow:Lerp(Color3.new(0, 0, 0), 0.45), M.SmoothPlastic, 25)
	elseif kind == "sacs" or kind == "tumors" then
		for i, at in { Vector3.new(0.7, 0.8, 0.7), Vector3.new(-0.6, 0.5, 1), Vector3.new(0.2, 0.1, 1) } do
			local d = 0.75 - i * 0.12
			put(
				at,
				Vector3.new(d, d, d),
				nil,
				glow,
				if kind == "sacs" then M.Neon else M.Glass,
				Enum.PartType.Ball
			)
		end
	elseif kind == "plates" then
		shoulders(Vector3.new(0.9, 0.18, 0.9), Color3.fromRGB(78, 84, 66), M.Metal, 18)
		put(Vector3.new(0, 0.5, 1), Vector3.new(1.1, 0.9, 0.2), nil, Color3.fromRGB(66, 70, 60), M.Metal)
	elseif kind == "ash" then
		shoulders(Vector3.new(0.35, 0.5, 0.35), Color3.fromRGB(60, 58, 50), M.Slate, 20)
		put(Vector3.new(0, 0.3, 1), Vector3.new(0.5, 0.7, 0.3), nil, glow, M.Neon)
	elseif kind == "lamps" then
		put(Vector3.new(0.6, 0.95, -0.8), Vector3.new(0.3, 0.3, 0.3), nil, glow, M.Neon, Enum.PartType.Ball)
		put(Vector3.new(0, 0.2, 1), Vector3.new(1, 0.16, 0.16), nil, metal, M.CorrodedMetal)
	elseif kind == "rocks" then
		shoulders(Vector3.new(0.7, 0.55, 0.7), Color3.fromRGB(166, 140, 100), M.Sandstone, 25)
		ridge(2, Vector3.new(0.7, 0.5, 0.4), Color3.fromRGB(150, 126, 90), M.Sandstone, 15)
	elseif kind == "straw" then
		shoulders(Vector3.new(0.8, 0.35, 0.8), Color3.fromRGB(196, 168, 92), M.Fabric, 15)
		put(Vector3.new(0, -0.9, 0), Vector3.new(1.4, 0.35, 1), nil, Color3.fromRGB(184, 156, 84), M.Fabric)
	elseif kind == "feathers" then
		shoulders(Vector3.new(0.12, 1.2, 0.5), Color3.fromRGB(70, 72, 92), M.Fabric, 50)
		ridge(2, Vector3.new(0.5, 0.9, 0.1), Color3.fromRGB(84, 86, 108), M.Fabric, 45)
	elseif kind == "coils" then
		shoulders(Vector3.new(0.4, 0.6, 0.4), Color3.fromRGB(176, 104, 60), M.Metal, 0)
		for _, x in { -1, 1 } do
			put(
				Vector3.new(x * 0.8, 1.35, 0),
				Vector3.new(0.3, 0.3, 0.3),
				nil,
				glow,
				M.Neon,
				Enum.PartType.Ball
			)
		end
	elseif kind == "chains" then
		put(
			Vector3.new(0, 0.1, -1),
			Vector3.new(0.18, 1.7, 0.14),
			CFrame.Angles(0, 0, 0.7),
			metal,
			M.CorrodedMetal
		)
		put(
			Vector3.new(0, 0.1, 1),
			Vector3.new(0.18, 1.7, 0.14),
			CFrame.Angles(0, 0, -0.7),
			metal,
			M.CorrodedMetal
		)
	elseif kind == "coral" then
		shoulders(Vector3.new(0.2, 0.9, 0.2), Color3.fromRGB(226, 120, 110), M.Slate, 30)
		ridge(3, Vector3.new(0.4, 0.4, 0.4), Color3.fromRGB(110, 160, 150), M.Slate, 45)
	elseif kind == "shards" then
		ridge(3, Vector3.new(0.14, 1, 0.14), glow, M.Neon, 60)
		shoulders(Vector3.new(0.3, 0.8, 0.3), Color3.fromRGB(24, 18, 34), M.Glass, 40)
	elseif kind == "servos" then
		shoulders(Vector3.new(0.5, 0.5, 0.5), Color3.fromRGB(206, 212, 218), M.Metal, 0)
		put(Vector3.new(0, 0.3, 1), Vector3.new(0.16, 1.3, 0.1), nil, glow, M.Neon)
	elseif kind == "bones" then
		ridge(4, Vector3.new(0.14, 0.8, 0.14), Color3.fromRGB(214, 204, 180), M.SmoothPlastic, 50)
		put(Vector3.new(0, 0.3, -1), Vector3.new(0.14, 0.9, 0.08), nil, glow, M.Neon)
	end
end

-- Dresses the rig `m` (built by ModelFactory/Zombies) with `art`. Returns the torso mesh size in studs at scale 1.
function A.apply(m: Model, art: Model, cfg: any, s: number, world: any?): Vector3
	local k = RIG_HEIGHT * s / (art:GetAttribute("Height") :: number)
	local feet = CFrame.new(0, -3 * s, 0)
	local torso = m:FindFirstChild("Torso") :: BasePart
	local ext = Vector3.one * 2
	local torsoCF = CFrame.identity
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			d.Transparency = 1
		end
	end
	for _, src in art:GetChildren() do
		if not src:IsA("MeshPart") then
			continue
		end
		local p = src:Clone()
		local cf = feet * (src.CFrame.Rotation + src.Position * k)
		local size = src.Size * k
		p.Size = size
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
		p.CastShadow = s >= 1
		local def = LIMBS[src.Name]
		local host, rest = torso, CFrame.identity
		if def then
			host = m:FindFirstChild(def[1]) :: BasePart
			local j = torso:FindFirstChild(def[2]) :: Motor6D
			rest = j.C0 * j.C1:Inverse()
			local side = if cf.X < 0 then -1 else 1
			local pivot = if src.Name == "head"
				then cf.Position
					- Vector3.new(0, size.Y * 0.4, 0) -- E48 bodies made in a T pose: the arm is turned down, its shoulder is the inner end of the mesh

				elseif def[2]:find("Shoulder") and math.abs(cf.RightVector.Y) > 0.2 then (
					cf * CFrame.new(-side * size.X * 0.42, 0, 0)
				).Position
				elseif def[2]:find("Shoulder") then cf.Position + Vector3.new(
					-side * size.X * 0.32,
					size.Y * 0.4,
					0
				)
				else cf.Position + Vector3.new(0, size.Y * 0.42, 0)
			j.C0 = j.C0.Rotation + pivot
			j.C1 = rest:Inverse() * j.C0
		elseif src.Name == "torso" then
			ext = size / s
			torsoCF = cf
		end
		if src.Name == "left wing" or src.Name == "right wing" then
			local side = if cf.X < 0 then -1 else 1
			local pivot = CFrame.new(cf.Position - Vector3.new(side * size.X * 0.48, 0, 0))
			local j = Instance.new("Motor6D")
			j.Name = if side < 0 then "WingL" else "WingR"
			j.Part0, j.Part1, j.C0, j.C1 = torso, p, pivot, cf:Inverse() * pivot
			j.Parent = torso
		else
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = host, p, rest:Inverse() * cf
			w.Parent = p
		end
		p.Name = "Art_" .. src.Name
		p.Parent = m
	end
	m:SetAttribute("ArtSource", art.Name)

	local function weldTo(p: BasePart, cf: CFrame, host: BasePart)
		p.CanCollide, p.CanQuery, p.Massless, p.CastShadow = false, false, true, false
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = host, p, cf
		w.Parent = p
	end
	if world then
		local glow = rgb(world.glow)
		local half = ext * s / 2
		local n = 0
		local function put(
			at: Vector3,
			size: Vector3,
			rot: CFrame?,
			color: any?,
			mat: Enum.Material?,
			shape: Enum.PartType?
		)
			n += 1
			local p = B.part(m, size * s, CFrame.new(), {
				name = "Prop" .. n,
				color = color or glow,
				mat = mat or Enum.Material.Neon,
				canCollide = false,
				anchored = false,
				shape = shape,
			})
			local pos = torsoCF.Position + Vector3.new(at.X * half.X, at.Y * half.Y, at.Z * half.Z)
			weldTo(p, CFrame.new(pos) * (rot or CFrame.identity), torso)
		end
		if not cfg.signature and cfg.tier ~= "boss" then
			props(world.extra, put, glow)
		end
		if cfg.tier == "boss" then
			-- chest core: where to aim while the boss is exposed (client pulses it)
			put(Vector3.new(0, 0.25, -0.95), Vector3.new(0.5, 0.5, 0.5), nil, glow, nil, Enum.PartType.Ball)
			local core = m:FindFirstChild("Prop" .. n) :: BasePart
			core.Name = "Core"
			core:SetAttribute("WeakPoint", true)
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Enabled = glow, 14, 3, false
			light.Parent = core
			CollectionService:AddTag(core, "BossCore")
		end
	end
	if table.find(cfg.abilities or {}, "shield") then
		local p = B.part(m, Vector3.new(2, 0.18, 3) * s, CFrame.new(), {
			name = "Shield",
			color = Color3.fromRGB(58, 64, 72),
			mat = Enum.Material.DiamondPlate,
			canCollide = false,
			anchored = false,
		})
		weldTo(p, CFrame.new(0.3 * s, -1.1 * s, 0), m:FindFirstChild("Left Arm") :: BasePart)
	end
	return ext
end

return A
