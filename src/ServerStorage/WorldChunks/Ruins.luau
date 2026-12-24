--!strict
-- Phase E50: builds every wrecked place of Config/Ruins on the ground of its world, after clearing the loose trees and
-- rocks that stood there. Runs before Dressing, so grass and litter grow around the houses.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Config = require(ReplicatedStorage.Shared.Config)
local Logic = require(ReplicatedStorage.Shared.Logic.Ruins)
local Ruins = require(ServerStorage.ModelFactory.Ruins)
local B = require(ServerStorage.ModelFactory.Build)

local R = {}

local function clear(at: Vector3, radius: number)
	local size = Vector3.new(radius * 2, 40, radius * 2)
	for _, p in Workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.new(0, 20.5, 0)), size) do
		local node: Instance? = p
		while node and node.Parent and node.Parent.Name ~= "Props" do
			node = node.Parent
		end
		if node and node.Parent and node ~= Workspace then
			local flat = Vector3.new(p.Position.X - at.X, 0, p.Position.Z - at.Z)
			if flat.Magnitude < radius then
				node:Destroy()
			end
		end
	end
end
R.clear = clear

function R.build(root: Instance): (Folder, number)
	local cfg, zones = Config.get("Ruins"), Config.get("Zones")
	local folder = Instance.new("Folder")
	folder.Name = "Ruins"
	folder.Parent = root
	local places = Logic.places(cfg, zones)
	for _, s in cfg.sites do
		local at = places[s.id]
		clear(at, cfg.radius)
		local hit = Workspace:Raycast(at + Vector3.new(0, 60, 0), Vector3.new(0, -90, 0))
		local y = if hit and math.abs(hit.Position.Y - at.Y) < 2 then hit.Position.Y else at.Y + 0.05
		Ruins.site(folder, CFrame.new(at.X, y, at.Z), s)
	end
	return folder, B.partCount(folder)
end

return R
