--!strict
-- Phase E67: builds the eighteen frontiers (Config/Frontiers). `build` runs before Dressing and Relief: ground, square,
-- villages, spawn markers. `finish` runs after them, when the hills and lakes stand: piers, woods, plants and groves are
-- set onto the real surface.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Config = require(ReplicatedStorage.Shared.Config)
local Logic = require(ReplicatedStorage.Shared.Logic.Frontiers)
local Roads = require(ReplicatedStorage.Shared.Logic.Roads) :: any
local Thrills = require(ReplicatedStorage.Shared.Logic.Thrills)
local MF = ServerStorage.ModelFactory
local Factory = require(MF.Frontiers)
local RuinFactory = require(MF.Ruins)
local AdventureFactory = require(MF.Adventures)
local ThrillFactory = require(MF.Thrills)
local FolkFactory = require(MF.Folk)
local WonderFactory = require(MF.Wonders) :: any
local B = require(MF.Build)

local W = {}
local folders: { [string]: Folder } = {}

local function frame(s: any): CFrame
	return CFrame.new(s.center[1], 0, s.center[2]) * CFrame.Angles(0, math.rad(Logic.yaw(s)), 0)
end

local function free(cfg: any, s: any, x: number, z: number, margin: number): boolean
	if not Logic.free(cfg, x, z, margin, Config.get("Ruins").radius) then
		return false
	end
	local wx, wz = Logic.toWorld(s, x, z)
	return not Roads.onRoad(Config.get("Roads"), wx, wz, margin)
end

function W.build(root: Instance): (Folder, number)
	local cfg = Config.get("Frontiers")
	local folder = Instance.new("Folder")
	folder.Name = "Frontiers"
	folder.Parent = root
	local ruins = Logic.ruins(cfg)
	local places = Logic.places(cfg)
	for _, s in cfg.sites do
		local f = Instance.new("Folder")
		f.Name = s.id
		f.Parent = folder
		folders[s.id] = f
		local o = frame(s)
		-- the plate shows around roads and houses: the same surface as the hills
		local paint = cfg.colors[s.terrain] or Config.get("Relief").colors[s.terrain]
		B.part(f, Vector3.new(cfg.size, 1, cfg.size), o * CFrame.new(0, -0.45, 0), {
			name = "ZoneGround",
			color = Color3.fromRGB(paint[1], paint[2], paint[3]),
			mat = (Enum.Material :: any)[s.terrain],
		})
		local plaza = Factory.plaza(s, cfg.plaza)
		plaza:PivotTo(o)
		plaza.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		plaza.Parent = f
		local gate = Factory.gate(s)
		gate:PivotTo(o * CFrame.new(0, 0, -cfg.size / 2 + 8))
		gate.Parent = f
		-- E68: the ground the balloon stands on
		local spot = Config.get("Adventures").balloon.spot
		local pad = AdventureFactory.pad(Color3.fromRGB(s.light[1], s.light[2], s.light[3]))
		pad:PivotTo(o * CFrame.new(spot[1], 0, spot[2]))
		pad.Parent = f
		-- E69: the watchtower with its zip line, the painted target, the board of the race
		local thrills = Config.get("Thrills")
		local light = Color3.fromRGB(s.light[1], s.light[2], s.light[3])
		local zip = ThrillFactory.zip(thrills.zip, light)
		zip:PivotTo(o)
		zip.Parent = f
		local target = ThrillFactory.target(thrills.target, light)
		target:PivotTo(o * CFrame.new(thrills.target.spot[1], 0.05, thrills.target.spot[2]))
		target.Parent = f
		local race = ThrillFactory.rally(light)
		race:PivotTo(o * CFrame.new(thrills.rally.board[1], 0.05, thrills.rally.board[2]))
		race.Parent = f
		-- E72: the camp of the survivor (FolkService makes them talk)
		local folk = Config.get("Folk")
		local camp = FolkFactory.camp(light)
		local person = FolkFactory.person(folk.people[s.world].id, folk.height)
		person.Parent = camp
		local cx, cz = folk.spot[1], folk.spot[2]
		camp:PivotTo(o * CFrame.lookAt(Vector3.new(cx, 0, cz), Vector3.new(10, 0, -120)))
		camp.Parent = f
		local beacon = Factory.beacon(s)
		beacon:PivotTo(o * CFrame.new(cfg.spots.beacon[1], 0.05, cfg.spots.beacon[2]))
		beacon:SetAttribute("Frontier", s.id)
		beacon.Parent = f
		for _, r in ruins do
			if r.world == s.world then
				-- houses look to the square
				local at = places[r.id]
				RuinFactory.site(f, CFrame.lookAt(at, Vector3.new(s.center[1], 0, s.center[2])), r)
			end
		end
		local rng = Random.new(6700 + s.world)
		for kind, n in cfg.markers do
			local tag = if kind == "zombies" then "ZombieSpawn" else "LootSpawn"
			local placed, tries = 0, 0
			while placed < n and tries < n * cfg.plants.tries do
				tries += 1
				local h = cfg.size / 2 - 20
				local x, z = rng:NextNumber(-h, h), rng:NextNumber(-h, h)
				if free(cfg, s, x, z, 4) then
					placed += 1
					local mk = B.part(
						f,
						Vector3.one,
						o * CFrame.new(x, if kind == "zombies" then 2 else 1, z),
						{ name = tag, canCollide = false, transparency = 1, tag = tag }
					)
					mk:SetAttribute("Zone", s.zone)
				end
			end
		end
		task.wait()
	end
	return folder, B.partCount(folder)
end

-- after Relief: the surface under (x, z), or nil in water or under something built
local function surface(params: RaycastParams, x: number, z: number): Vector3?
	local hit = Workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -70, 0), params)
	if not hit or hit.Normal.Y < 0.7 or hit.Material == Enum.Material.Water then
		return nil
	end
	local name = hit.Instance.Name
	if not hit.Instance:IsA("Terrain") and name ~= "ZoneGround" and name ~= "GroundTile" then
		return nil
	end
	return hit.Position
end

function W.finish(): number
	local cfg = Config.get("Frontiers")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {}
	params.IgnoreWater = false
	local rally = Config.get("Thrills").rally
	local gates = Thrills.gates(rally, cfg, Config.get("Ruins").radius)
	local n = 0
	for _, s in cfg.sites do
		local f = folders[s.id]
		if not f then
			continue
		end
		local o, tint = frame(s), Color3.fromRGB(s.light[1], s.light[2], s.light[3])
		local lake = cfg.spots.lake
		local rng = Random.new(6800 + s.world)
		local green = Instance.new("Folder")
		green.Name = "Plants"
		-- the pier starts on the bank nearest to the square and runs into the lake
		local mid = Vector3.new(lake[1], 0, lake[2])
		local out = -mid.Unit
		local from = mid + out * (cfg.lake.radius + 10)
		local pier = Factory.pier(s)
		pier:PivotTo(
			o
				* CFrame.lookAt(from, mid)
				* CFrame.new(0, math.max(cfg.lake.level, cfg.lake.bankHeight - 1) + 0.6, 0)
		)
		pier.Parent = f
		local h = cfg.size / 2 - 10
		local function scatter(count: number, margin: number, put: (at: Vector3) -> ())
			local placed, tries = 0, 0
			while placed < count and tries < count * cfg.plants.tries do
				tries += 1
				local x, z = rng:NextNumber(-h, h), rng:NextNumber(-h, h)
				if free(cfg, s, x, z, margin) and not Thrills.inGate(rally, gates, x, z, margin) then
					local wx, wz = Logic.toWorld(s, x, z)
					local at = surface(params, wx, wz)
					if at then
						put(at)
						placed += 1
						n += 1
					end
				end
			end
		end
		local sc = cfg.plants.treeScale
		scatter(cfg.plants.trees, 6, function(at)
			local kind = s.trees[if rng:NextNumber() < 0.6 then 1 else 2]
			Factory.tree(
				green,
				kind,
				CFrame.new(at - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
				rng:NextNumber(sc[1], sc[2]),
				tint
			)
		end)
		scatter(cfg.plants.small, 3, function(at)
			local m = Instance.new("Model")
			m.Name = "Plant"
			WonderFactory.plant(
				m,
				s.bed,
				at - Vector3.new(0, 0.1, 0),
				rng:NextInteger(0, 359),
				rng:NextNumber(0.7, 1.4),
				tint
			)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.CastShadow = false -- flowers and ferns: nobody misses their shadow
				end
			end
			m.Parent = green
		end)
		scatter(cfg.plants.groves, 14, function(at)
			local g = WonderFactory.grove(s, 6900 + n)
			g:PivotTo(CFrame.new(at - Vector3.new(0, 0.2, 0)))
			g.Parent = green
		end)
		green.Parent = f
		task.wait()
	end
	return n
end

return W
