--!strict
-- Phase E63: puts the surprise of every world on its open ground (Config/Surprises, ModelFactory/Surprises), after
-- clearing the loose trees and rocks. Runs before Dressing and Relief: a flat pad keeps grass and hills off the place
-- until the world is built (`finish` takes the pads away).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Config = require(ReplicatedStorage.Shared.Config)
local Logic = require(ReplicatedStorage.Shared.Logic.Surprises)
local Factory = require(ServerStorage.ModelFactory.Surprises)
local Ruins = require(script.Parent.Ruins)
local B = require(ServerStorage.ModelFactory.Build)

local S = {}
local pads: { BasePart } = {}

function S.build(root: Instance): (Folder, number)
	local cfg = Config.get("Surprises")
	local folder = Instance.new("Folder")
	folder.Name = "Surprises"
	folder.Parent = root
	local places = Logic.places(cfg, Config.get("Zones"))
	for _, s in cfg.sites do
		local at = places[s.id]
		Ruins.clear(at, cfg.radius)
		local hit = Workspace:Raycast(at + Vector3.new(0, 60, 0), Vector3.new(0, -90, 0))
		local y = if hit and math.abs(hit.Position.Y - at.Y) < 2 then hit.Position.Y else at.Y + 0.05
		local m = Factory.build(s.model)
		m:PivotTo(CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, math.rad(s.yaw), 0))
		m:SetAttribute("SurpriseId", s.id)
		m:SetAttribute("State", "idle")
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		m.Parent = folder
		CollectionService:AddTag(m, "Surprise")
		local pad = Instance.new("Part")
		pad.Name = "SurprisePad"
		pad.Size = Vector3.new(cfg.radius * 1.9, 0.1, cfg.radius * 1.9)
		pad.CFrame = CFrame.new(at.X, y + 0.05, at.Z)
		pad.Anchored, pad.Transparency, pad.Material = true, 1, Enum.Material.Concrete
		pad.Parent = folder
		table.insert(pads, pad)
	end
	return folder, B.partCount(folder)
end

function S.finish()
	for _, p in pads do
		p:Destroy()
	end
	table.clear(pads)
end

return S
