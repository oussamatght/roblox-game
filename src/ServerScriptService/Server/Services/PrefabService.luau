--!strict
-- Builds prefab models once at boot into ReplicatedStorage/Prefabs so clients can clone them (viewmodels etc.).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Weapons = require(ServerStorage.ModelFactory.Weapons)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local log = Logger.new("Prefabs")
local Prefabs = {}
Prefabs.Deps = {}

local folder: Folder

local function sub(name: string): Folder
	local f = folder:FindFirstChild(name) :: Folder?
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = folder
	end
	return f :: Folder
end

function Prefabs.get(category: string, id: string): Model?
	local f = folder:FindFirstChild(category)
	return f and f:FindFirstChild(id) :: Model?
end

function Prefabs.register(category: string, model: Model)
	model.Parent = sub(category)
end

function Prefabs:Init()
	folder = ReplicatedStorage:FindFirstChild("Prefabs") :: Folder? or Instance.new("Folder")
	folder.Name = "Prefabs"
	folder.Parent = ReplicatedStorage
	for id, cfg in Config.get("Weapons") do
		local model = Weapons.build(id, cfg)
		Prefabs.register("Weapons", model)
	end
	log:info("weapon prefabs built")
end

return Prefabs
