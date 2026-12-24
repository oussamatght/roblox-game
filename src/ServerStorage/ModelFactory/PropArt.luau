--!strict
-- E47: real 3D meshes for the world's props (ServerStorage/ArtLibrary/Props/<Key>, see docs/ASSET_MANIFEST.md).
-- A mesh is only the look: the simple boxes of the kit piece stay as invisible colliders, so walking, cover and bullets
-- behave as before and physics stays cheap. Missing mesh = the part-built piece is shown.
local ServerStorage = game:GetService("ServerStorage")
local MeshTint = require(game:GetService("ReplicatedStorage").Shared.Util.MeshTint)

local P = {}

local function source(key: string): MeshPart?
	local lib = ServerStorage:FindFirstChild("ArtLibrary")
	local folder = lib and lib:FindFirstChild("Props")
	local m = folder and folder:FindFirstChild(key)
	return m and m:FindFirstChildWhichIsA("MeshPart")
end

-- size of the mesh when it is `length` studs along its longest horizontal side
function P.size(key: string, length: number): Vector3?
	local src = source(key)
	return src and src.Size * (length / math.max(src.Size.X, src.Size.Z))
end

-- adds the mesh to `m`, standing on `base` (ground centre, front = -Z); returns nil when the library has none
function P.add(m: Instance, key: string, base: CFrame, length: number, tint: Vector3?): MeshPart?
	local src, size = source(key), P.size(key, length)
	if not src or not size then
		return nil
	end
	local p = src:Clone()
	p.Name, p.Size = "ArtMesh", size
	p.CFrame = base * CFrame.new(0, size.Y / 2, 0)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	if tint then
		MeshTint.set(p, tint)
	end
	p.Parent = m
	return p
end

-- shows a mesh instead of a kit piece: `keep` = its colliders (made invisible), every other part is removed
function P.dress(
	m: Model,
	key: string,
	base: CFrame,
	length: number,
	keep: { BasePart },
	tint: Vector3?
): boolean
	local art = P.add(m, key, base, length, tint)
	if not art then
		return false
	end
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d ~= art then
			if table.find(keep, d) then
				d.Transparency, d.CastShadow = 1, false
			else
				d:Destroy()
			end
		end
	end
	return true
end

return P
