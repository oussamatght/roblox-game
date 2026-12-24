--!strict
-- E47: Roblox ignores Color on a textured MeshPart, but a SpecialMesh multiplies its texture by VertexColor. A tinted
-- piece keeps every detail of its texture: the MeshPart stays (invisible) and a child part "PaintSkin" draws it tinted.
local T = {}

local SKIN = "PaintSkin"

-- `mult` = per-channel texture multiplier (1,1,1 = as painted, above 1 brightens); nil removes the tint
function T.set(p: MeshPart, mult: Vector3?, transparency: number?)
	local old = p:FindFirstChild(SKIN)
	if old then
		old:Destroy()
	end
	p:SetAttribute("Tint", mult)
	if not mult or p.TextureID == "" then
		p.Transparency = transparency or 0
		return
	end
	local skin = Instance.new("Part")
	skin.Name, skin.Size, skin.CFrame = SKIN, p.Size, p.CFrame
	skin.Anchored, skin.CanCollide, skin.CanTouch, skin.CanQuery, skin.Massless =
		p.Anchored, false, false, false, true
	skin.CastShadow, skin.CollisionGroup = p.CastShadow, p.CollisionGroup
	local sm = Instance.new("SpecialMesh")
	sm.MeshType, sm.MeshId, sm.TextureId = Enum.MeshType.FileMesh, p.MeshId, p.TextureID
	sm.Scale, sm.VertexColor = p.Size / p.MeshSize, mult
	sm.Parent = skin
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = p, skin, skin
	p.Transparency = 1
	skin.Parent = p
end

-- Model:ScaleTo resizes parts but not SpecialMesh.Scale: call this after scaling a model that has tinted pieces
function T.refit(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("SpecialMesh") and d.Parent and d.Parent.Name == SKIN then
			local p = d.Parent.Parent
			if p and p:IsA("MeshPart") then
				d.Scale = p.Size / p.MeshSize
			end
		end
	end
end

-- per-channel multiplier that turns the average texture colour `base` into `want`
function T.ratio(want: Color3, base: Color3, max: number): Vector3
	local function ch(a: number, b: number): number
		return math.min(a / math.max(b, 0.01), max)
	end
	return Vector3.new(ch(want.R, base.R), ch(want.G, base.G), ch(want.B, base.B))
end

return T
