--!strict
-- Greywood City blockout: road grid, ~12 enterable POI buildings, filler props, wrecks, spawn/loot markers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Buildings = require(MF.Buildings)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneB = {}

function ZoneB.build(parent: Instance, origin: Vector3)
	local g = Config.get("Greywood")
	local C = Palette.Color
	local zone = Instance.new("Folder")
	zone.Name = "ZoneB"
	zone.Parent = parent
	local rng = Random.new(g.seed)
	local pitch = g.blockSize + g.road
	local total = g.blocks * pitch + g.road
	local o = CFrame.new(origin)
	B.part(
		zone,
		Vector3.new(total, 1, total),
		o * CFrame.new(0, -0.5, 0),
		{ name = "CityPad", color = C.Concrete, mat = Palette.Mat.Concrete }
	)

	-- roads (one segment per street, chunked by block for streaming)
	local function blockCentre(i: number, j: number): Vector3
		return Vector3.new(
			-total / 2 + g.road + g.blockSize / 2 + (i - 1) * pitch,
			0,
			-total / 2 + g.road + g.blockSize / 2 + (j - 1) * pitch
		)
	end
	local roads = Instance.new("Folder")
	roads.Name = "Roads"
	roads.Parent = zone
	for k = 0, g.blocks do
		local c = -total / 2 + g.road / 2 + k * pitch
		Kits.roadSegment(roads, o * CFrame.new(c, 0, 0), total, g.road)
		Kits.roadSegment(roads, o * CFrame.new(0, 0, c) * CFrame.Angles(0, math.rad(90), 0), total, g.road)
	end

	local used: { [string]: any } = {}
	for _, b in g.buildings do
		used[b.bx .. "," .. b.bz] = b
	end
	for i = 1, g.blocks do
		for j = 1, g.blocks do
			local chunk = Instance.new("Folder")
			chunk.Name = string.format("Chunk_%d_%d", i, j)
			chunk.Parent = zone
			local centre = blockCentre(i, j)
			local bcf = o * CFrame.new(centre)
			B.part(
				chunk,
				Vector3.new(g.blockSize, 0.6, g.blockSize),
				bcf * CFrame.new(0, 0.3, 0),
				{ name = "Sidewalk", color = C.Khaki, mat = Palette.Mat.Concrete }
			)
			local b = used[i .. "," .. j]
			-- Phase E6a: blocks holding a safe house skip the random filler (it would block the door)
			local shelterHere = false
			for _, f in Layout.shelterFootprints("B") do
				if
					f.r > 10
					and math.abs(f.x - centre.X) < g.blockSize / 2
					and math.abs(f.z - centre.Z) < g.blockSize / 2
				then
					shelterHere = true
				end
			end
			if b then
				local door, interior = Layout.fittings("B", b.name)
				local bld = Buildings.build(chunk, bcf * CFrame.new(0, 0.6, 0), {
					door = door,
					interior = interior,
					name = b.name,
					w = b.w,
					d = b.d,
					floors = b.floors,
					color = C[b.color],
					loot = b.loot,
					zombies = b.zombies,
					zone = "B",
					locKey = b.locKey,
				})
				bld:SetAttribute("Poi", b.name)
				if b.interact then
					local p = B.part(chunk, Vector3.new(3, 3, 3), bcf * CFrame.new(0, 2.6, b.d / 2 + 5), {
						name = "Interact_" .. b.interact,
						canCollide = false,
						transparency = 1,
						tag = "Interactable",
					})
					p:SetAttribute("InteractId", b.interact)
					p:SetAttribute("LocKey", b.locKey)
					local pp = Instance.new("ProximityPrompt")
					pp.ObjectText, pp.ActionText, pp.MaxActivationDistance, pp.RequiresLineOfSight =
						"", "", 10, false
					pp.Parent = p
				end
			elseif not shelterHere then
				-- filler block: parked wrecks, dumpsters, containers, lamp posts
				for _ = 1, 2 do
					Kits.vehicleWreck(
						chunk,
						bcf
							* CFrame.new(rng:NextNumber(-45, 45), 0.6, rng:NextNumber(-45, 45))
							* CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
						({ C.Rust, C.Steel, C.DarkOlive, C.Khaki })[rng:NextInteger(1, 4)]
					)
				end
				Kits.dumpster(chunk, bcf * CFrame.new(rng:NextNumber(-50, 50), 0.6, rng:NextNumber(-50, 50)))
				Kits.container(
					chunk,
					bcf
						* CFrame.new(rng:NextNumber(-30, 30), 0.6, rng:NextNumber(-30, 30))
						* CFrame.Angles(0, math.rad(90 * rng:NextInteger(0, 1)), 0)
				)
				local zm = B.part(
					chunk,
					Vector3.new(1, 1, 1),
					bcf * CFrame.new(rng:NextNumber(-30, 30), 2, rng:NextNumber(-30, 30)),
					{ name = "ZombieSpawn", canCollide = false, transparency = 1, tag = "ZombieSpawn" }
				)
				zm:SetAttribute("Zone", "B")
			end
			Kits.lamp(chunk, bcf * CFrame.new(g.blockSize / 2 - 4, 0.6, g.blockSize / 2 - 4))
			-- street barricades at some intersections create blocked routes
			if rng:NextNumber() < 0.35 then
				Kits.barrier(
					chunk,
					o
						* CFrame.new(centre.X + pitch / 2, 0, centre.Z + rng:NextNumber(-30, 30))
						* CFrame.Angles(0, math.rad(90), 0)
				)
			end
		end
	end
	Kits.sign(zone, o * CFrame.new(0, 0, -total / 2 - 6), "zone.B")
	return zone
end

return ZoneB
