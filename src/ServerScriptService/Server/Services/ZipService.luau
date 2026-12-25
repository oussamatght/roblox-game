--!strict
-- Phase E69: the zip line of every frontier (Config/Thrills.zip). Its winch pulls you up the watchtower, the grip on top
-- sends you down. The rider's own machine moves the body along the cable (ZipController, Logic/Thrills.zipAt); the server
-- starts the ride, shows the handle and makes sure it ends where the cable ends.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Logic = require(Shared.Logic.Thrills)
local Frontiers = require(Shared.Logic.Frontiers)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local Factory = require(ServerStorage.ModelFactory.Thrills)

local log = Logger.new("Zip")
local ZS = {}
ZS.Deps = { "AntiExploitService", "WorldService" }
ZS.Rode = Signal.new() -- (player, siteId)

local anti: any
local riding: { [Player]: Model } = {}
local conns: { RBXScriptConnection } = {}

function ZS:Init(all)
	anti = all.AntiExploitService
end

local function cfg(): any
	return Config.get("Thrills").zip
end

local function rootOf(p: Player): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function frame(site: any): CFrame
	return CFrame.new(site.center[1], 0, site.center[2]) * CFrame.Angles(0, math.rad(Frontiers.yaw(site)), 0)
end

local function ready(p: Player, call: BasePart): BasePart?
	local root = rootOf(p)
	if
		not root
		or p:GetAttribute("Downed")
		or p:GetAttribute("VehicleRole")
		or p:GetAttribute("Zip")
		or (root.Position - call.Position).Magnitude > cfg().range + 6
	then
		return nil
	end
	return root
end

function ZS.up(p: Player, site: any, call: BasePart): boolean
	local root, c = ready(p, call), cfg()
	if not root then
		return false
	end
	anti.exempt(p, 3)
	root.AssemblyLinearVelocity = Vector3.zero
	local at = frame(site) * CFrame.new(c.tower[1], c.height + 3.4, c.tower[2])
	-- looking down the line
	local _, low = Logic.zipEnds(c)
	local to = frame(site):PointToWorldSpace(low)
	root.CFrame = CFrame.lookAt(at.Position, Vector3.new(to.X, at.Y, to.Z))
	return true
end

local function stop(p: Player)
	local m = riding[p]
	if m then
		riding[p] = nil
		m:Destroy()
		p:SetAttribute("Zip", nil)
	end
end

function ZS.go(p: Player, site: any, call: BasePart): boolean
	local root, c = ready(p, call), cfg()
	if not root then
		return false
	end
	local total = Logic.zipTime(c)
	local m = Factory.handle(c, root)
	m.Parent = p.Character
	riding[p] = m
	anti.exempt(p, total + 3)
	p:SetAttribute("Zip", site.id)
	Net.fireAll("AdventureFx", "zip", root.Position)
	task.delay(total + 0.35, function()
		if riding[p] ~= m then
			return
		end
		stop(p)
		local now = rootOf(p)
		local _, low = Logic.zipEnds(c)
		local want = frame(site):PointToWorldSpace(low)
		if now and (now.Position - want).Magnitude > 22 then
			now.CFrame = CFrame.new(want + Vector3.new(0, 1, 0)) -- a slow machine: finish the ride for it
		end
		ZS.Rode:Fire(p, site.id)
	end)
	return true
end

local function prompt(call: BasePart, key: string, action: string, fn: (Player) -> ())
	call:SetAttribute("LocKey", key)
	call:SetAttribute("ActionKey", action)
	local pp = Instance.new("ProximityPrompt")
	pp.ObjectText, pp.ActionText = "", ""
	pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = 0.3, cfg().range, false
	pp.Parent = call
	CollectionService:AddTag(call, "Interactable")
	table.insert(conns, pp.Triggered:Connect(fn))
end

function ZS:Start()
	local world = Workspace:FindFirstChild("World")
	local folder = world and world:FindFirstChild("Frontiers")
	if not folder then
		return
	end
	local n = 0
	for _, site in Config.get("Frontiers").sites do
		local f = folder:FindFirstChild(site.id)
		local m = f and f:FindFirstChild("ZipLine")
		local up = m and m:FindFirstChild("ZipUp") :: BasePart?
		local go = m and m:FindFirstChild("ZipGo") :: BasePart?
		if up and go then
			n += 1
			prompt(up, "thrill.zip.up", "thrill.zip.up.do", function(p)
				ZS.up(p, site, up)
			end)
			prompt(go, "thrill.zip", "thrill.zip.do", function(p)
				ZS.go(p, site, go)
			end)
		end
	end
	table.insert(conns, Players.PlayerRemoving:Connect(stop))
	log:info("%d zip lines (a ride takes %.1f s)", n, Logic.zipTime(cfg()))
end

function ZS:Destroy()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	for p in table.clone(riding) do
		stop(p)
	end
end

return ZS
