--!strict
-- Phase E43: the ways in and out of the underground regions (Config/Underworld, built by WorldChunks/Underworld).
--   * Surface entrances: open ones are stairwell huts (on the map); secret ones look like a drain grate or a crack in
--     the ground with a faint draught, no map mark. Holding the prompt takes you down to the room it leads to; the
--     first use of a secret one is recorded as found (SecretService.passage).
--   * Every underground room has a way up (stairs + exit sign) back to the nearest surface entrance of its region.
-- Server checks: alive, not seated, within reach of the prompt. Travel streams the destination in first.
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Pois = require(Shared.Logic.Pois)
local U = require(Shared.Logic.Underworld)
local Net = require(Shared.Net.Server)
local Signal = require(Shared.Util.Signal)
local Logger = require(Shared.Util.Logger)
local OpenGround = require(script.Parent.Parent.Lib.OpenGround)

local log = Logger.new("Underworld")
local Under = {}
Under.Deps = { "WorldService", "SecretService", "AntiExploitService" }
Under.Travelled = Signal.new() -- (player, regionId, down: boolean, entranceId?)

local secret, anti: any
local conns: { RBXScriptConnection } = {}
local folder: Folder? = nil
local surface: { [string]: Vector3 } = {} -- entrance id -> its surface spot
local rooms: { [string]: { [string]: Vector3 } } = {} -- region id -> room id -> arrival spot at its way up

function Under:Init(all)
	secret, anti = all.SecretService, all.AntiExploitService
end

local function cfg(): any
	return Config.get("Underworld")
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if hum and hum.Health > 0 and not hum.SeatPart then root else nil
end

local function travel(p: Player, to: Vector3)
	local root = rootOf(p)
	if not root then
		return
	end
	anti.exempt(p, 6)
	pcall(function()
		p:RequestStreamAroundAsync(to, 4)
	end)
	if rootOf(p) then
		root.AssemblyLinearVelocity = Vector3.zero
		local c = p.Character :: Model
		c:PivotTo(CFrame.new(to + Vector3.new(0, 3.5, 0)))
	end
end

local function near(p: Player, part: BasePart): boolean
	local root = rootOf(p)
	return root ~= nil and (root.Position - part.Position).Magnitude <= cfg().promptRange + 6
end

-- surface hut (open entrance): a small concrete stairwell with a dark doorway and a sign
local function hut(parent: Instance, at: Vector3, id: string, regionKey: string): BasePart
	local m = Instance.new("Model")
	m.Name = "UnderworldEntrance_" .. id
	local function part(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, collide: boolean): Part
		local p = Instance.new("Part")
		p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat
		p.Anchored, p.CanCollide = true, collide
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local concrete, dark = Color3.fromRGB(128, 128, 122), Color3.fromRGB(18, 18, 20)
	local base = CFrame.new(at)
	part(Vector3.new(10, 0.4, 10), base * CFrame.new(0, 0.2, 0), concrete, Enum.Material.Concrete, true)
	part(Vector3.new(10, 8, 1), base * CFrame.new(0, 4, 4.5), concrete, Enum.Material.Concrete, true)
	for _, x in { -4.5, 4.5 } do
		part(Vector3.new(1, 8, 10), base * CFrame.new(x, 4, 0), concrete, Enum.Material.Concrete, true)
	end
	part(Vector3.new(10, 0.8, 10), base * CFrame.new(0, 8.4, 0), concrete, Enum.Material.Concrete, true)
	part(Vector3.new(8, 7, 0.2), base * CFrame.new(0, 3.9, 3.9), dark, Enum.Material.SmoothPlastic, false)
	for i = 0, 3 do
		part(
			Vector3.new(7, 0.6, 1.4),
			base * CFrame.new(0, 0.3 - i * 0.01, 2.6 - i * 1.4),
			dark,
			Enum.Material.Concrete,
			false
		)
	end
	local sign = part(
		Vector3.new(6, 1.4, 0.3),
		base * CFrame.new(0, 9.6, -5.2),
		Color3.fromRGB(235, 160, 30),
		Enum.Material.Neon,
		false
	)
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Color = 14, 1, Color3.fromRGB(235, 160, 30)
	l.Parent = sign
	local prompt =
		part(Vector3.new(3, 3, 3), base * CFrame.new(0, 2.5, -3), dark, Enum.Material.SmoothPlastic, false)
	prompt.Transparency = 1
	prompt.Name = "WayDown"
	prompt:SetAttribute("LocKey", regionKey)
	prompt:SetAttribute("ActionKey", "uw.down")
	m.PrimaryPart = prompt
	m.Parent = parent
	return prompt
end

-- E48 the gate of a horror place: a black stone arch in the theme's glow, chains across it, two torches
local function horrorGate(
	parent: Instance,
	at: Vector3,
	id: string,
	regionKey: string,
	glow: Color3
): BasePart
	local m = Instance.new("Model")
	m.Name = "HorrorGate_" .. id
	local base = CFrame.new(at)
	local function part(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, collide: boolean): Part
		local p = Instance.new("Part")
		p.Size, p.CFrame, p.Color, p.Material = size, base * cf, color, mat
		p.Anchored, p.CanCollide = true, collide
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local stone, dark = Color3.fromRGB(34, 32, 34), Color3.fromRGB(8, 8, 10)
	part(Vector3.new(18, 0.6, 14), CFrame.new(0, 0.3, 0), stone, Enum.Material.Basalt, true)
	for _, s in { -1, 1 } do
		part(
			Vector3.new(3.4, 15, 4),
			CFrame.new(s * 6, 7.5, 3) * CFrame.Angles(0, 0, s * 0.06),
			stone,
			Enum.Material.Basalt,
			true
		)
		part(
			Vector3.new(1.2, 6, 1.2),
			CFrame.new(s * 7.6, 17, 3) * CFrame.Angles(0, 0, s * -0.4),
			Color3.fromRGB(205, 196, 170),
			Enum.Material.Limestone,
			false
		)
		part(Vector3.new(0.5, 6, 0.5), CFrame.new(s * 8, 3.4, -4), stone, Enum.Material.Metal, true)
		local flame = part(Vector3.new(1, 1, 1), CFrame.new(s * 8, 6.8, -4), glow, Enum.Material.Neon, false)
		local fire = Instance.new("Fire")
		fire.Size, fire.Heat, fire.Color, fire.SecondaryColor = 4, 7, glow, dark
		fire.Parent = flame
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness = glow, 30, 2
		l.Parent = flame
	end
	part(Vector3.new(17, 3.4, 4.4), CFrame.new(0, 15.6, 3), stone, Enum.Material.Basalt, true)
	part(Vector3.new(9, 14, 0.6), CFrame.new(0, 7, 4.6), dark, Enum.Material.SmoothPlastic, true)
	part(Vector3.new(8.6, 13.4, 0.2), CFrame.new(0, 6.9, 4), glow, Enum.Material.ForceField, false)
	for i = 0, 2 do
		part(
			Vector3.new(11, 0.4, 0.4),
			CFrame.new(0, 4 + i * 3.4, 1.4) * CFrame.Angles(0, 0, if i % 2 == 0 then 0.3 else -0.3),
			Color3.fromRGB(70, 62, 56),
			Enum.Material.CorrodedMetal,
			false
		)
	end
	local mist =
		part(Vector3.new(10, 0.4, 6), CFrame.new(0, 0.7, 0), dark, Enum.Material.SmoothPlastic, false)
	mist.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds" -- engine texture
	e.Color, e.LightEmission = ColorSequence.new(glow:Lerp(dark, 0.4)), 0.3
	e.Size = NumberSequence.new(5, 11)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Rate, e.Lifetime, e.Speed = 7, NumberRange.new(4, 6), NumberRange.new(1, 3)
	e.Parent = mist
	local prompt = part(Vector3.new(4, 4, 4), CFrame.new(0, 3, 0), dark, Enum.Material.SmoothPlastic, false)
	prompt.Transparency = 1
	prompt.Name = "WayDown"
	prompt:SetAttribute("LocKey", regionKey)
	prompt:SetAttribute("ActionKey", "hr.enter")
	m.PrimaryPart = prompt
	m.Parent = parent
	return prompt
end

-- secret entrance: a drain grate in the ground (bars) with a faint draught of dust; looks like street furniture
local function grate(parent: Instance, at: Vector3, id: string): BasePart
	local m = Instance.new("Model")
	m.Name = "Drain_" .. id
	local base = CFrame.new(at)
	local frame = Instance.new("Part")
	frame.Size, frame.CFrame = Vector3.new(4, 0.3, 4), base * CFrame.new(0, 0.15, 0)
	frame.Color, frame.Material = Color3.fromRGB(50, 55, 60), Enum.Material.Metal
	frame.Anchored, frame.CanCollide = true, true
	frame.Parent = m
	for i = -1.5, 1.5, 0.75 do
		local bar = Instance.new("Part")
		bar.Size, bar.CFrame = Vector3.new(0.25, 0.32, 3.6), base * CFrame.new(i, 0.32, 0)
		bar.Color, bar.Material = Color3.fromRGB(18, 18, 20), Enum.Material.Metal
		bar.Anchored, bar.CanCollide = true, false
		bar.Parent = m
	end
	local dust = Instance.new("ParticleEmitter")
	dust.Rate, dust.Lifetime, dust.Speed = 2, NumberRange.new(2, 3), NumberRange.new(1, 2)
	dust.Transparency = NumberSequence.new(0.7, 1)
	dust.Size = NumberSequence.new(0.6, 1.4)
	dust.Color = ColorSequence.new(Color3.fromRGB(170, 165, 150))
	dust.Parent = frame
	frame:SetAttribute("LocKey", "uw.grate")
	frame:SetAttribute("ActionKey", "uw.inspect")
	m.PrimaryPart = frame
	m.Parent = parent
	return frame
end

local function prompt(part: BasePart, hold: number, range: number): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "UnderworldPrompt"
	pp.HoldDuration = hold
	pp.MaxActivationDistance = range
	pp.RequiresLineOfSight = false
	pp.Parent = part
	return pp
end

-- the arrival spot in a room: right in front of its way-up stairs
local function roomArrival(regionId: string, roomId: string): Vector3?
	return rooms[regionId] and rooms[regionId][roomId]
end

-- the open entrance of a region nearest to a room (its way up leads there)
local function exitFor(region: any, roomId: string): Vector3?
	local room = U.room(region, roomId)
	if not room then
		return nil
	end
	local rp = U.roomPos(region, room)
	local best, bestD = nil, math.huge
	for _, e in region.entrances do
		local s = surface[e.id]
		local target = U.room(region, e.room)
		if s and target and not e.secret then
			local tp = U.roomPos(region, target)
			local d = (Vector3.new(tp.X, 0, tp.Z) - Vector3.new(rp.X, 0, rp.Z)).Magnitude
			if d < bestD then
				best, bestD = s, d
			end
		end
	end
	return best
end

function Under.down(p: Player, region: any, e: any, part: BasePart): boolean
	if not near(p, part) then
		return false
	end
	local to = roomArrival(region.id, e.room)
	if not to then
		return false
	end
	if e.secret then
		secret.passage(p, e.id)
	end
	travel(p, to)
	Net.fire(p, "Notify", "uw.entered", { place = region.nameKey })
	Under.Travelled:Fire(p, region.id, true, e.id)
	return true
end

function Under.up(p: Player, region: any, roomId: string, part: BasePart): boolean
	if not near(p, part) then
		return false
	end
	local to = exitFor(region, roomId)
	if not to then
		return false
	end
	travel(p, to + Vector3.new(0, 0, if region.horror then -12 else -6))
	Under.Travelled:Fire(p, region.id, false, nil)
	return true
end

-- Studio admin: use the prompt on this part as if held
local handlers: { [BasePart]: (Player) -> boolean } = {}
function Under.testUse(p: Player, part: BasePart): boolean
	local h = handlers[part]
	return h ~= nil and h(p)
end

-- Studio admin: the surface spot of an entrance / arrival spot of a room
function Under.spotOf(id: string): Vector3?
	if surface[id] then
		return surface[id]
	end
	for _, list in rooms do
		if list[id] then
			return list[id]
		end
	end
	return nil
end

function Under:Start()
	local f = Instance.new("Folder")
	f.Name = "UnderworldEntrances"
	f.Parent = Workspace
	folder = f
	-- arrivals: the way-up prompts built with the world
	for _, part in CollectionService:GetTagged("UnderworldExit") do
		if part:IsA("BasePart") then
			local regionId, roomId = part:GetAttribute("Region"), part:GetAttribute("Room")
			if type(regionId) == "string" and type(roomId) == "string" then
				rooms[regionId] = rooms[regionId] or {}
				rooms[regionId][roomId] = part.Position - Vector3.new(0, 2.5, 0)
				local region = U.region(regionId)
				local pp = prompt(part, cfg().travelHold, cfg().promptRange)
				table.insert(
					conns,
					pp.Triggered:Connect(function(p: Player)
						if region then
							Under.up(p, region, roomId, part)
						end
					end)
				)
				handlers[part] = function(p: Player): boolean
					return region ~= nil and Under.up(p, region, roomId, part)
				end
				table.insert(
					conns,
					pp.Destroying:Connect(function()
						handlers[part] = nil
					end)
				)
			end
		end
	end
	for _, region in U.all() do
		for _, e in region.entrances do
			local spot = U.entranceSpot(e, Pois.get)
			if not spot then
				log:warn("entrance %s: no place %s", e.id, e.poi)
				continue
			end
			local at = OpenGround.near(spot, 10, { "UnderworldEntrances", "Checkpoints" })
			surface[e.id] = at
			local part: BasePart
			if e.secret then
				part = grate(f, at, e.id)
			elseif region.horror then
				local look = require(ServerStorage.WorldChunks.Horror).LOOK[region.horror.theme]
				part = horrorGate(f, at, e.id, region.nameKey, look.glow)
			else
				part = hut(f, at, e.id, region.nameKey)
			end
			part:SetAttribute("EntranceId", e.id)
			local pp = prompt(part, cfg().travelHold, if e.secret then 6 else cfg().promptRange)
			table.insert(
				conns,
				pp.Triggered:Connect(function(p: Player)
					Under.down(p, region, e, part)
				end)
			)
			handlers[part] = function(p: Player): boolean
				return Under.down(p, region, e, part)
			end
		end
	end
end

function Under:Destroy()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	if folder then
		folder:Destroy()
		folder = nil
	end
end

return Under
