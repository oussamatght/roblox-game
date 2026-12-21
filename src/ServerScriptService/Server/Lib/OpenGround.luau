--!strict
-- Open ground near a point (E42 checkpoints, E43 underground entrances): the first spot, in rings of 4 studs and 8
-- angles, whose floor is no higher than 6 studs above the point's own ground and has nothing solid where a player
-- stands. Server only (raycasts the built world).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapData = require(ReplicatedStorage.Shared.Logic.MapData)

local G = {}

-- search = how far out to look (rings up to 3x this); skipFolders = workspace folders to ignore (own props)
function G.near(at: Vector3, search: number, skipFolders: { string }?): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = {}
	local names = { "Zombies", "Vehicles" }
	for _, n in skipFolders or {} do
		table.insert(names, n)
	end
	for _, name in names do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = skip
	local base = MapData.altitudeAt(at.X, at.Z)
	local top = math.max(at.Y, base) + 150
	local function probe(x: number, z: number): Vector3?
		-- stops at the surface: the underground regions lie far below the ground tiles
		local hit = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -170, 0), params)
		if not hit then
			return nil
		end
		if hit.Position.Y > math.max(at.Y, base) + 6 then
			return nil -- a roof or a rock
		end
		local box = Workspace:GetPartBoundsInBox(
			CFrame.new(hit.Position + Vector3.new(0, 3.5, 0)),
			Vector3.new(4, 5, 4),
			overlap
		)
		for _, part in box do
			if part.CanCollide then
				return nil
			end
		end
		return hit.Position
	end
	local first = probe(at.X, at.Z)
	if first then
		return first
	end
	for r = 4, search * 3, 4 do
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			local p = probe(at.X + math.cos(a) * r, at.Z + math.sin(a) * r)
			if p then
				return p
			end
		end
	end
	return Vector3.new(at.X, base, at.Z)
end

return G
