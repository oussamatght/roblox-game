--!strict
-- Phase E69: moves the local player along a zip line while the attribute "Zip" names a frontier (ZipService). The way is
-- the shared rule Logic/Thrills.zipAt; looking around and shooting stay free.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Thrills)
local Frontiers = require(Shared.Logic.Frontiers)

local ZC = {}
ZC.Deps = {}
local conns: { RBXScriptConnection } = {}

function ZC:Start()
	local player = Players.LocalPlayer
	local cfg = Config.get("Thrills").zip
	local total = Logic.zipTime(cfg)
	local frame: CFrame? = nil
	local t0 = 0
	table.insert(
		conns,
		player:GetAttributeChangedSignal("Zip"):Connect(function()
			local id = player:GetAttribute("Zip")
			frame = nil
			for _, s in Config.get("Frontiers").sites do
				if s.id == id then
					frame = CFrame.new(s.center[1], 0, s.center[2])
						* CFrame.Angles(0, math.rad(Frontiers.yaw(s)), 0)
					t0 = os.clock()
				end
			end
		end)
	)
	table.insert(
		conns,
		RunService.Heartbeat:Connect(function()
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not frame or not root then
				return
			end
			local t = os.clock() - t0
			local at = frame:PointToWorldSpace(Logic.zipAt(cfg, t))
			local ahead = frame:PointToWorldSpace(Logic.zipAt(cfg, t + 0.05))
			root.CFrame = CFrame.new(at) * root.CFrame.Rotation
			root.AssemblyLinearVelocity = (ahead - at) / 0.05
			if t >= total then
				root.AssemblyLinearVelocity = Vector3.new(0, 6, 0)
				frame = nil
			end
		end)
	)
end

function ZC:Destroy()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
end

return ZC
