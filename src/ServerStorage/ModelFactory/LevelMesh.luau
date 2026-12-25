--!strict
-- Turns a level made in Blender (ServerStorage/Levels/<Name>, written by tools/blender/pack_level.py) into parts.
-- The meshes are rebuilt in memory on the server and handed to the clients as opaque content, so nothing has to be
-- uploaded. Baked shadows and paint live in the vertex colours, the surface comes from Roblox's own materials.
-- Collision never uses the meshes: walls and floors are invisible boxes from Blender, furniture gets one box each.
-- When meshes cannot be made (a published game needs "Allow Mesh / Image APIs") the boxes are shown instead.
local AssetService = game:GetService("AssetService") :: any
local EncodingService = game:GetService("EncodingService") :: any
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

-- selene: allow(undefined_variable)
local Content = Content -- newer than selene's list of globals
local log = Logger.new("LevelMesh")
local L = {}

export type Piece = { part: MeshPart, center: Vector3 }
export type Level = {
	data: any,
	shell: { { name: string, piece: Piece } },
	kit: { [string]: { Piece } },
	real: boolean, -- false = meshes are not available here
}

local loaded: { [string]: Level } = {}

local function v3(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function decode(b: buffer, at: number): any
	local nv, nt = buffer.readu16(b, at), buffer.readu16(b, at + 2)
	local lo = Vector3.new(buffer.readf32(b, at + 4), buffer.readf32(b, at + 8), buffer.readf32(b, at + 12))
	local size =
		Vector3.new(buffer.readf32(b, at + 16), buffer.readf32(b, at + 20), buffer.readf32(b, at + 24))
	local mid = lo + size / 2
	local mesh = AssetService:CreateEditableMesh()
	local V, N, C = table.create(nv), table.create(nv), table.create(nv)
	local known: { [number]: number } = {} -- equal colours share one entry
	local p = at + 28
	for i = 1, nv do
		local q = Vector3.new(buffer.readu16(b, p), buffer.readu16(b, p + 2), buffer.readu16(b, p + 4))
			/ 65535
		V[i] = mesh:AddVertex(lo + q * size - mid)
		N[i] = mesh:AddNormal(
			Vector3.new(buffer.readi8(b, p + 6), buffer.readi8(b, p + 7), buffer.readi8(b, p + 8)).Unit
		)
		local r, g, bl = buffer.readu8(b, p + 9), buffer.readu8(b, p + 10), buffer.readu8(b, p + 11)
		local key = r * 65536 + g * 256 + bl
		if not known[key] then
			known[key] = mesh:AddColor(Color3.fromRGB(r, g, bl), 1)
		end
		C[i] = known[key]
		p += 12
	end
	for _ = 1, nt do
		local x, y, z = buffer.readu16(b, p) + 1, buffer.readu16(b, p + 2) + 1, buffer.readu16(b, p + 4) + 1
		local f = mesh:AddTriangle(V[x], V[y], V[z])
		mesh:SetFaceNormals(f, { N[x], N[y], N[z] })
		mesh:SetFaceColors(f, { C[x], C[y], C[z] })
		p += 6
	end
	return mesh, mid
end

local LOOK: { [string]: (MeshPart) -> () } = {
	Glass = function(p)
		p.Transparency, p.Reflectance = 0.45, 0.08
	end,
	Neon = function(p)
		p.CastShadow = false
	end,
}

local function build(b: buffer, row: any): Piece
	local mesh, mid = decode(b, row[5])
	local res, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	mesh:Destroy()
	if res ~= Enum.CreateContentResult.Success then
		error("content: " .. tostring(res))
	end
	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.Name, part.Anchored, part.Color = row[3], true, Color3.new(1, 1, 1)
	part.Material = (Enum.Material :: any)[row[3]]
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	local look = LOOK[row[3]]
	if look then
		look(part)
	end
	return { part = part, center = mid }
end

-- reads a level once per server; yields
function L.load(name: string): Level
	if loaded[name] then
		return loaded[name]
	end
	local folder = (ServerStorage :: any).Levels[name]
	local data = require(folder) :: any
	local out: Level = { data = data, shell = {}, kit = {}, real = true }
	local t0 = os.clock()
	local blocks: { [number]: buffer } = {}
	for i = 1, data.blocks do
		local text = require(folder[string.format("Mesh%02d", i)]) :: string
		blocks[i] = EncodingService:DecompressBuffer(
			EncodingService:Base64Decode(buffer.fromstring(text)),
			Enum.CompressionAlgorithm.Zstd
		)
	end
	local beat = os.clock()
	for _, row in data.meshes do
		local ok, piece = pcall(build, blocks[row[4]], row)
		if not ok then
			log:warn("%s: meshes are not available here (%s), showing plain boxes", name, tostring(piece))
			out.real = false
			break
		end
		if row[1] == "shell" then
			table.insert(out.shell, { name = row[2], piece = piece })
		else
			out.kit[row[2]] = out.kit[row[2]] or {}
			table.insert(out.kit[row[2]], piece)
		end
		if os.clock() - beat > 0.02 then
			task.wait()
			beat = os.clock()
		end
	end
	loaded[name] = out
	log:info("%s: %d meshes in %.1f s", name, #data.meshes, os.clock() - t0)
	return out
end

-- one piece of the kit; PrimaryPart "Root" stands where Blender had the origin
function L.piece(level: Level, kind: string, solid: boolean): Model
	local m = Instance.new("Model")
	m.Name = kind
	local lo, hi = Vector3.one * 1e6, Vector3.one * -1e6
	for _, row in level.data.meshes do
		if row[1] == "kit" and row[2] == kind then
			lo, hi = lo:Min(v3(row[6]) - v3(row[7]) / 2), hi:Max(v3(row[6]) + v3(row[7]) / 2)
		end
	end
	for _, piece in level.kit[kind] or {} do
		local p = piece.part:Clone()
		p.CFrame = CFrame.new(piece.center)
		p.Parent = m
	end
	local root = Instance.new("Part")
	root.Name, root.Anchored, root.Transparency = "Root", true, 1
	root.CanCollide, root.CanQuery, root.CanTouch = false, false, false
	root.Size = Vector3.one * 0.2
	root.Parent = m
	m.PrimaryPart = root
	if solid and hi.X > lo.X then
		local b = Instance.new("Part")
		b.Name, b.Anchored, b.Transparency, b.CanTouch = "Solid", true, if level.real then 1 else 0, false
		b.Size, b.CFrame = hi - lo, CFrame.new((lo + hi) / 2)
		b.Material, b.Color = Enum.Material.Wood, Color3.fromRGB(96, 84, 70)
		b.CastShadow = not level.real
		b.Parent = m
	end
	return m
end

-- the still part of a level under `parent`; yields. Doors are left to the caller.
function L.build(level: Level, at: CFrame, parent: Instance)
	local shell = Instance.new("Folder")
	shell.Name = "Shell"
	for _, s in level.shell do
		local p = s.piece.part:Clone() -- the same level can stand more than once
		p.Name = s.name
		p.CFrame = at * CFrame.new(s.piece.center)
		p.Parent = shell
	end
	for _, s in level.data.solids do
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanTouch = "Wall", true, false
		p.Size, p.CFrame = v3(s[2]), at * CFrame.new(v3(s[1])) * CFrame.Angles(0, 0, math.rad(s[4]))
		p.Material = (Enum.Material :: any)[s[3]]
		p.Transparency, p.CastShadow = if level.real then 1 else 0, not level.real
		p.Color = Color3.fromRGB(110, 106, 98)
		p.Parent = shell
	end
	shell.Parent = parent
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = parent
	for i, r in level.data.props do
		local m = L.piece(level, r[1], r[4])
		m:PivotTo(at * CFrame.new(v3(r[2])) * CFrame.Angles(0, math.rad(r[3]), 0))
		m.Parent = props
		if i % 40 == 0 then
			task.wait()
		end
	end
end

return L
