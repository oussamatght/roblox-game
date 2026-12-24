--!strict
-- Phase E65: puts the landmark of every world on its open ground and spreads the flowering groves (Config/Wonders).
-- Runs before Dressing and Relief (`finish` removes the pads that keep hills and grass off the plazas). The groves come
-- after them (`groves`): they look for ground that is really free.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Config = require(ReplicatedStorage.Shared.Config)
local Logic = require(ReplicatedStorage.Shared.Logic.Wonders)
local Roads = require(ReplicatedStorage.Shared.Logic.Roads) :: any
local Factory = require(ServerStorage.ModelFactory.Wonders)
local Ruins = require(script.Parent.Ruins) :: any
local B = require(ServerStorage.ModelFactory.Build)

local W = {}
local pads: { BasePart } = {}
local folder: Folder? = nil
local GROUND = {
	Terrain = true,
	GroundTile = true,
	ZoneGround = true,
	IslandGround = true,
	GroundPatch = true,
}

function W.build(root: Instance): (Folder, number)
	local cfg = Config.get("Wonders")
	local f = Instance.new("Folder")
	f.Name = "Wonders"
	f.Parent = root
	folder = f
	local places = Logic.places(cfg, Config.get("Zones"))
	for _, s in cfg.sites do
		local at = places[s.id]
		Ruins.clear(at, cfg.radius + 2)
		local hit = Workspace:Raycast(at + Vector3.new(0, 60, 0), Vector3.new(0, -90, 0))
		local y = if hit and math.abs(hit.Position.Y - at.Y) < 2 then hit.Position.Y else at.Y + 0.05
		local m = Factory.build(s)
		m:PivotTo(CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, math.rad(s.yaw), 0))
		m:SetAttribute("WonderId", s.id)
		for _, p in m:GetChildren() do
			local turn = p:GetAttribute("SpinPivot")
			if typeof(turn) == "CFrame" then
				p:SetAttribute("SpinPivot", m:GetPivot() * turn)
			end
		end
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		m.Parent = f
		CollectionService:AddTag(m, "Wonder")
		local pad = Instance.new("Part")
		pad.Name = "WonderPad"
		pad.Size = Vector3.new(cfg.radius * 1.9, 0.1, cfg.radius * 1.9)
		pad.CFrame = CFrame.new(at.X, y + 0.05, at.Z)
		pad.Anchored, pad.Transparency, pad.Material = true, 1, Enum.Material.Concrete
		pad.Parent = f
		table.insert(pads, pad)
	end
	return f, B.partCount(f)
end

function W.finish()
	for _, p in pads do
		p:Destroy()
	end
	table.clear(pads)
end

-- free ground for the groves: a ray must land on open ground, nothing solid may stand near, no road under it
function W.groves(): number
	local cfg, zones = Config.get("Wonders"), Config.get("Zones")
	local g = cfg.groves
	local f = folder
	if not f then
		return 0
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { Workspace.Terrain }
	local n = 0
	for i, s in cfg.sites do
		local z = zones[s.zone]
		local rng = Random.new(6500 + i)
		local got: { Vector3 } = {}
		for _ = 1, g.tries do
			if #got >= g.count then
				break
			end
			local x = z.center[1] + rng:NextNumber(-0.46, 0.46) * z.size[1]
			local zz = z.center[2] + rng:NextNumber(-0.46, 0.46) * z.size[2]
			local hit = Workspace:Raycast(Vector3.new(x, (z.altitude or 0) + 60, zz), Vector3.new(0, -90, 0))
			if not hit or not GROUND[hit.Instance.Name] or hit.Normal.Y < 0.93 then
				continue
			end
			if hit.Instance:IsA("Terrain") and hit.Material == Enum.Material.Water then
				continue
			end
			local at = hit.Position
			local ok = true
			for _, o in got do
				ok = ok and (o - at).Magnitude > g.away
			end
			if ok then
				for _, p in
					Workspace:GetPartBoundsInBox(
						CFrame.new(at + Vector3.new(0, 6, 0)),
						Vector3.new(g.clear * 2, 11, g.clear * 2),
						overlap
					)
				do
					if p.CanCollide or p:HasTag("Interactable") or p.Name == "Water" then
						ok = false
						break
					end
				end
			end
			if ok and Roads.onRoad(Config.get("Roads"), at.X, at.Z, g.clear + 4) then
				ok = false
			end
			if ok then
				table.insert(got, at)
				local m = Factory.grove(s, i * 100 + #got)
				m:PivotTo(CFrame.new(at - Vector3.new(0, 0.15, 0)))
				m.Parent = f
				n += 1
			end
		end
	end
	return n
end

return W
