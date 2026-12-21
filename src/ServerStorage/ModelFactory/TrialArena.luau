--!strict
-- Phase E20: the Proving Ground arena, built in the look of one world (Config/Ecosystems.arena, tint, glow, extra).
-- Floor, walls with light bands, cover blocks and themed props from primitives; about 120 parts.
local Workspace = game:GetService("Workspace")
local B = require(script.Parent.Build)

local A = {}

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- one themed prop at `cf` (ground level). kind = the world's `extra`
local function prop(m: Model, kind: string, cf: CFrame, wall: Color3, glow: Color3, rng: Random)
	local h = rng:NextNumber(0.8, 1.3)
	local Mat = Enum.Material
	if kind == "crystals" or kind == "shards" or kind == "coral" or kind == "bones" then
		local mat = if kind == "crystals" then Mat.Ice elseif kind == "shards" then Mat.Glass else Mat.Slate
		local col = if kind == "bones" then Color3.fromRGB(206, 196, 172) else glow:Lerp(wall, 0.35)
		for i = -1, 1 do
			local lean = CFrame.Angles(0.1 * i, 0, -0.3 * i)
			local size = Vector3.new(1.6, (9 - math.abs(i) * 3) * h, 1.6)
			B.part(
				m,
				size,
				cf * CFrame.new(i * 1.8, 3 * h, 0) * lean,
				{ name = "Spike", color = col, mat = mat }
			)
		end
	elseif kind == "roots" or kind == "straw" then
		local bark = { name = "Trunk", color = Color3.fromRGB(70, 54, 38), mat = Mat.Wood }
		B.cylinder(m, 1.2 * h, 16 * h, cf * CFrame.new(0, 8 * h, 0), bark)
		if kind == "straw" then
			local hay = { name = "Bale", color = Color3.fromRGB(196, 166, 90), mat = Mat.Fabric }
			B.cylinder(m, 3, 4, cf * CFrame.new(4, 2, 1) * CFrame.Angles(math.rad(90), 0, 0), hay)
		else
			local branch = cf * CFrame.new(1.6, 11 * h, 0) * CFrame.Angles(0, 0, -0.9)
			B.part(m, Vector3.new(0.9, 9 * h, 0.9), branch, bark)
		end
	elseif kind == "rocks" or kind == "ash" or kind == "feathers" then
		local col = wall:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.25))
		local stone = { name = "Rock", color = col, mat = Mat.Slate }
		B.part(
			m,
			Vector3.new(8, 6, 7) * h,
			cf * CFrame.new(0, 2 * h, 0) * CFrame.Angles(0.2, h * 5, 0.15),
			stone
		)
		B.part(m, Vector3.new(4, 4, 4) * h, cf * CFrame.new(5, 1, 2) * CFrame.Angles(0.4, h, 0.3), stone)
	elseif kind == "coils" or kind == "servos" or kind == "sacs" or kind == "tumors" then
		-- machine pillar or specimen tank with a lit core
		local steel = { name = "Base", color = wall, mat = Mat.Metal }
		B.cylinder(m, 2.6, 1.2, cf * CFrame.new(0, 0.6, 0), steel)
		B.cylinder(m, 1.7, 9 * h, cf * CFrame.new(0, 4.5 * h + 1, 0), {
			name = "Tank",
			color = glow,
			mat = if kind == "coils" then Mat.Neon else Mat.Glass,
			transparency = if kind == "coils" then 0.1 else 0.4,
		})
		B.cylinder(m, 2.4, 1.2, cf * CFrame.new(0, 9 * h + 1.4, 0), steel)
	else
		-- city, works, port, bunker, metro, prison: containers, pipes and lamps
		local rust = wall:Lerp(Color3.fromRGB(120, 66, 40), rng:NextNumber(0.1, 0.6))
		local crate = { name = "Crate", color = rust, mat = Mat.CorrodedMetal }
		B.part(m, Vector3.new(8, 8, 18), cf * CFrame.new(0, 4, 0), crate)
		local pole = { name = "Pole", color = wall, mat = Mat.Metal }
		B.part(m, Vector3.new(0.5, 14, 0.5), cf * CFrame.new(5.5, 7, 0), pole)
		local lamp = { name = "Lamp", color = glow, mat = Mat.Neon }
		B.part(m, Vector3.new(1.4, 0.6, 1.4), cf * CFrame.new(5.5, 14, 0), lamp)
	end
end

function A.build(world: any, c: any, origin: Vector3): Model
	local m = B.model(nil, "ProvingGround")
	local rng = Random.new(world.id * 101)
	local size, tall = c.size, c.wall
	local floorC, wallC, glow = rgb(world.arena.floor), rgb(world.arena.wall), rgb(world.glow)
	local mat = (Enum.Material :: any)[world.arena.material]
	local at = CFrame.new(origin)
	B.part(
		m,
		Vector3.new(size, 4, size),
		at * CFrame.new(0, -2, 0),
		{ name = "Floor", color = floorC, mat = mat }
	)
	for i = 0, 3 do
		local side = at * CFrame.Angles(0, math.rad(90 * i), 0) * CFrame.new(0, tall / 2, size / 2)
		B.part(
			m,
			Vector3.new(size, tall, 4),
			side,
			{ name = "Wall", color = wallC, mat = Enum.Material.Concrete }
		)
		B.part(m, Vector3.new(size, 0.8, 0.4), side * CFrame.new(0, tall * 0.2, -2.2), {
			name = "LightBand",
			color = glow,
			mat = Enum.Material.Neon,
			canCollide = false,
		})
		-- nobody climbs or flies out
		B.part(m, Vector3.new(size, 120, 2), side * CFrame.new(0, tall / 2 + 60, 0), {
			name = "Barrier",
			transparency = 1,
			canQuery = false,
		})
		local lamp = B.part(m, Vector3.new(3, 1, 3), side * CFrame.new(size * 0.3, tall / 2 + 1, -6), {
			name = "Flood",
			color = Color3.fromRGB(255, 244, 220),
			mat = Enum.Material.Neon,
			canCollide = false,
		})
		local l = Instance.new("SpotLight")
		l.Face, l.Range, l.Angle, l.Brightness, l.Color = Enum.NormalId.Bottom, 60, 120, 2, lamp.Color
		l.Parent = lamp
	end
	for i = 1, c.cover.count do
		local a = i / c.cover.count * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local d = if i % 2 == 0 then c.cover.min else rng:NextNumber(c.cover.min + 18, c.cover.max)
		local cf = at
			* CFrame.new(math.cos(a) * d, 0, math.sin(a) * d)
			* CFrame.Angles(0, rng:NextNumber(0, 3), 0)
		B.part(m, Vector3.new(11, 5, 2.6), cf * CFrame.new(0, 2.5, 0), {
			name = "Cover",
			color = wallC:Lerp(floorC, 0.3),
			mat = Enum.Material.Concrete,
		})
		B.part(m, Vector3.new(11, 0.3, 0.2), cf * CFrame.new(0, 4.2, -1.35), {
			name = "Stripe",
			color = glow,
			mat = Enum.Material.Neon,
			canCollide = false,
		})
	end
	for i = 1, c.props do
		-- along the walls, so the middle stays open for the boss
		local a = i / c.props * math.pi * 2
		local d = size * 0.45
		local x = math.clamp(math.cos(a) * d * 1.35, -d, d)
		local z = math.clamp(math.sin(a) * d * 1.35, -d, d)
		local cf = at * CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
		prop(m, world.extra, cf, wallC, glow, rng)
	end
	m.Parent = Workspace
	return m
end

return A
