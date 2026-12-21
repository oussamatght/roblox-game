--!strict
-- Phase E15b: the AEGIS specimen hall used by the intro film. A closed dark room far outside the play area with one
-- inert model of each infected type (Config/Story.showcase), a spotlight on each. Built once at boot, always
-- streamed to clients (ModelStreamingMode.Persistent) so the camera can visit it. No AI, no collisions with players,
-- nothing to shoot: purely visual.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local Factory = require(ServerStorage.ModelFactory.Zombies)

local log = Logger.new("Showcase")
local Showcase = {}
Showcase.Deps = { "WorldService" }

local WALL = Color3.fromRGB(26, 28, 30)
local FLOOR = Color3.fromRGB(44, 46, 48)

local function block(parent: Instance, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Places each specimen; returns the hall model. Exposed for tests.
function Showcase.build(): Model
	local cfg = Config.get("Story").showcase
	local zcfg = Config.get("Zombies")
	local o = Vector3.new(cfg.origin[1], cfg.origin[2], cfg.origin[3])
	local hall = Instance.new("Model")
	hall.Name = "SpecimenHall"
	hall.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local n = #cfg.types
	local length = n * cfg.spacing + 40
	local depth, height = 70, 40
	local mid = o + Vector3.new((n - 1) * cfg.spacing / 2, 0, 0)
	-- floor, ceiling, four walls: a closed room so daylight and sky never show
	block(
		hall,
		Vector3.new(length, 1, depth),
		CFrame.new(mid + Vector3.new(0, -0.5, 0)),
		FLOOR,
		Enum.Material.Concrete
	)
	block(
		hall,
		Vector3.new(length, 1, depth),
		CFrame.new(mid + Vector3.new(0, height, 0)),
		WALL,
		Enum.Material.Metal
	)
	block(
		hall,
		Vector3.new(length, height, 1),
		CFrame.new(mid + Vector3.new(0, height / 2, -depth / 2)),
		WALL,
		Enum.Material.Metal
	)
	block(
		hall,
		Vector3.new(length, height, 1),
		CFrame.new(mid + Vector3.new(0, height / 2, depth / 2)),
		WALL,
		Enum.Material.Metal
	)
	block(
		hall,
		Vector3.new(1, height, depth),
		CFrame.new(mid + Vector3.new(-length / 2, height / 2, 0)),
		WALL,
		Enum.Material.Metal
	)
	block(
		hall,
		Vector3.new(1, height, depth),
		CFrame.new(mid + Vector3.new(length / 2, height / 2, 0)),
		WALL,
		Enum.Material.Metal
	)
	-- warning stripe along the back wall
	block(
		hall,
		Vector3.new(length - 2, 0.4, 0.2),
		CFrame.new(mid + Vector3.new(0, 1.2, -depth / 2 + 0.7)),
		Color3.fromRGB(150, 110, 30),
		Enum.Material.Metal
	)
	local rng = Random.new(2032)
	for i, id in cfg.types do
		local zc = zcfg[id]
		if not zc then
			continue
		end
		local ok, m = pcall(Factory.build, id, zc, nil, rng)
		if not ok or not m then
			log:warn("specimen %s failed: %s", id, tostring(m))
			continue
		end
		local spot = o + Vector3.new((i - 1) * cfg.spacing, 0, 0)
		-- pad and plate under each specimen
		block(
			hall,
			Vector3.new(10, 0.4, 10),
			CFrame.new(spot + Vector3.new(0, 0.2, 0)),
			Color3.fromRGB(60, 62, 64),
			Enum.Material.DiamondPlate
		)
		-- only the root is anchored: the limbs hang on their joints, so the body poses itself (anchoring every part
		-- freezes them where the factory created them, collapsed at the root)
		local root = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart") :: BasePart?
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = d == root
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			elseif d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
		-- stand on the pad, facing the camera (+Z)
		m:PivotTo(CFrame.new(spot + Vector3.new(0, 4, 0)) * CFrame.Angles(0, math.pi, 0))
		m.Name = "Specimen_" .. id
		m:SetAttribute("SpecimenId", id)
		m.Parent = hall
		-- spotlight from above
		local lamp = block(
			hall,
			Vector3.new(2, 0.4, 2),
			CFrame.new(spot + Vector3.new(0, height - 1, 6)),
			WALL,
			Enum.Material.Metal
		)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle, light.Range, light.Brightness = 55, height + 10, 4
		light.Color = Color3.fromRGB(cfg.light[1], cfg.light[2], cfg.light[3])
		light.Shadows = true
		light.Parent = lamp
	end
	hall.Parent = Workspace
	-- once the joints have posed the bodies, stand each specimen on its pad
	RunService.Heartbeat:Wait()
	RunService.Heartbeat:Wait()
	for i, id in cfg.types do
		local m = hall:FindFirstChild("Specimen_" .. id) :: Model?
		if m then
			local spot = o + Vector3.new((i - 1) * cfg.spacing, 0, 0)
			local cf, sz = m:GetBoundingBox()
			m:PivotTo(m:GetPivot() + Vector3.new(0, (spot.Y + 0.4) - (cf.Position.Y - sz.Y / 2), 0))
		end
	end
	return hall
end

function Showcase:Start()
	local ok, err = pcall(Showcase.build)
	if not ok then
		log:error("specimen hall failed: %s", tostring(err))
	end
end

return Showcase
