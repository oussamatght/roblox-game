--!strict
-- Puts a Blender level (ServerStorage/Levels) into the world: the still parts, the doors and the lamps. Used by
-- ChapterService the first time somebody starts the chapter, not at server boot.
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local LevelMesh = require(ServerStorage.ModelFactory.LevelMesh)

local W = {}

export type Door = { id: string, model: Model, solid: BasePart, needs: string, at: Vector3, sealed: boolean }
export type Site = {
	folder: Folder,
	at: CFrame,
	doors: { [string]: Door },
	marks: { [string]: CFrame },
	rooms: { [string]: { Vector3 } }, -- low and high corner in the level's own frame
	real: boolean,
}

local function v3(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function door(level: LevelMesh.Level, at: CFrame, row: any, parent: Instance): Door
	local id, wide, high, leaf = row[1], row[4], row[5], row[6]
	local o = at * CFrame.new(v3(row[2])) * CFrame.Angles(0, math.rad(row[3]), 0)
	local m = Instance.new("Model")
	m.Name = id
	local swing = leaf ~= "gate_steel"
	local function add(cf: CFrame, side: string)
		local l = LevelMesh.piece(level, leaf, false)
		l.Name = "Leaf"
		l:SetAttribute("Side", side)
		l:PivotTo(cf)
		l:SetAttribute("Rest", l:GetPivot())
		l.Parent = m
	end
	if swing then
		add(o * CFrame.new(-wide / 2, 0, 0), "left")
		if wide > 6 then
			add(o * CFrame.new(wide / 2, 0, 0) * CFrame.Angles(0, math.pi, 0), "right")
		end
	else
		add(o, "up")
	end
	local solid = Instance.new("Part")
	solid.Name, solid.Anchored, solid.CanTouch = "Solid", true, false
	solid.Transparency = if level.real then 1 else 0
	solid.Material, solid.Color = Enum.Material.Metal, Color3.fromRGB(80, 88, 84)
	solid.Size = Vector3.new(wide, high, 0.6)
	solid.CFrame = o * CFrame.new(0, high / 2, 0)
	solid.Parent = m
	m.PrimaryPart = solid
	m:SetAttribute("Open", false)
	m:SetAttribute("Turn", row[3])
	CollectionService:AddTag(m, "LevelDoor")
	m.Parent = parent
	return { id = id, model = m, solid = solid, needs = row[7], at = solid.Position, sealed = false }
end

local function lamp(at: CFrame, row: any, parent: Instance)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Transparency, p.Size = "Lamp", true, 1, Vector3.one * 0.2
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	local kind = row[1]
	local l: any = Instance.new(if kind == "point" then "PointLight" else "SpotLight")
	l.Color = Color3.fromRGB(row[3][1], row[3][2], row[3][3])
	l.Range, l.Brightness = row[4], row[5]
	l.Shadows = row[4] >= 20
	p.CFrame = at * CFrame.new(v3(row[2]))
	if kind == "moon" or kind == "moon_s" or kind == "moon_e" then
		-- moonlight falls in through a window: down and into the house
		l.Angle, l.Face = 75, Enum.NormalId.Front
		local way = Vector3.new(0, -8, -9) -- into a house that lies to the north of the window
		if kind == "moon_s" then
			way = Vector3.new(0, -8, 9)
		elseif kind == "moon_e" or row[2][1] < -76 then
			way = Vector3.new(9, -8, 0)
		end
		local inside = at * CFrame.new(v3(row[2]) + way)
		p.CFrame = CFrame.lookAt(p.Position, inside.Position)
	elseif kind == "spot" then
		l.Angle, l.Face = 70, Enum.NormalId.Front
		p.CFrame = CFrame.lookAt(p.Position, (at * CFrame.new(v3(row[2]) + Vector3.new(4, 1, -20))).Position)
	end
	l.Parent = p
	p:SetAttribute("Group", row[6])
	p:SetAttribute("Flicker", row[7])
	p:SetAttribute("Full", row[5])
	CollectionService:AddTag(p, "LevelLamp")
	p.Parent = parent
end

-- yields for a few seconds
function W.build(name: string, at: CFrame, parent: Instance): Site
	local level = LevelMesh.load(name)
	local folder = Instance.new("Folder")
	folder.Name = name
	folder:SetAttribute("At", at)
	folder.Parent = parent
	LevelMesh.build(level, at, folder)
	local doors, lamps = Instance.new("Folder"), Instance.new("Folder")
	doors.Name, lamps.Name = "Doors", "Lamps"
	doors.Parent, lamps.Parent = folder, folder
	local site: Site = { folder = folder, at = at, doors = {}, marks = {}, rooms = {}, real = level.real }
	for _, row in level.data.doors do
		site.doors[row[1]] = door(level, at, row, doors)
	end
	for _, row in level.data.lights do
		lamp(at, row, lamps)
	end
	for id, m in level.data.marks do
		site.marks[id] = at * CFrame.new(v3(m[1])) * CFrame.Angles(0, math.rad(m[2]), 0)
	end
	for id, r in level.data.rooms do
		site.rooms[id] = { v3(r[1]), v3(r[2]) }
	end
	return site
end

return W
