--!strict
-- Phase E71: an animal to ride: seven meshes (ArtLibrary/Animals/<Kind>: Body, Head, Tail, FL, FR, BL, BR; feet on the
-- ground, nose to -Z) hung on an invisible Root by welds. Clients turn the welds to make it walk (AnimalController), so
-- nothing has to be animated or uploaded. Without a mesh a simple box animal stands in.
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local A = {}
local PARTS = { "Body", "Head", "Tail", "FL", "FR", "BL", "BR" }
A.PARTS = PARTS

-- box stand-in, for a length of 10 studs: size, centre
local BOX: { [string]: { Vector3 } } = {
	Body = { Vector3.new(2.6, 2.8, 6), Vector3.new(0, 4.4, 0.4) },
	Head = { Vector3.new(1.4, 1.6, 2.6), Vector3.new(0, 6.2, -3.6) },
	Tail = { Vector3.new(0.4, 0.5, 2), Vector3.new(0, 5, 4.2) },
	FL = { Vector3.new(0.8, 3.4, 0.8), Vector3.new(-0.8, 1.7, -1.8) },
	FR = { Vector3.new(0.8, 3.4, 0.8), Vector3.new(0.8, 1.7, -1.8) },
	BL = { Vector3.new(0.8, 3.4, 0.8), Vector3.new(-0.8, 1.7, 2.6) },
	BR = { Vector3.new(0.8, 3.4, 0.8), Vector3.new(0.8, 1.7, 2.6) },
}

local function pieces(kind: string): { [string]: BasePart }
	local lib = ServerStorage:FindFirstChild("ArtLibrary")
	local folder = lib and lib:FindFirstChild("Animals")
	local art = folder and folder:FindFirstChild(kind)
	local out: { [string]: BasePart } = {}
	for _, n in PARTS do
		local src = art and art:FindFirstChild(n)
		if src and src:IsA("BasePart") then
			out[n] = src:Clone()
		elseif not art then
			local p = Instance.new("Part")
			p.Size, p.CFrame = BOX[n][1], CFrame.new(BOX[n][2])
			p.Color, p.Material = Color3.fromRGB(112, 78, 52), Enum.Material.Fabric
			out[n] = p
		end
	end
	return out
end

-- half extents of a part along the model's axes
local function half(p: BasePart): Vector3
	local r, s = p.CFrame, p.Size / 2
	local x, y, z = r.XVector * s.X, r.YVector * s.Y, r.ZVector * s.Z
	return Vector3.new(
		math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
		math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
		math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
	)
end

-- the point a piece turns around: legs at the hip, the head where the neck leaves the body, the tail at its root
local function pivot(name: string, p: BasePart): Vector3
	local c, h = p.Position, half(p)
	if name == "Head" then
		return c + Vector3.new(0, -h.Y * 0.55, h.Z * 0.75)
	elseif name == "Tail" and c.Z < 0 then
		return c + Vector3.new(0, h.Y * 0.8, h.Z * 0.5) -- a trunk: it hangs from the face
	elseif name == "Tail" then
		return c + Vector3.new(0, h.Y * 0.7, -h.Z * 0.9)
	elseif name == "Body" then
		return c
	end
	return c + Vector3.new(0, h.Y * 0.86, 0)
end

-- hangs `p` on `root` so that a client can turn it around `at` (attribute Rest = the weld at rest)
function A.hang(root: BasePart, p: BasePart, at: CFrame)
	local w = Instance.new("Weld")
	w.Name = "Joint"
	w.Part0, w.Part1 = root, p
	w.C0, w.C1 = root.CFrame:ToObjectSpace(at), p.CFrame:ToObjectSpace(at)
	w:SetAttribute("Rest", w.C0)
	w.Parent = p
end

-- `anchored` = a wild one; otherwise it hangs on a rider (the caller welds Root). Attributes: Kind, Saddle (seat height)
function A.build(kind: string, anchored: boolean): Model
	local cfg = Config.get("Animals").kinds[kind]
	local k = cfg.length / 10
	local m = Instance.new("Model")
	m.Name = "Animal"
	m:SetAttribute("Kind", kind)
	local root = Instance.new("Part")
	root.Name, root.Size, root.Transparency = "Root", Vector3.new(1, 1, 1), 1
	root.CFrame = CFrame.new(0, 0.5, 0)
	root.Anchored = anchored
	root.Parent = m
	for name, p in pieces(kind) do
		p.Name = name
		p.Size *= k
		p.CFrame = CFrame.new(p.Position * k) * p.CFrame.Rotation
		p.Anchored = false
		A.hang(root, p, CFrame.new(pivot(name, p)))
		p.Parent = m
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = false, false, false, true
			d:SetAttribute("OwnView", true) -- the rider sees the animal under him
		end
	end
	m:SetAttribute("Saddle", cfg.saddle * k)
	m.PrimaryPart = root
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:AddTag("Animal")
	return m
end

return A
