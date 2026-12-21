--!strict
-- Phase E10: footsteps for you and nearby players (surface from Humanoid.FloorMaterial, cadence by distance
-- travelled and stance), footprints in snow/sand/mud, splashes in water, and door open/close/break sounds.
-- Sounds come from Config/Audio (footsteps / world); empty ids are PLACEHOLDER and stay silent, the visuals still work.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local I = require(Shared.Logic.Immersion)

local F = {}
F.Deps = { "AudioController" }
local audio: any
local me = Players.LocalPlayer

type Track = { last: Vector3, dist: number, left: boolean }
local tracks: { [Model]: Track } = {}
local folder: Folder
local prints: { { part: BasePart, born: number } } = {}
local printIdx = 0
local splashPart: Part
local splash: ParticleEmitter

function F:Init(all)
	audio = all.AudioController
end

local function rayParams(): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { folder }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(ignore, pl.Character)
		end
	end
	local z = Workspace:FindFirstChild("Zombies")
	if z then
		table.insert(ignore, z)
	end
	p.FilterDescendantsInstances = ignore
	return p
end

local function footprint(cfg: any, root: BasePart, left: boolean)
	local side = root.CFrame.RightVector * (left and -0.5 or 0.5)
	local hit = Workspace:Raycast(root.Position + side, Vector3.new(0, -6, 0), rayParams())
	if not hit then
		return
	end
	printIdx = printIdx % cfg.footsteps.maxPrints + 1
	local slot = prints[printIdx]
	if not slot then
		local p = Instance.new("Part")
		p.Name = "Footprint"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size = Vector3.new(0.7, 0.05, 1.15)
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = folder
		slot = { part = p, born = 0 }
		prints[printIdx] = slot
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	local at = hit.Position + Vector3.new(0, 0.03, 0)
	slot.part.CFrame = CFrame.lookAt(at, at + look.Unit)
	slot.part.Color = hit.Instance.Color:Lerp(Color3.new(0.15, 0.15, 0.17), 0.35)
	slot.part.Transparency = 0.35
	slot.born = os.clock()
end

local function doSplash(pos: Vector3, toxic: boolean)
	splashPart.Position = pos
	splash.Color = ColorSequence.new(toxic and Color3.fromRGB(120, 170, 60) or Color3.fromRGB(170, 200, 220))
	splash:Emit(8)
end

local function step(cfg: any, char: Model, hum: Humanoid, root: BasePart, t: Track, isMe: boolean)
	local owner = Players:GetPlayerFromCharacter(char)
	local wading = owner ~= nil and owner:GetAttribute("Wading") == true
	local cat = I.surface(cfg, hum.FloorMaterial.Name, wading)
	local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local stance = (owner and owner:GetAttribute("Crouched")) and "crouch"
		or (speed > 20 and "sprint" or "walk")
	t.left = not t.left
	local vol = cfg.footsteps.volume[stance] * (isMe and 1 or 0.8)
	audio.play(Config.get("Audio").footsteps[cat], root.Position - Vector3.new(0, 2.5, 0), vol, nil, "step")
	if cfg.footsteps.prints[cat] then
		footprint(cfg, root, t.left)
	end
	if cfg.footsteps.splash[cat] then
		doSplash(root.Position - Vector3.new(0, 2.6, 0), wading)
	end
end

local function hookDoor(panel: Instance)
	if not panel:IsA("BasePart") then
		return
	end
	local function play(which: string)
		local cam = Workspace.CurrentCamera
		if cam and (cam.CFrame.Position - panel.Position).Magnitude < 120 then
			audio.play(Config.get("Audio").world[which], panel.Position, 0.7, nil, "world")
		end
	end
	panel:GetAttributeChangedSignal("Open"):Connect(function()
		play(panel:GetAttribute("Open") and "doorOpen" or "doorClose")
	end)
	panel:GetAttributeChangedSignal("Broken"):Connect(function()
		if panel:GetAttribute("Broken") then
			play("doorBreak")
		end
	end)
end

function F:Start()
	local cfg = Config.get("Immersion")
	folder = Instance.new("Folder")
	folder.Name = "Footprints"
	folder.Parent = Workspace
	splashPart = Instance.new("Part")
	splashPart.Name = "Splash"
	splashPart.Anchored, splashPart.CanCollide, splashPart.CanQuery, splashPart.CanTouch =
		true, false, false, false
	splashPart.Transparency, splashPart.Size = 1, Vector3.new(0.5, 0.1, 0.5)
	splash = Instance.new("ParticleEmitter")
	splash.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- built-in engine texture, not an asset id
	splash.Rate, splash.Lifetime, splash.Speed = 0, NumberRange.new(0.35, 0.6), NumberRange.new(6, 10)
	splash.SpreadAngle = Vector2.new(35, 35)
	splash.Acceleration = Vector3.new(0, -40, 0)
	splash.Size =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.1) })
	splash.Transparency =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	splash.EmissionDirection = Enum.NormalId.Top
	splash.Parent = splashPart
	splashPart.Parent = folder

	for _, d in CollectionService:GetTagged("Door") do
		hookDoor(d)
	end
	CollectionService:GetInstanceAddedSignal("Door"):Connect(hookDoor)

	local acc, fade = 0, 0
	RunService.Heartbeat:Connect(Profile.wrap("C/Footstep", function(dt)
		acc += dt
		fade += dt
		if acc < 0.05 then
			return
		end
		acc = 0
		local cam = Workspace.CurrentCamera
		local camPos = cam and cam.CFrame.Position or Vector3.zero
		local seen: { [Model]: boolean } = {}
		for _, pl in Players:GetPlayers() do
			local char = pl.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if char and hum and root and hum.Health > 0 and not hum.SeatPart then
				local isMe = pl == me
				if isMe or (root.Position - camPos).Magnitude <= cfg.footsteps.hearRange then
					seen[char] = true
					local t = tracks[char]
					if not t then
						t = { last = root.Position, dist = 0, left = false }
						tracks[char] = t
					end
					local moved = ((root.Position - t.last) * Vector3.new(1, 0, 1)).Magnitude
					t.last = root.Position
					local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
					if
						hum.FloorMaterial ~= Enum.Material.Air
						and speed >= cfg.footsteps.minSpeed
						and moved < 20
					then
						t.dist += moved
						local stance = pl:GetAttribute("Crouched") and "crouch"
							or (speed > 20 and "sprint" or "walk")
						if t.dist >= I.stride(cfg, stance) then
							t.dist = 0
							step(cfg, char, hum, root, t, isMe)
						end
					end
				end
			end
		end
		for char in tracks do
			if not seen[char] then
				tracks[char] = nil
			end
		end
		-- fade footprints once a second
		if fade >= 1 then
			fade = 0
			local now = os.clock()
			for _, s in prints do
				local age = now - s.born
				s.part.Transparency = age >= cfg.footsteps.printLife and 1
					or 0.35 + 0.65 * (age / cfg.footsteps.printLife)
			end
		end
	end))
end

return F
