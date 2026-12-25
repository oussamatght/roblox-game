--!strict
-- Tracks which zone each player is in (attribute "Zone") and whether it is safe ("InSafeZone"). Server-side truth.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local ZoneLogic = require(ReplicatedStorage.Shared.Logic.Zones)
local Frontiers = require(ReplicatedStorage.Shared.Logic.Frontiers)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local ZoneService = {}
ZoneService.Deps = {}
ZoneService.Changed = Signal.new() -- (player, newZone, oldZone)

function ZoneService.zoneAt(pos: Vector3): string?
	return ZoneLogic.zoneAt(Config.get("Zones"), pos.X, pos.Z)
		or Frontiers.homeAt(Config.get("Frontiers"), pos.X, pos.Z)
end

function ZoneService.isSafe(pos: Vector3): boolean
	return ZoneLogic.isSafe(Config.get("Zones"), pos.X, pos.Z)
end

function ZoneService.playerInSafeZone(player: Player): boolean
	return player:GetAttribute("InSafeZone") == true
end

function ZoneService:Start()
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, p in Players:GetPlayers() do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					local z = ZoneService.zoneAt(root.Position) or ""
					local old = p:GetAttribute("Zone") or ""
					if z ~= old then
						p:SetAttribute("Zone", z)
						p:SetAttribute("InSafeZone", z ~= "" and Config.get("Zones")[z].safe == true)
						ZoneService.Changed:Fire(p, z, old)
					end
				end
			end
		end
	end)
end

return ZoneService
