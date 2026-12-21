--!strict
-- Fog of war: remembers visited 100-stud cells per player (persisted in profile.discovered).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net.Server)

local Map = {}
Map.Deps = { "DataService" }
local data: any
local CELL, MAX_CELLS = 100, 5000

function Map:Init(all)
	data = all.DataService
end

function Map.cellKey(pos: Vector3): string
	return string.format("%d,%d", math.floor(pos.X / CELL), math.floor(pos.Z / CELL))
end

-- E15b: what the full map draws on top of the config data, read once from the built world. The client cannot
-- scan it itself (StreamingEnabled: far parts are not on the client).
local detail: any = nil
function Map.detail(): any
	if detail then
		return detail
	end
	local dcfg = Config.get("Interface").map.detail
	local out = { water = {}, trees = {}, npcs = {}, stations = {}, intel = {} }
	local world = Workspace:FindFirstChild("World")
	local function r(n: number): number
		return math.floor(n + 0.5)
	end
	if world then
		for _, d in world:GetDescendants() do
			if d:IsA("BasePart") then
				local isWater = d.Material == Enum.Material.Water
					or CollectionService:HasTag(d, "HazardWater")
					or table.find(dcfg.waterNames, d.Name) ~= nil
				if isWater and d.Size.X * d.Size.Z >= dcfg.waterMinArea then
					local cf, s = d.CFrame, d.Size
					local w = math.abs(cf.RightVector.X) * s.X + math.abs(cf.LookVector.X) * s.Z
					local dd = math.abs(cf.RightVector.Z) * s.X + math.abs(cf.LookVector.Z) * s.Z
					table.insert(out.water, { r(d.Position.X), r(d.Position.Z), r(w), r(dd) })
				end
				local id = d:GetAttribute("InteractId")
				local key = d:GetAttribute("LocKey")
				if type(id) == "string" and type(key) == "string" then
					local prefix = string.match(key, "^(%a+)%.")
					if prefix and dcfg.stationPrefixes[prefix] then
						table.insert(out.stations, { id, r(d.Position.X), r(d.Position.Z), key })
					elseif key == "npc.survivor" then
						table.insert(out.npcs, { id, r(d.Position.X), r(d.Position.Z), key })
					end
				end
			elseif
				d:IsA("Model")
				and string.find(d.Name, "Tree", 1, true)
				and #out.trees < dcfg.maxTrees * 2
			then
				local p = d:GetPivot().Position
				table.insert(out.trees, r(p.X))
				table.insert(out.trees, r(p.Z))
			end
		end
	end
	local story = Workspace:FindFirstChild("Story")
	if story then
		for _, m in story:GetChildren() do
			if m:IsA("Model") then
				local p = m:GetPivot().Position
				local npc = string.match(m.Name, "^Npc_(.+)$")
				local cid = m:GetAttribute("CollectibleId")
				if npc then
					table.insert(out.npcs, { npc, r(p.X), r(p.Z), "char." .. npc })
				elseif type(cid) == "string" then
					table.insert(out.intel, { cid, r(p.X), r(p.Z), m:GetAttribute("LocKey") or "" })
				end
			end
		end
	end
	detail = out
	return out
end

function Map:Start()
	Net.on("MapDetail", function()
		return Map.detail()
	end)
	Net.on("MapRequest", function(player)
		local p = data.get(player)
		return p and p.discovered or {}
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			for _, pl in Players:GetPlayers() do
				local p = data.get(pl)
				local root = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if p and root then
					local added = {}
					for dx = -1, 1 do
						for dz = -1, 1 do
							local k = Map.cellKey(root.Position + Vector3.new(dx * CELL, 0, dz * CELL))
							if not p.discovered[k] then
								local n = 0
								for _ in p.discovered do
									n += 1
									if n > MAX_CELLS then
										break
									end
								end
								if n <= MAX_CELLS then
									p.discovered[k] = true
									table.insert(added, k)
								end
							end
						end
					end
					if #added > 0 then
						Net.fire(pl, "MapCells", added)
					end
				end
			end
		end
	end)
end

return Map
