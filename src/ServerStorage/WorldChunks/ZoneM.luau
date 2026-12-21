--!strict
-- Phase E26: World 12, Hollow Creek (Abandoned Village, far north-west). A farm village gone quiet: a windmill, wheat
-- fields with scarecrows, pumpkin patches, a stone well, haystacks, split-rail fences and a steeple on the Chapel.
-- Buildings, outpost, scatter and markers come from Config.ZoneLayouts.M (LayoutBuilder). The Great Barn's
-- "ReaperBarn" interact starts the Hollow Reaper; the Chapel's "ChapelBell" rings the village bell.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MF = ServerStorage.ModelFactory
local Palette = require(MF.Palette)
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(script.Parent.LayoutBuilder)

local ZoneM = {}

local STRAW = Color3.fromRGB(206, 178, 96)
local DRY = Color3.fromRGB(150, 128, 70)
local PUMPKIN = Color3.fromRGB(214, 110, 30)
local CLOTH = Color3.fromRGB(96, 70, 52)

local function building(name: string): any
	for _, b in Config.get("ZoneLayouts").M.buildings do
		if b.name == name then
			return b
		end
	end
	return nil
end

function ZoneM.build(parent: Instance, origin: Vector3)
	local zone = Layout.build(parent, origin, "M")
	local ex = Config.get("ZoneLayouts").M.extras
	local size = Config.get("Zones").M.size
	local C, M = Palette.Color, Palette.Mat
	local o = CFrame.new(origin)
	local f = Instance.new("Folder")
	f.Name = "Village"
	f.Parent = zone
	local wood = { color = C.Wood, mat = M.Wood }

	-- windmill: a tapering wooden tower, a cap and four sail arms with slatted sails (still: no wind left)
	local wm = ex.windmill
	local tiers = 5
	for i = 0, tiers - 1 do
		local u = i / tiers
		local w = 14 * (1 - u * 0.45)
		local h = wm.height / tiers
		B.part(
			f,
			Vector3.new(w, h + 0.1, w),
			o * CFrame.new(wm.x, h * (i + 0.5), wm.z),
			{ name = "Windmill", color = C.CivCream:Lerp(C.Wood, u * 0.5), mat = M.Wood }
		)
	end
	local hub = o * CFrame.new(wm.x, wm.height + 2, wm.z - 5)
	B.part(
		f,
		Vector3.new(9, 5, 9),
		o * CFrame.new(wm.x, wm.height + 2.5, wm.z),
		{ name = "WindmillCap", color = C.Rust, mat = M.Wood }
	)
	for k = 0, 3 do
		local arm = hub * CFrame.Angles(0, 0, math.rad(k * 90 + 20))
		B.part(f, Vector3.new(1, wm.blade, 0.6), arm * CFrame.new(0, wm.blade / 2, 0), wood)
		B.part(
			f,
			Vector3.new(3.4, wm.blade * 0.7, 0.2),
			arm * CFrame.new(2, wm.blade * 0.6, 0),
			{ name = "Sail", color = C.CivCream, mat = M.Fabric, canCollide = false }
		)
	end

	-- wheat fields: rows of tall stalk strips, a scarecrow in the middle of each
	for _, fl in ex.fields do
		local x, z, w, d = fl[1], fl[2], fl[3], fl[4]
		B.part(
			f,
			Vector3.new(w, 0.3, d),
			o * CFrame.new(x, 0.1, z),
			{ name = "Field", color = C.Dirt, mat = M.Gravel }
		)
		for r = 1, ex.fieldRows do
			local rz = z - d / 2 + (r - 0.5) * d / ex.fieldRows
			B.part(
				f,
				Vector3.new(w - 4, 4.2, 1.6),
				o * CFrame.new(x, 2.1, rz),
				{ name = "Wheat", color = STRAW:Lerp(DRY, (r % 3) / 3), mat = M.Grass, canCollide = false }
			)
		end
		-- scarecrow: a post, a crossbar with sleeves, a sack head and a hat
		local sc = o * CFrame.new(x + 3, 0, z + 2)
		B.part(f, Vector3.new(0.5, 7, 0.5), sc * CFrame.new(0, 3.5, 0), wood)
		B.part(f, Vector3.new(5, 0.4, 0.4), sc * CFrame.new(0, 5.4, 0), wood)
		B.part(
			f,
			Vector3.new(2.2, 2.6, 1.2),
			sc * CFrame.new(0, 4.9, 0),
			{ name = "ScarecrowCoat", color = CLOTH, mat = M.Fabric }
		)
		B.ball(f, Vector3.new(1.7, 1.9, 1.7), sc * CFrame.new(0, 7, 0), { color = STRAW, mat = M.Fabric })
		B.cylinder(f, 1.5, 0.3, sc * CFrame.new(0, 7.9, 0), { color = C.Black, mat = M.Fabric })
		B.cylinder(f, 0.8, 0.9, sc * CFrame.new(0, 8.4, 0), { color = C.Black, mat = M.Fabric })
	end

	-- pumpkin patches
	local rng = Random.new(1212)
	for _, p in ex.pumpkins do
		for _ = 1, p[3] do
			local d = rng:NextNumber(1.6, 2.8)
			B.ball(
				f,
				Vector3.new(d, d * 0.75, d),
				o * CFrame.new(p[1] + rng:NextNumber(-9, 9), d * 0.35, p[2] + rng:NextNumber(-7, 7)),
				{ name = "Pumpkin", color = PUMPKIN:Lerp(C.Rust, rng:NextNumber(0, 0.3)), mat = M.Plastic }
			)
		end
	end

	-- stone well with a little roof
	local wl = o * CFrame.new(ex.well[1], 0, ex.well[2])
	B.cylinder(f, 3, 3, wl * CFrame.new(0, 1.5, 0), { name = "Well", color = C.Concrete, mat = M.Rock })
	B.cylinder(f, 2.3, 0.3, wl * CFrame.new(0, 2.9, 0), { color = C.Black, mat = M.Rock, canCollide = false })
	for sx = -1, 1, 2 do
		B.part(f, Vector3.new(0.5, 5, 0.5), wl * CFrame.new(sx * 2.6, 4.5, 0), wood)
	end
	B.wedge(f, Vector3.new(7, 1.6, 3), wl * CFrame.new(0, 7.6, 1.5), { color = C.Rust, mat = M.Wood })
	B.wedge(
		f,
		Vector3.new(7, 1.6, 3),
		wl * CFrame.new(0, 7.6, -1.5) * CFrame.Angles(0, math.pi, 0),
		{ color = C.Rust, mat = M.Wood }
	)

	-- the Chapel's steeple: a square tower on the roof with a spire
	local ch = building("Chapel")
	if ch then
		local roof = ch.floors * 12
		local base = o * CFrame.new(ch.pos[1], roof, ch.pos[2] - ch.d / 2 + 6)
		local sh = ex.steeple.height
		B.part(
			f,
			Vector3.new(7, sh * 0.55, 7),
			base * CFrame.new(0, sh * 0.275, 0),
			{ color = C.White, mat = M.Wood }
		)
		B.part(
			f,
			Vector3.new(5.6, 4, 5.6),
			base * CFrame.new(0, sh * 0.55 + 2, 0),
			{ name = "Belfry", color = C.Black, mat = M.Wood, canCollide = false }
		)
		for k = 0, 3 do
			B.wedge(
				f,
				Vector3.new(6.4, sh * 0.45, 3.2),
				base
					* CFrame.new(0, sh * 0.55 + 4 + sh * 0.225, 0)
					* CFrame.Angles(0, k * math.pi / 2, 0)
					* CFrame.new(0, 0, 1.6),
				{ color = C.DarkSteel, mat = M.Metal }
			)
		end
	end

	-- haystacks and split-rail fences
	local placed, tries = 0, 0
	while placed < ex.haystacks and tries < ex.haystacks * 10 do
		tries += 1
		local x, z =
			rng:NextNumber(-size[1] / 2 + 30, size[1] / 2 - 30),
			rng:NextNumber(-size[2] / 2 + 30, size[2] / 2 - 30)
		if math.abs(x) > 50 and math.abs(z - 40) > 40 then
			placed += 1
			B.cylinder(
				f,
				3,
				3.6,
				o * CFrame.new(x, 2.2, z) * CFrame.Angles(math.rad(90), 0, 0),
				{ name = "Haystack", color = STRAW, mat = M.Grass }
			)
		end
	end
	for _, fe in ex.fences do
		local a, b = Vector3.new(fe[1], 0, fe[2]), Vector3.new(fe[3], 0, fe[4])
		local len = (b - a).Magnitude
		local mid = (a + b) / 2
		local cf = o * CFrame.lookAt(mid, b)
		for k = 0, math.floor(len / 10) do
			B.part(f, Vector3.new(0.5, 3.6, 0.5), cf * CFrame.new(0, 1.8, -len / 2 + k * 10), wood)
		end
		for _, y in { 1.4, 2.8 } do
			B.part(f, Vector3.new(0.3, 0.4, len), cf * CFrame.new(0, y, 0), wood)
		end
	end

	-- a crooked sign by the road in
	Kits.sign(f, o * CFrame.new(-22, 0, -size[2] / 2 + 30), "poi.creeksign")
	return zone
end

return ZoneM
