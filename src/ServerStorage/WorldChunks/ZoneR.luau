--!strict
-- Phase E28: World 17, Saltmere, the Sunken City (sixth row, east). The sea came in and stayed: knee-deep water over
-- every street (a see-through sheet you wade through; it blocks nothing and rays pass through it), houses sunk to
-- their windows and leaning, broken walls, wrecked boats, coral and anemones growing over the ruins (world 17's
-- "coral"), a lighthouse whose lamp still turns at night and a bridge broken in the middle. Buildings, outpost,
-- scatter and markers come from Config.ZoneLayouts.R (LayoutBuilder). The pump station's "FloodPumps" is the
-- sunken_pumps objective; the drowned cathedral's "AbyssGate" starts the Abyssal King.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneR = {}

local SEA = Color3.fromRGB(46, 96, 104)
local CORAL = {
	Color3.fromRGB(240, 110, 120),
	Color3.fromRGB(250, 160, 80),
	Color3.fromRGB(90, 210, 200),
	Color3.fromRGB(190, 120, 230),
}

function ZoneR.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "R")
	local ex = Config.get("ZoneLayouts").R.extras
	local size = Config.get("Zones").R.size
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local f = Instance.new("Folder")
	f.Name = "SunkenCity"
	f.Parent = zone

	-- the flood: one see-through sheet (no collision, no queries: rays, drops and footsteps go to the ground under it)
	local wt = ex.water
	local sea = B.part(
		f,
		Vector3.new(size[1] - wt.margin * 2, 0.4, size[2] - wt.margin * 2),
		o * CFrame.new(0, wt.level - 0.2, 0),
		-- smooth plastic, not Glass: Roblox hides see-through parts behind Glass (fences, pickup rings)
		{ name = "FloodWater", color = SEA, mat = Enum.Material.SmoothPlastic, canCollide = false }
	)
	sea.Transparency = 0.4
	sea.Reflectance = 0.12
	sea.CanQuery = false
	sea.CanTouch = false
	sea.CastShadow = false
	-- a dark seabed tint under the water so the streets read as drowned
	local bed = B.part(
		f,
		Vector3.new(size[1] - wt.margin * 2, 0.1, size[2] - wt.margin * 2),
		o * CFrame.new(0, 0.1, 0),
		{ name = "Seabed", color = C.Gravel:Lerp(SEA, 0.45), mat = Enum.Material.Sand, canCollide = false }
	)
	bed.CanQuery = false

	-- sunken houses: walls up to the window line, a leaning roof, dark empty windows
	for _, h in ex.houses do
		local cf = o * CFrame.new(h[1], 0, h[2]) * CFrame.Angles(0, 0, math.rad(h[5]))
		local w, d, wallH = h[3], h[4], 7
		B.part(
			f,
			Vector3.new(w, wallH, d),
			cf * CFrame.new(0, wallH / 2 - 1, 0),
			{ name = "SunkHouse", color = C.CivCream:Lerp(SEA, 0.25), mat = M.Brick }
		)
		for side = -1, 1, 2 do
			B.wedge(
				f,
				Vector3.new(w + 1, 5, d / 2 + 0.5),
				cf
					* CFrame.new(0, wallH + 1.5, side * d / 4)
					* CFrame.Angles(0, side == 1 and 0 or math.rad(180), 0),
				{ name = "SunkRoof", color = C.Rust:Lerp(C.DarkSteel, 0.4), mat = Enum.Material.Slate }
			)
		end
		for k = -1, 1, 2 do
			B.part(
				f,
				Vector3.new(3, 2.5, 0.2),
				cf * CFrame.new(k * w / 4, wallH - 2.2, -d / 2 - 0.05),
				{ name = "Window", color = C.Black, mat = M.Plastic, canCollide = false }
			)
		end
	end

	-- broken walls: a run of stones with a jagged top
	local rng = Random.new(1717)
	for _, r in ex.ruins do
		local cf = o * CFrame.new(r[1], 0, r[2]) * CFrame.Angles(0, r[5], 0)
		local pieces = math.floor(r[3] / 4)
		for k = 0, pieces - 1 do
			local hh = r[4] * rng:NextNumber(0.35, 1)
			B.part(
				f,
				Vector3.new(4, hh, 2),
				cf * CFrame.new(-r[3] / 2 + 2 + k * 4, hh / 2, 0),
				{ name = "RuinWall", color = C.Concrete:Lerp(C.Bone, 0.3), mat = M.Brick }
			)
		end
	end

	-- wrecked boats lying on their side
	for _, b in ex.boats do
		local cf = o * CFrame.new(b[1], 0, b[2]) * CFrame.Angles(0, b[4], math.rad(24))
		local len = b[3]
		B.part(
			f,
			Vector3.new(7, 4, len - 6),
			cf * CFrame.new(0, 2, 0),
			{ name = "Hull", color = C.White:Lerp(C.Rust, 0.35), mat = M.Wood }
		)
		B.wedge(
			f,
			Vector3.new(7, 4, 6),
			cf * CFrame.new(0, 2, -len / 2 + 3) * CFrame.Angles(0, math.rad(180), 0),
			{ name = "Bow", color = C.White:Lerp(C.Rust, 0.35), mat = M.Wood }
		)
		B.part(
			f,
			Vector3.new(4, 3, 6),
			cf * CFrame.new(0, 5.5, 3),
			{ name = "Cabin", color = C.CivBlue, mat = M.Wood }
		)
		B.cylinder(f, 0.3, 12, cf * CFrame.new(0, 10, -2), { name = "Mast", color = C.Wood, mat = M.Wood })
	end

	-- the lighthouse: a tapering white-and-red tower on a rock, a gallery and a lamp room
	local lh = ex.lighthouse
	local lcf = o * CFrame.new(lh.x, 0, lh.z)
	Kits.rock(f, lcf, 2.4)
	local bands = 6
	for i = 0, bands - 1 do
		local r = 6 - i * 0.5
		B.cylinder(
			f,
			r,
			lh.height / bands,
			lcf * CFrame.new(0, 3 + (i + 0.5) * lh.height / bands, 0),
			{ name = "Lighthouse", color = (i % 2 == 0) and C.White or C.Red, mat = M.Concrete }
		)
	end
	local top = lh.height + 3
	B.cylinder(f, 4.5, 0.6, lcf * CFrame.new(0, top + 0.3, 0), { color = C.DarkSteel, mat = M.Metal })
	local lamp = B.cylinder(
		f,
		2.2,
		3.5,
		lcf * CFrame.new(0, top + 2.4, 0),
		{ name = "LighthouseLamp", color = Color3.fromRGB(255, 236, 170), mat = M.Neon, canCollide = false }
	)
	local sl = Instance.new("SpotLight")
	sl.Range, sl.Angle, sl.Brightness, sl.Face = 60, 30, 3, Enum.NormalId.Front
	sl.Color = Color3.fromRGB(255, 236, 170)
	sl.Parent = lamp
	lamp:SetAttribute("SpinPivot", CFrame.new(lamp.Position)) -- turn about the world vertical
	lamp:SetAttribute("SpinRPM", 4)
	game:GetService("CollectionService"):AddTag(lamp, "Spin") -- AmbientController turns it (client only)
	B.cylinder(f, 3, 2, lcf * CFrame.new(0, top + 5.2, 0), { color = C.Red, mat = M.Metal })

	-- the broken bridge: two ramps on piers that stop short of each other
	local br = ex.bridge
	local a, b2 = Vector3.new(br[1], 0, br[2]), Vector3.new(br[3], 0, br[4])
	local len = (b2 - a).Magnitude
	local dir = (b2 - a).Unit
	for _, half in { { 0, 0.42 }, { 0.58, 1 } } do
		local p0, p1 = a + dir * (len * half[1]), a + dir * (len * half[2])
		local mid = (p0 + p1) / 2 + Vector3.new(0, br[5], 0)
		local cf = o * CFrame.lookAt(mid, mid + dir)
		B.part(
			f,
			Vector3.new(12, 1.4, (p1 - p0).Magnitude),
			cf,
			{ name = "BridgeDeck", color = C.Concrete, mat = M.Concrete }
		)
		for _, s in { -1, 1 } do
			B.part(f, Vector3.new(0.5, 1.6, (p1 - p0).Magnitude), cf * CFrame.new(s * 5.8, 1.5, 0), {
				name = "Rail",
				color = C.Rust,
				mat = M.Metal,
			})
		end
		B.part(f, Vector3.new(4, br[5], 4), o * CFrame.new(mid.X, br[5] / 2 - 0.7, mid.Z), {
			name = "Pier",
			color = C.Concrete:Lerp(SEA, 0.3),
			mat = M.Concrete,
		})
	end

	-- coral: clumps of branches and round anemones on the seabed, kept off the buildings by staying random but small
	local cr = Random.new(ex.coral.seed)
	for _ = 1, ex.coral.count do
		local x = cr:NextNumber(-size[1] / 2 + 20, size[1] / 2 - 20)
		local z = cr:NextNumber(-size[2] / 2 + 20, size[2] / 2 - 20)
		local col = CORAL[cr:NextInteger(1, #CORAL)]
		local cf = o * CFrame.new(x, 0, z)
		for k = 1, 3 do
			local h = cr:NextNumber(1.2, 3.2)
			B.cylinder(
				f,
				0.25,
				h,
				cf
					* CFrame.Angles(cr:NextNumber(-0.5, 0.5), 0, cr:NextNumber(-0.5, 0.5))
					* CFrame.new(k - 2, h / 2, 0),
				{ name = "Coral", color = col, mat = Enum.Material.SmoothPlastic, canCollide = false }
			)
		end
		B.ball(
			f,
			Vector3.new(1.4, 1, 1.4),
			cf * CFrame.new(0.8, 0.5, 1),
			{ name = "Anemone", color = col:Lerp(C.White, 0.3), mat = M.Neon, canCollide = false }
		)
	end

	for _, s in ex.signs do
		Kits.sign(
			f,
			o * CFrame.new(s[1], 0, s[2]) * CFrame.Angles(0, math.atan2(-s[1], -s[2]), 0),
			"poi.sunkensign"
		)
	end
	return zone
end

return ZoneR
