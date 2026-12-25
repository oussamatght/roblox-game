--!strict
-- Player stance and personal gear, server-owned: crouch (attribute "Crouched": slower, quieter, harder for zombies to
-- see; read by VitalsService and ZombieAIService) and the helmet flashlight (attribute "FlashlightOn" + a replicated
-- SpotLight on the head, so squadmates see the beam; zombies at night notice lit players, and lights reveal the Stalker).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local DodgeLogic = require(ReplicatedStorage.Shared.Logic.Dodge)

local Stance = {}
Stance.Deps = { "VitalsService" }

local vitals: any
local dodged: { [Player]: number } = {} -- when they last stepped aside

function Stance:Init(all)
	vitals = all.VitalsService
end

local function lightOf(player: Player, create: boolean): SpotLight?
	local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil
	end
	local l = head:FindFirstChild("Flashlight") :: SpotLight?
	if not l and create then
		local fl = Config.get("Balance").flashlight
		local s = Instance.new("SpotLight")
		s.Name = "Flashlight"
		s.Face = Enum.NormalId.Front
		s.Range, s.Angle, s.Brightness = fl.range, fl.angle, fl.brightness
		s.Color = Color3.fromRGB(255, 244, 220)
		s.Shadows = true
		s.Enabled = false
		s.Parent = head
		l = s
	end
	return l
end

-- E50: the lantern in the left hand, for everybody to see; its warm light reaches all around the player
local function lampOf(player: Player, on: boolean)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("HandLamp")
	if old then
		old:Destroy()
	end
	local hand = (char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")) :: BasePart?
	local src = ReplicatedStorage:FindFirstChild("HandLampModel") :: BasePart?
	if not on or not hand or not src then
		return
	end
	local cfg = Config.get("Balance").flashlight.lamp
	local lamp = src:Clone()
	lamp.Name = "HandLamp"
	lamp.CFrame = hand.CFrame * CFrame.new(0, -hand.Size.Y / 2 - lamp.Size.Y * 0.42, 0)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness = cfg.range, cfg.brightness
	light.Color = Color3.fromRGB(cfg.color[1], cfg.color[2], cfg.color[3])
	light.Parent = lamp
	local flame = Instance.new("Part")
	flame.Name, flame.Shape, flame.Material = "Flame", Enum.PartType.Ball, Enum.Material.Neon
	flame.Color, flame.Size = light.Color, Vector3.one * lamp.Size.Y * 0.2
	flame.CFrame = lamp.CFrame * CFrame.new(0, -lamp.Size.Y * 0.12, 0)
	flame.CanCollide, flame.CanQuery, flame.CanTouch, flame.Massless = false, false, false, true
	local fw = Instance.new("WeldConstraint")
	fw.Part0, fw.Part1, fw.Parent = lamp, flame, flame
	flame.Parent = lamp
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = hand, lamp, lamp
	lamp.Anchored = false
	lamp.Parent = char
end

function Stance.setCrouch(player: Player, on: boolean)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if
		on
		and (player:GetAttribute("Downed") or player:GetAttribute("Mount") or (hum and hum.SeatPart ~= nil))
	then
		on = false
	end
	if (player:GetAttribute("Crouched") == true) ~= on then
		player:SetAttribute("Crouched", on or nil)
		vitals.recalc(player)
	end
end

-- H9: a quick step. The body is moved by its own client; here only the time in which blows miss is given out.
function Stance.dodge(player: Player): boolean
	local cfg = Config.get("Dodge")
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local now = Workspace:GetServerTimeNow()
	if
		not hum
		or hum.Health <= 0
		or hum.SeatPart ~= nil
		or player:GetAttribute("Downed")
		or player:GetAttribute("Mount")
		or not DodgeLogic.ready(cfg, dodged[player], now)
	then
		return false
	end
	dodged[player] = now
	player:SetAttribute("DodgeUntil", now + cfg.safe)
	return true
end

function Stance.setFlashlight(player: Player, on: boolean)
	if on and (player:GetAttribute("Battery") or 100) <= 0 then
		Net.fire(player, "Notify", "survival.batteryDead")
		on = false
	end
	local l = lightOf(player, on)
	if l then
		l.Enabled = on
	end
	lampOf(player, on and l ~= nil)
	player:SetAttribute("FlashlightOn", (on and l ~= nil) or nil)
end

function Stance:Start()
	-- clients need the lantern too (first person), and ServerStorage is not theirs to read
	local props = ServerStorage:FindFirstChild("ArtLibrary")
		and ServerStorage.ArtLibrary:FindFirstChild("Props")
	-- E53: and the gloved arm of the first-person view
	for name, public in { Lamp = "HandLampModel", ArmGlove = "HandArmModel" } do
		local src = props and props:FindFirstChild(name)
		local art = src and src:FindFirstChildWhichIsA("MeshPart")
		if art then
			local m = art:Clone()
			m.Name, m.Massless, m.CastShadow = public, true, false
			m.CanCollide, m.CanQuery, m.CanTouch = false, false, false
			m.Parent = ReplicatedStorage
		end
	end
	Net.on("Crouch", function(player: Player, on: boolean)
		Stance.setCrouch(player, on)
	end)
	Net.on("Dodge", function(player: Player)
		Stance.dodge(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		dodged[player] = nil
	end)
	Net.on("Flashlight", function(player: Player, on: boolean)
		Stance.setFlashlight(player, on)
	end)
	local function onCharacter(player: Player)
		-- new body: standing, light off (the SpotLight is recreated on first use)
		player:SetAttribute("Crouched", nil)
		player:SetAttribute("FlashlightOn", nil)
	end
	for _, p in Players:GetPlayers() do
		p.CharacterAdded:Connect(function()
			onCharacter(p)
		end)
	end
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			onCharacter(p)
		end)
	end)
	-- downed players can't stay crouched
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, p in Players:GetPlayers() do
				if p:GetAttribute("Crouched") and p:GetAttribute("Downed") then
					Stance.setCrouch(p, false)
				end
			end
		end
	end)
end

return Stance
