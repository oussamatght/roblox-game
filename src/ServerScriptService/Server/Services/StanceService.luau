--!strict
-- Player stance and personal gear, server-owned: crouch (attribute "Crouched": slower, quieter, harder for zombies to
-- see; read by VitalsService and ZombieAIService) and the helmet flashlight (attribute "FlashlightOn" + a replicated
-- SpotLight on the head, so squadmates see the beam; zombies at night notice lit players, and lights reveal the Stalker).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Config = require(ReplicatedStorage.Shared.Config)

local Stance = {}
Stance.Deps = { "VitalsService" }

local vitals: any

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

function Stance.setCrouch(player: Player, on: boolean)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if on and (player:GetAttribute("Downed") or (hum and hum.SeatPart ~= nil)) then
		on = false
	end
	if (player:GetAttribute("Crouched") == true) ~= on then
		player:SetAttribute("Crouched", on or nil)
		vitals.recalc(player)
	end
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
	player:SetAttribute("FlashlightOn", (on and l ~= nil) or nil)
end

function Stance:Start()
	Net.on("Crouch", function(player: Player, on: boolean)
		Stance.setCrouch(player, on)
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
