--!strict
-- Phase E15: Ashfall Quarry (World 8) blockout. A terraced open pit (stepped stone benches around a sunken arena,
-- open on the south side toward the Crusher House), an inclined conveyor feeding two hoppers, floodlight masts and
-- ash-coloured spoil heaps. Buildings, outpost, scatter and markers come from Config.ZoneLayouts.I (LayoutBuilder).
-- The Crusher House interact "CrusherPit" starts the Quarry Colossus fight inside the pit (BossService ARENAS).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneI = {}

function ZoneI.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "I")
	local ex = Config.get("ZoneLayouts").I.extras
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local ash = Color3.fromRGB(ex.ashColor[1], ex.ashColor[2], ex.ashColor[3])
	local pitFolder = Instance.new("Folder")
	pitFolder.Name = "QuarryPit"
	pitFolder.Parent = zone

	-- terraced pit: ring k (1 = innermost) is a bench of height k * stepHeight, so the walls climb outward
	local pit = ex.pit
	local cx, cz = pit.x, pit.z
	for k = 1, pit.steps do
		local h = k * pit.stepHeight
		local w = pit.w + (k - 1) * pit.stepInset * 2
		local d = pit.d + (k - 1) * pit.stepInset * 2
		local t = pit.stepInset
		local col = k % 2 == 0 and ash or C.Quarry
		local opts = { name = "Terrace" .. k, color = col, mat = M.Rock }
		-- north wall + east/west walls
		B.part(pitFolder, Vector3.new(w + t * 2, h, t), o * CFrame.new(cx, h / 2, cz + d / 2 + t / 2), opts)
		B.part(pitFolder, Vector3.new(t, h, d), o * CFrame.new(cx + w / 2 + t / 2, h / 2, cz), opts)
		B.part(pitFolder, Vector3.new(t, h, d), o * CFrame.new(cx - w / 2 - t / 2, h / 2, cz), opts)
		-- south wall in two halves, leaving the haul-road gap in the middle
		local half = (w + t * 2 - pit.gap) / 2
		for side = -1, 1, 2 do
			B.part(
				pitFolder,
				Vector3.new(half, h, t),
				o * CFrame.new(cx + side * (pit.gap / 2 + half / 2), h / 2, cz - d / 2 - t / 2),
				opts
			)
		end
	end
	-- arena floor (darker, packed dust) and the haul road through the gap
	B.part(
		pitFolder,
		Vector3.new(pit.w, 0.3, pit.d),
		o * CFrame.new(cx, 0.15, cz),
		{ name = "PitFloor", color = ash, mat = Enum.Material.Ground }
	)
	B.part(
		pitFolder,
		Vector3.new(pit.gap - 4, 0.25, pit.stepInset * pit.steps + 20),
		o * CFrame.new(cx, 0.13, cz - pit.d / 2 - (pit.stepInset * pit.steps) / 2),
		{ name = "HaulRoad", color = C.Dirt, mat = Enum.Material.Ground }
	)

	-- inclined conveyor from the Conveyor Hall to the hoppers, on steel legs
	local cv = ex.conveyor
	local a = o * CFrame.new(cv.from[1], 2, cv.from[2])
	local b = o * CFrame.new(cv.to[1], cv.height, cv.to[2])
	local mid = a.Position:Lerp(b.Position, 0.5)
	local len = (b.Position - a.Position).Magnitude
	B.part(
		zone,
		Vector3.new(cv.width, 0.8, len),
		CFrame.lookAt(mid, b.Position),
		{ name = "Conveyor", color = C.DarkSteel, mat = Enum.Material.DiamondPlate }
	)
	for i = 1, 4 do
		local p = a.Position:Lerp(b.Position, i / 5)
		B.part(
			zone,
			Vector3.new(0.8, p.Y, 0.8),
			CFrame.new(p.X, p.Y / 2, p.Z),
			{ name = "ConveyorLeg", color = C.Rust, mat = M.Metal }
		)
	end
	for i, h in ex.hoppers do
		local hcf = o * CFrame.new(h[1], 0, h[2])
		B.part(zone, Vector3.new(14, 8, 14), hcf * CFrame.new(0, 10, 0), {
			name = "Hopper" .. i,
			color = C.Rust,
			mat = M.Metal,
		})
		for lx = -1, 1, 2 do
			for lz = -1, 1, 2 do
				B.part(
					zone,
					Vector3.new(1, 6, 1),
					hcf * CFrame.new(lx * 6, 3, lz * 6),
					{ name = "HopperLeg", color = C.DarkSteel, mat = M.Metal }
				)
			end
		end
	end

	-- floodlight masts (the pit fight happens at night too)
	for _, f in ex.floodlights do
		Kits.floodlightPost(zone, o * CFrame.new(f[1], 0, f[2]))
	end
	return zone
end

return ZoneI
