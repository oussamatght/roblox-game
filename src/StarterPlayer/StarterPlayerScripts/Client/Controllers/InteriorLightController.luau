--!strict
-- Phase E10: interior lights of procedural buildings (tag InteriorLight, attribute Zone). Fort Sentinel is always
-- lit; Greywood / Iron Valley interiors stay dark, flicker or glow red on emergency power until the Substation is
-- restored (workspace attribute GridPower), then burn steadily. Each bulb's state comes from a position hash, so
-- every client sees the same building. Flickering bulbs only update near the camera.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Util.Profile)
local Config = require(Shared.Config)
local I = require(Shared.Logic.Immersion)

local IL = {}
IL.Deps = {}
local states: { [BasePart]: string } = {}

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function apply(cfg: any, bulb: BasePart)
	local light = bulb:FindFirstChildOfClass("PointLight")
	if not light then
		return
	end
	local zone = bulb:GetAttribute("Zone")
	local state = I.lightState(
		cfg,
		type(zone) == "string" and zone or nil,
		Workspace:GetAttribute("GridPower") == true,
		I.hash(bulb.Position)
	)
	states[bulb] = state
	local i = cfg.interior
	if state == "on" or state == "flicker" then
		light.Enabled, light.Color, light.Brightness = true, rgb(i.color), i.brightness
		bulb.Material, bulb.Color = Enum.Material.Neon, rgb(i.color)
	elseif state == "emergency" then
		light.Enabled, light.Color, light.Brightness = true, rgb(i.emergency), i.emergencyBrightness
		bulb.Material, bulb.Color = Enum.Material.Neon, rgb(i.emergency)
	else
		light.Enabled = false
		bulb.Material, bulb.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(70, 70, 66)
	end
end

function IL.counts(): { [string]: number }
	local out = { on = 0, dead = 0, flicker = 0, emergency = 0 }
	for _, s in states do
		out[s] += 1
	end
	return out
end

function IL:Start()
	local cfg = Config.get("Immersion")
	-- a bulb can replicate before its PointLight child: wait for the light before deciding its state
	local function add(b: Instance)
		if not b:IsA("BasePart") then
			return
		end
		if b:FindFirstChildOfClass("PointLight") then
			apply(cfg, b)
			return
		end
		task.spawn(function()
			if b:WaitForChild("PointLight", 15) then
				apply(cfg, b)
			end
		end)
	end
	for _, b in CollectionService:GetTagged("InteriorLight") do
		add(b)
	end
	CollectionService:GetInstanceAddedSignal("InteriorLight"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("InteriorLight"):Connect(function(b)
		states[b :: BasePart] = nil
	end)
	Workspace:GetAttributeChangedSignal("GridPower"):Connect(function()
		for b in states do
			apply(cfg, b)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(Profile.wrap("C/InteriorLight", function(dt)
		acc += dt
		if acc < 0.12 then
			return
		end
		acc = 0
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local camPos = cam.CFrame.Position
		for b, s in states do
			if s == "flicker" and (b.Position - camPos).Magnitude < cfg.interior.flickerRange then
				local l = b:FindFirstChildOfClass("PointLight")
				if l then
					-- mostly on, with short dropouts and the odd stutter
					local on = math.random() > 0.22
					l.Enabled = on
					b.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
				end
			end
		end
	end))
end

return IL
