--!strict
-- Phase E50: wrecked places (Config/Ruins). House = an enterable building with a "blast corner": walls step down to
-- stumps toward it, the upper floor and the roof are missing over it, and what fell lies under it. The rest of the
-- house still stands, with stairs, furniture, a lamp and loot. Seeded, so every server builds the same ruin.
-- Site = houses + meshes (ArtLibrary/Props) + kit pieces + graves / standing stones / craters / fires.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Logic = require(ReplicatedStorage.Shared.Logic.Ruins)
local B = require(script.Parent.Build)
local Kits = require(script.Parent.Kits)
local Interiors = require(script.Parent.Interiors)
local PropArt = require(script.Parent.PropArt)

local R = {}

local FLOOR_T = 0.6

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function yaw(deg: number): CFrame
	return CFrame.Angles(0, math.rad(deg), 0)
end

local function marker(parent: Instance, cf: CFrame, tag: string, zone: string, rich: boolean?)
	local p = B.part(
		parent,
		Vector3.one,
		cf,
		{ name = tag, canCollide = false, canQuery = false, transparency = 1, tag = tag }
	)
	p:SetAttribute("Zone", zone)
	if rich then
		p:SetAttribute("Rich", true)
	end
end

-- the mesh `key` with its simple colliders; false when the library has no such mesh
local function art(parent: Instance, key: string, base: CFrame, len: number): boolean
	local size = PropArt.size(key, len)
	if not size then
		return false
	end
	local m = B.model(parent, key)
	local mesh = PropArt.add(m, key, base, len) :: MeshPart
	mesh.CastShadow = true
	for _, b in Config.get("Ruins").solid[key] or { { 0, 0, 0, 0.8, 0.8, 0.8 } } do
		local s = Vector3.new(b[4], b[5], b[6]) * size
		B.part(
			m,
			s,
			base * CFrame.new(b[1] * size.X, b[2] * size.Y + s.Y / 2, b[3] * size.Z),
			{ name = "Solid", transparency = 1 }
		).CastShadow =
			false
	end
	B.finish(m, mesh, { "Prop" })
	return true
end
R.art = art

local function fire(parent: Instance, at: CFrame)
	local base = B.part(
		parent,
		Vector3.new(2.6, 0.5, 2.6),
		at * CFrame.new(0, 0.2, 0),
		{ name = "Embers", color = Color3.fromRGB(44, 34, 30), mat = Enum.Material.Slate, canCollide = false }
	)
	local f = Instance.new("Fire")
	f.Size, f.Heat = 5, 7
	f.Parent = base
	local smoke = Instance.new("Smoke")
	smoke.Size, smoke.RiseVelocity, smoke.Opacity, smoke.Color = 3, 6, 0.18, Color3.fromRGB(40, 38, 36)
	smoke.Parent = base
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 150, 70)
	glow.Range, glow.Brightness = 24, 1.6
	glow.Parent = base
end

------------------------------------------------------------------------------------------------- house
function R.house(parent: Instance, cf: CFrame, h: any, theme: any, zone: string, seed: number): Model
	local cfg = Config.get("Ruins").house
	local rng = Random.new(seed)
	local w, d, floors, fh = h.w, h.d, h.floors, cfg.storey
	local H = floors * fh
	local color = rgb(theme.walls[rng:NextInteger(1, #theme.walls)])
	local mat = (Enum.Material :: any)[theme.mat]
	local wood, trim = rgb(theme.floor), color:Lerp(Color3.new(0, 0, 0), 0.35)
	local m = B.model(parent, "Ruin", "BLD_RUIN")
	-- the blast corner is one of the two away from the stairs (which climb along the right wall)
	local blast = Vector2.new(-w / 2, if rng:NextNumber() < 0.5 then -d / 2 else d / 2)
	local slab = B.part(
		m,
		Vector3.new(w, FLOOR_T, d),
		cf * CFrame.new(0, FLOOR_T / 2, 0),
		{ name = "Floor", color = wood, mat = Enum.Material.WoodPlanks }
	)
	local function wall(size: Vector3, at: CFrame, c: Color3?)
		B.part(m, size, at, { name = "Wall", color = c or color, mat = mat })
	end
	-- walls: columns along each side; whole neighbours of the same height are merged into one part
	local T = cfg.thick
	for i, side in
		{
			{ CFrame.new(0, 0, d / 2 - T / 2), w },
			{ CFrame.new(0, 0, -d / 2 + T / 2) * yaw(180), w },
			{ CFrame.new(-w / 2 + T / 2, 0, 0) * yaw(-90), d - 2 * T },
			{ CFrame.new(w / 2 - T / 2, 0, 0) * yaw(90), d - 2 * T },
		} :: { { any } }
	do
		local off, len = side[1] :: CFrame, side[2] :: number
		local base = cf * off * CFrame.new(0, FLOOR_T, 0)
		local runX, runW, runH = 0, 0, 0
		local function flush()
			if runW > 0 then
				wall(Vector3.new(runW, runH, T), base * CFrame.new(runX + runW / 2, runH / 2, 0))
				runW = 0
			end
		end
		for _, c in Logic.columns(cfg, len, i == 1) do
			local at = off * CFrame.new(c.x, 0, 0)
			local top = Logic.wallTop(
				H,
				h.hurt,
				(Vector2.new(at.X, at.Z) - blast).Magnitude,
				w,
				d,
				cfg.minWall,
				rng:NextNumber()
			)
			if c.kind == "wall" then
				if runW > 0 and runH == top then
					runW += c.w
				else
					flush()
					runX, runW, runH = c.x - c.w / 2, c.w, top
				end
				continue
			end
			flush()
			for _, seg in Logic.openingSegments(cfg, c.kind, top, floors) do
				wall(
					Vector3.new(c.w, seg[2] - seg[1], T),
					base * CFrame.new(c.x, (seg[1] + seg[2]) / 2, 0),
					if c.kind == "door" and seg[1] > 1 then trim else nil
				)
			end
			if c.kind == "window" and top > cfg.window.top and rng:NextNumber() < cfg.boards then
				for _, y in { 4.4, 6.4 } do
					B.part(
						m,
						Vector3.new(c.w + 1, 0.7, 0.2),
						base
							* CFrame.new(c.x, y, T / 2 + 0.1)
							* CFrame.Angles(0, 0, rng:NextNumber(-0.16, 0.16)),
						{ name = "Board", color = wood, mat = Enum.Material.Wood, canCollide = false }
					)
				end
			end
		end
		flush()
	end
	-- upper floor (open over the stairs and the blast corner), stairs along the right wall
	local st = cfg.stairs
	local inner = w - 2 * T
	local cut = math.sign(blast.Y)
	for f = 1, floors - 1 do
		local y = f * fh + FLOOR_T / 2
		local main = inner - st.w
		local hole = math.clamp(h.hurt, 0, 1) * main * 0.75
		local half = (d - 2 * T) / 2
		local function plate(x0: number, x1: number, z0: number, z1: number)
			if x1 - x0 > 0.5 and z1 - z0 > 0.5 then
				B.part(
					m,
					Vector3.new(x1 - x0, FLOOR_T, z1 - z0),
					cf * CFrame.new((x0 + x1) / 2, y, (z0 + z1) / 2),
					{ name = "Upper", color = wood, mat = Enum.Material.WoodPlanks }
				)
			end
		end
		local x0, x1 = -inner / 2, -inner / 2 + main
		if cut > 0 then
			plate(x0, x1, -half, 0)
			plate(x0 + hole, x1, 0, half)
		else
			plate(x0, x1, 0, half)
			plate(x0 + hole, x1, -half, 0)
		end
		-- landing at the top of the stairs (they rise from the front to the back wall)
		local run = math.min(st.run, d - 2 * T - 3)
		plate(x1, inner / 2, -half, -half + (d - 2 * T - run) - 2.4)
		local n = 9
		for k = 1, n do -- real steps on a ramp nobody trips over
			B.part(
				m,
				Vector3.new(st.w - 0.4, 0.4, run / n + 0.3),
				cf
					* CFrame.new(
						x1 + st.w / 2,
						(f - 1) * fh + FLOOR_T + k * (fh / n) - 0.2,
						half - 2.4 - (k - 0.5) * (run / n)
					),
				{ name = "Step", color = trim, mat = Enum.Material.Wood, canCollide = false }
			)
		end
		B.wedge(
			m,
			Vector3.new(st.w - 0.4, fh, run),
			cf * CFrame.new(x1 + st.w / 2, (f - 1) * fh + FLOOR_T + fh / 2, half - 2.4 - run / 2) * yaw(180),
			{ name = "Ramp", color = trim, mat = Enum.Material.Wood }
		).Transparency =
			1
	end
	-- roof: whole on the far side, bare rafters over the blast
	local rise, roofC = math.min(d, 18) * 0.34, rgb(theme.roof)
	local keep = w * (1 - math.clamp(h.hurt, 0, 0.85))
	local y0 = H + FLOOR_T
	for _, s in { 1, -1 } do
		local slope = math.atan2(rise, d / 2 + 0.8)
		B.part(
			m,
			Vector3.new(keep + 1, 0.5, (d / 2 + 0.8) / math.cos(slope)),
			cf
				* CFrame.new(w / 2 - keep / 2, y0 + rise / 2, s * (d / 4 + 0.4))
				* CFrame.Angles(s * slope, 0, 0),
			{ name = "Roof", color = roofC, mat = Enum.Material.WoodPlanks }
		)
	end
	if h.hurt > 0 then
		for k = 1, math.floor((w - keep) / 4.5) do
			local x = w / 2 - keep - k * 4.2
			if rng:NextNumber() < 0.75 then
				local s = -cut
				local slope = math.atan2(rise, d / 2)
				B.part(
					m,
					Vector3.new(0.5, 0.6, d / 2 / math.cos(slope)),
					cf * CFrame.new(x, y0 + rise / 2, s * d / 4) * CFrame.Angles(s * slope, 0, 0),
					{ name = "Rafter", color = trim, mat = Enum.Material.Wood, canCollide = false }
				)
			end
		end
	end
	-- gable end of the standing side
	for _, s in { 1, -1 } do
		B.wedge(
			m,
			Vector3.new(T, rise, d / 2),
			cf * CFrame.new(w / 2 - T / 2, y0 + rise / 2, s * d / 4) * yaw(if s > 0 then 180 else 0),
			{ name = "Gable", color = color, mat = mat }
		)
	end
	-- what came down: leaning slabs and a heap in the blast corner
	if h.hurt > 0.15 then
		local c = cf * CFrame.new(blast.X * 0.62, FLOOR_T, blast.Y * 0.6)
		for k = 1, 2 + math.floor(h.hurt * 3) do
			local s = Vector3.new(rng:NextNumber(4, 7), 0.6, rng:NextNumber(4, 8))
			B.part(
				m,
				s,
				c
					* CFrame.new(rng:NextNumber(-3, 3), rng:NextNumber(0.3, 1.8), rng:NextNumber(-3, 3))
					* CFrame.Angles(
						rng:NextNumber(-0.5, 0.5),
						rng:NextNumber(0, 6.28),
						rng:NextNumber(-0.45, 0.45)
					),
				{
					name = "Fallen",
					color = if k % 2 == 0 then roofC else color,
					mat = if k % 2 == 0 then Enum.Material.WoodPlanks else mat,
				}
			)
		end
		art(m, "Debris", cf * CFrame.new(blast.X * 1.05, 0, blast.Y * 1.05) * yaw(seed * 37), 11)
	end
	-- furniture along the standing side, a lamp somebody left on, loot (the better one upstairs)
	local set = Config.get("Ruins").sets[h.set]
	for f = 0, floors - 1 do
		local y = f * fh + FLOOR_T
		for k, piece in set[f + 1] or set[1] do
			local at = Logic.furniture(k, w, d, T, cut, f, st.w)
			if at then
				Interiors.build(m, piece, cf * CFrame.new(at.x, y, at.z) * yaw(at.yaw))
			end
		end
	end
	local lampAt = cf * CFrame.new(w * 0.12, (floors - 1) * fh + fh - 1.2, -cut * d * 0.22)
	local bulb = B.part(m, Vector3.new(0.7, 0.9, 0.7), lampAt, {
		name = "Lantern",
		color = rgb(Config.get("Ruins").light.color),
		mat = Enum.Material.Neon,
		canCollide = false,
	})
	local pl = Instance.new("PointLight")
	local lc = Config.get("Ruins").light
	pl.Color, pl.Range, pl.Brightness = rgb(lc.color), lc.range, lc.brightness
	pl.Parent = bulb
	marker(m, cf * CFrame.new(w * 0.05, FLOOR_T + 0.5, -cut * d * 0.28), "LootSpawn", zone)
	if floors > 1 then
		marker(m, cf * CFrame.new(w * 0.02, fh + FLOOR_T + 0.5, -cut * d * 0.3), "LootSpawn", zone, true)
	end
	m:SetAttribute("Floors", floors)
	return B.finish(m, slab, { "Building" })
end

------------------------------------------------------------------------------------------------- small pieces
local function grave(parent: Instance, cf: CFrame, rng: Random)
	local stone = Color3.fromRGB(112, 114, 110)
	local lean = CFrame.Angles(rng:NextNumber(-0.16, 0.16), 0, rng:NextNumber(-0.2, 0.2))
	B.part(
		parent,
		Vector3.new(1.9, 2.8, 0.45),
		cf * CFrame.new(0, 1.2, 0) * lean,
		{ name = "Grave", color = stone, mat = Enum.Material.Slate }
	)
	local open = rng:NextNumber() < 0.3
	B.part(
		parent,
		Vector3.new(2.3, if open then 0.12 else 0.6, 4.4),
		cf * CFrame.new(0, if open then 0.08 else 0.2, 2.8),
		{
			name = "Mound",
			color = if open then Color3.fromRGB(20, 16, 14) else Color3.fromRGB(74, 58, 44),
			mat = Enum.Material.Ground,
			canCollide = false,
		}
	)
	if open then -- dug from below: the earth lies beside it
		B.part(
			parent,
			Vector3.new(1.3, 0.8, 4),
			cf * CFrame.new(2, 0.3, 2.8) * CFrame.Angles(0, 0, 0.3),
			{ name = "Mound", color = Color3.fromRGB(74, 58, 44), mat = Enum.Material.Ground }
		)
	end
end

local function crater(parent: Instance, cf: CFrame, r: number, theme: any, rng: Random)
	local burnt = Color3.fromRGB(34, 30, 28)
	B.cylinder(parent, r / 2, 0.14, cf * CFrame.new(0, 0.1, 0), {
		name = "Scorch",
		color = burnt,
		mat = Enum.Material.Ground,
		canCollide = false,
	})
	local n = math.floor(r / 2.4)
	for k = 1, n do -- thrown earth around the rim, with gaps
		if rng:NextNumber() < 0.78 then
			local a = k / n * math.pi * 2
			local s = rng:NextNumber(0.7, 1.3)
			B.part(
				parent,
				Vector3.new(4.4 * s, 1.5 * s, 2.6 * s),
				cf
					* CFrame.Angles(0, a, 0)
					* CFrame.new(0, 0.15, r / 2)
					* CFrame.Angles(rng:NextNumber(0.3, 0.6), rng:NextNumber(-0.4, 0.4), 0),
				{ name = "Rim", color = rgb(theme.path):Lerp(burnt, 0.45), mat = Enum.Material.Ground }
			)
		end
	end
end

-- Builds one site at `origin` (ground centre). Returns its folder.
function R.site(parent: Instance, origin: CFrame, site: any): Folder
	local cfg = Config.get("Ruins")
	local kind, theme = cfg.kinds[site.kind], cfg.themes[site.zone]
	local seed = Logic.seed(site)
	local rng = Random.new(seed)
	local f = Instance.new("Folder")
	f.Name = site.id
	f.Parent = parent
	local function at(x: number, z: number, deg: number?): CFrame
		return origin * CFrame.new(x, 0, z) * yaw(deg or 0)
	end
	for i, p in kind.path or {} do
		B.part(
			f,
			Vector3.new(p[3], 0.16, p[4]),
			at(p[1], p[2], p[5]) * CFrame.new(0, 0.05 + i * 0.03, 0),
			{ name = "Path", color = rgb(theme.path), mat = Enum.Material.Ground, canCollide = false }
		)
	end
	for _, c in kind.craters or {} do
		crater(f, at(c[1], c[2]), c[3], theme, rng)
	end
	for i, h in kind.houses do
		R.house(f, at(h.x, h.z, h.yaw), h, theme, site.zone, seed + i * 17)
	end
	for _, a in kind.art do
		art(f, a.key, at(a.x, a.z, a.yaw), a.len)
	end
	for _, k in kind.kits do
		(Kits :: any)[k.kit](f, at(k.x, k.z, k.yaw), k.arg)
	end
	for _, p in kind.fires do
		fire(f, at(p[1], p[2]))
	end
	local g = kind.graves
	if g then
		for r = 0, g.rows - 1 do
			for c = 0, g.cols - 1 do
				if rng:NextNumber() < 0.86 then
					grave(
						f,
						at(g.x + (c - g.cols / 2) * g.dx - 12, g.z + r * g.dz - 4, rng:NextNumber(-6, 6)),
						rng
					)
				end
			end
		end
	end
	local s = kind.stones
	if s then
		for k = 1, s.n do
			local hgt = rng:NextNumber(5, 9)
			B.part(
				f,
				Vector3.new(2.6, hgt, 1.5),
				at(0, 0, k / s.n * 360)
					* CFrame.new(0, hgt / 2 - 0.6, s.r)
					* CFrame.Angles(rng:NextNumber(-0.16, 0.16), 0, rng:NextNumber(-0.12, 0.12)),
				{ name = "Stone", color = Color3.fromRGB(70, 70, 74), mat = Enum.Material.Slate }
			)
		end
	end
	local cd = kind.candles
	if cd then
		for k = 1, cd.n do
			local c = at(0, 0, k / cd.n * 360) * CFrame.new(0, 0, cd.r + rng:NextNumber(-0.5, 0.5))
			local hgt = rng:NextNumber(0.6, 1.5)
			B.part(
				f,
				Vector3.new(0.4, hgt, 0.4),
				c * CFrame.new(0, hgt / 2, 0),
				{ name = "Candle", color = Color3.fromRGB(206, 190, 160), canCollide = false }
			)
			local flame = B.part(f, Vector3.new(0.2, 0.36, 0.2), c * CFrame.new(0, hgt + 0.18, 0), {
				name = "Flame",
				color = Color3.fromRGB(255, 120, 50),
				mat = Enum.Material.Neon,
				canCollide = false,
			})
			if k % 4 == 0 then
				local pl = Instance.new("PointLight")
				pl.Color, pl.Range, pl.Brightness = Color3.fromRGB(255, 80, 40), 14, 1.2
				pl.Parent = flame
			end
		end
	end
	local cr = kind.crystals
	if cr then
		local glow = Color3.fromRGB(110, 255, 190)
		for k = 1, cr.n do
			local hgt = rng:NextNumber(2.5, 7)
			local p = B.part(
				f,
				Vector3.new(hgt * 0.24, hgt, hgt * 0.24),
				at(0, 0, rng:NextNumber(0, 360))
					* CFrame.new(0, hgt * 0.36, rng:NextNumber(cr.r0, cr.r1))
					* CFrame.Angles(rng:NextNumber(-0.4, 0.4), 0, rng:NextNumber(-0.4, 0.4)),
				{ name = "Crystal", color = glow, mat = Enum.Material.Neon, transparency = 0.15 }
			)
			if k % 3 == 0 then
				local pl = Instance.new("PointLight")
				pl.Color, pl.Range, pl.Brightness = glow, 18, 1.2
				pl.Parent = p
			end
		end
	end
	for _ = 1, theme.trees do
		local a = rng:NextNumber(0, 360)
		art(
			f,
			if rng:NextNumber() < 0.5 then "DeadOak" else "DeadBirch",
			at(0, 0, a) * CFrame.new(0, 0, cfg.radius - 1),
			rng:NextNumber(8, 13)
		)
	end
	return f
end

return R
