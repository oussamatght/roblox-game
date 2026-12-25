--!strict
-- Phase E23: sky beams over the campaign's key places, drawn on this client only (cheap neon columns, no lights).
--   red    = the lair of an unlocked world's final boss (until the world is completed)
--   green  = captured outposts (safe zones, travel points)
--   blue   = open side missions (their first destination)
-- The current main mission's yellow beam is drawn by MissionController. Hidden when close or very far, and entirely
-- by Settings → Interface → Sky beams. Data refreshes on campaign / mission / outpost changes and every few seconds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net.Client)
local MapData = require(Shared.Logic.MapData)
local Pois = require(Shared.Logic.Pois)

local SB = {}
SB.Deps = {}

type Spot = { kind: string, x: number, z: number }
local spots: { [string]: Spot } = {}
local parts: { [string]: Part } = {}
local folder: Folder

local function cfg(): any
	return Config.get("Campaign").beams
end

local function makeBeam(kind: string): Part
	local c = cfg()
	local rgb = c.colors[kind]
	local p = Instance.new("Part")
	p.Name = "SkyBeam_" .. kind
	p.Shape = Enum.PartType.Cylinder
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	p.Transparency = 0.55
	p.Size = Vector3.new(c.height, c.width, c.width)
	return p
end

local function firstPlace(objectives: { any }): Vector3?
	for _, o in objectives do
		local name = o.poi or (o.kind == "interact" and o.id) or nil
		if type(name) == "string" then
			local ok, p = pcall(Pois.get, name)
			if ok and p then
				return p
			end
		end
	end
	return nil
end

local function near(x: number, z: number): boolean
	local c = Players.LocalPlayer.Character
	if not c then
		return false
	end
	local p = c:GetPivot().Position
	return (Vector2.new(x, z) - Vector2.new(p.X, p.Z)).Magnitude < cfg().lairRange
end

local function refresh()
	local new: { [string]: Spot } = {}
	-- boss lairs of unlocked, unfinished worlds
	local res = Net.invoke("WorldProgressionRequest")
	if res and res.worlds then
		local open: { [string]: boolean } = {}
		for _, w in res.worlds do
			if w.unlocked and not w.completed and w.zone then
				local bossId = MapData.bossOf(w.zone)
				if bossId then
					open["boss_" .. bossId] = true
				end
			end
		end
		for _, m in MapData.extras() do
			-- E66: every world is open, so only the lairs near this player get a beam, not all eighteen at once
			if m.kind == "boss" and open[m.id] and near(m.x, m.z) then
				new[m.id] = { kind = "boss", x = m.x, z = m.z }
			end
		end
	end
	-- captured outposts
	local outposts = Net.invoke("OutpostList")
	if outposts then
		local captured: { [string]: boolean } = {}
		for _, o in outposts do
			if o.unlocked then
				captured["op_" .. o.id] = true
			end
		end
		for _, m in MapData.extras() do
			if m.kind == "outpost" and captured[m.id] then
				new[m.id] = { kind = "safe", x = m.x, z = m.z }
			end
		end
	end
	-- open side missions
	local list = Net.invoke("MissionList")
	local defs = Config.get("Missions")
	if list and list.available then
		for _, a in list.available do
			local def = defs[a.id]
			if def and not a.main and not a.active then
				local p = firstPlace(def.objectives)
				if p then
					new["side_" .. a.id] = { kind = "side", x = p.X, z = p.Z }
				end
			end
		end
	end
	-- E25: purple over the easter eggs this player has found (never before)
	local secrets = Net.invoke("SecretList")
	if type(secrets) == "table" then
		for id, pos in secrets do
			if typeof(pos) == "Vector3" then
				new["secret_" .. id] = { kind = "secret", x = pos.X, z = pos.Z }
			end
		end
	end
	spots = new
	for id, part in parts do
		if not spots[id] then
			part:Destroy()
			parts[id] = nil
		end
	end
end

function SB:Start()
	folder = Instance.new("Folder")
	folder.Name = "SkyBeams"
	folder.Parent = Workspace
	local busy = false
	local function queue()
		if busy then
			return
		end
		busy = true
		task.delay(1, function()
			local ok, err = pcall(refresh)
			if not ok then
				warn("[SkyBeam] " .. tostring(err))
			end
			busy = false
		end)
	end
	Net.on("WorldProgressionChanged", queue)
	Net.on("MissionResult", queue)
	Net.on("SecretFound", queue)
	task.spawn(function()
		task.wait(8) -- after the profile and the menu
		while true do
			queue()
			task.wait(15)
		end
	end)
	local player = Players.LocalPlayer
	RunService.Heartbeat:Connect(function()
		local c = cfg()
		local on = player:GetAttribute("Setting_skyBeams") ~= false
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		for id, s in spots do
			local d = if root then Vector2.new(s.x - root.Position.X, s.z - root.Position.Z).Magnitude else 0
			local show = on and root ~= nil and d > c.near and d < c.range
			local part = parts[id]
			if show then
				if not part then
					part = makeBeam(s.kind)
					part.CFrame = CFrame.new(s.x, c.height / 2, s.z) * CFrame.Angles(0, 0, math.rad(90))
					part.Parent = folder
					parts[id] = part
				end
			elseif part then
				part:Destroy()
				parts[id] = nil
			end
		end
	end)
end

return SB
