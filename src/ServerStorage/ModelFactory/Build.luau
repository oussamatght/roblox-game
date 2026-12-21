--!strict
-- Low-level part helpers shared by every kit. Everything anchored by default, Box collision fidelity N/A for Parts.
local CollectionService = game:GetService("CollectionService")
local Palette = require(script.Parent.Palette)

local B = {}

export type PartOpts = {
	name: string?,
	color: Color3?,
	mat: Enum.Material?,
	shape: Enum.PartType?,
	canCollide: boolean?,
	canQuery: boolean?,
	transparency: number?,
	anchored: boolean?,
	tag: string?,
}

function B.part(parent: Instance, size: Vector3, cf: CFrame, o: PartOpts?): Part
	local opts = o or {}
	local p = Instance.new("Part")
	p.Name = opts.name or "Part"
	p.Size = size
	p.CFrame = cf
	p.Anchored = opts.anchored ~= false
	p.Color = opts.color or Palette.Color.Concrete
	p.Material = opts.mat or Palette.Mat.Concrete
	p.Shape = opts.shape or Enum.PartType.Block
	p.CanCollide = opts.canCollide ~= false
	p.CanQuery = opts.canQuery ~= false
	p.CanTouch = false
	p.CastShadow = size.Magnitude > 3
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Transparency = opts.transparency or 0
	if opts.tag then
		CollectionService:AddTag(p, opts.tag)
	end
	p.Parent = parent
	return p
end

function B.cylinder(parent: Instance, radius: number, height: number, cf: CFrame, o: PartOpts?): Part
	local opts = table.clone(o or {})
	opts.shape = Enum.PartType.Cylinder
	-- Cylinder axis is X; rotate so `height` runs along local Y.
	return B.part(
		parent,
		Vector3.new(height, radius * 2, radius * 2),
		cf * CFrame.Angles(0, 0, math.rad(90)),
		opts
	)
end

function B.ball(parent: Instance, diameter: Vector3, cf: CFrame, o: PartOpts?): Part
	local opts = table.clone(o or {})
	opts.shape = Enum.PartType.Ball
	return B.part(parent, diameter, cf, opts)
end

function B.wedge(parent: Instance, size: Vector3, cf: CFrame, o: PartOpts?): WedgePart
	local w = Instance.new("WedgePart")
	w.Size = size
	w.CFrame = cf
	w.Anchored = true
	local opts = o or {}
	w.Color = opts.color or Palette.Color.Concrete
	w.Material = opts.mat or Palette.Mat.Concrete
	w.CanTouch = false
	w.Name = opts.name or "Wedge"
	w.Parent = parent
	return w
end

function B.model(parent: Instance?, name: string, configId: string?): Model
	local m = Instance.new("Model")
	m.Name = name
	if configId then
		m:SetAttribute("ConfigId", configId)
	end
	m.Parent = parent
	return m
end

function B.attachment(parent: BasePart, name: string, offset: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = offset
	a.Parent = parent
	return a
end

function B.weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = a
end

function B.finish(m: Model, primary: BasePart, tags: { string }?): Model
	m.PrimaryPart = primary
	for _, t in tags or {} do
		CollectionService:AddTag(m, t)
	end
	return m
end

-- Art swap: when cfg.meshId is a non-empty id, load it with AssetService (async, best effort), weld it to the
-- PrimaryPart and hide the procedural visuals; attachments/hitboxes stay. Empty id = procedural model only.
function B.artSwap(m: Model, cfg: any)
	local id = cfg and cfg.meshId
	if type(id) ~= "string" or id == "" then
		return
	end
	task.spawn(function()
		local ok, mesh = pcall(function()
			return game:GetService("AssetService"):CreateMeshPartAsync("rbxassetid://" .. id)
		end)
		local primary = m.PrimaryPart
		if not ok or not mesh or not primary or not m.Parent then
			return
		end
		local mp = mesh :: MeshPart
		mp.Name, mp.Anchored, mp.CanCollide, mp.CanQuery, mp.Massless = "ArtMesh", false, false, false, true
		mp.CFrame = primary.CFrame
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = primary, mp, mp
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d ~= primary and d.Transparency < 1 then
				d.Transparency = 1
			end
		end
		mp.Parent = m
	end)
end

-- Part count helper used by perf-budget tests.
function B.partCount(m: Instance): number
	local n = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return B
