--!strict
-- Procedural ground vehicles. Physics root = invisible "Chassis" box (collision group Vehicle); every visual part is
-- massless, non-colliding and welded. Turret: Motor6D "TurretYaw" (Chassis->Ring), "GunPitch" (Ring->Mantlet).
-- Wheels/road wheels: Motor6D "Wheel*" so clients can spin them. Seats: Seat instances with Role attribute.
-- Budget: < 400 parts per vehicle (Titan ≈ 95).
local Palette = require(script.Parent.Palette)
local B = require(script.Parent.Build)
local Art = require(script.Parent.VehicleArt)
local C, M = Palette.Color, Palette.Mat

local V = {}

type Ctx = { m: Model, chassis: Part, body: Color3 }

local function vis(
	ctx: Ctx,
	size: Vector3,
	rel: CFrame,
	color: Color3?,
	mat: Enum.Material?,
	name: string?,
	attach: BasePart?
): Part
	local p = B.part(ctx.m, size, ctx.chassis.CFrame * rel, {
		name = name or "Panel",
		color = color or ctx.body,
		mat = mat or M.Metal,
		canCollide = false,
		anchored = false,
	})
	p.Massless = true
	if not color then
		p:SetAttribute("Paint", true) -- body-coloured panel: repainted by V.paint (Phase E5 paint jobs)
	end
	B.weld(attach or ctx.chassis, p)
	return p
end

-- rear lamps (Phase E5): dim red when off; VehicleVisualController lights them with the headlights and on braking
local function taillights(ctx: Ctx, z: number, y: number, x: number, size: Vector3?)
	for _, sx in { -x, x } do
		local t = vis(
			ctx,
			size or Vector3.new(0.9, 0.5, 0.15),
			CFrame.new(sx, y, z),
			Color3.fromRGB(90, 18, 18),
			M.Plastic,
			"Taillight"
		)
		t:SetAttribute("Paint", nil)
	end
end

-- invisible low-friction skids under the axles so a parked civilian car rests on its wheels instead of sinking to the
-- chassis box; they sit 0.3 studs above the driving ride height so they never touch the road while driving
local function skids(ctx: Ctx, cfg: any, groundY: number)
	local sx, sz = cfg.size[1], cfg.size[3]
	local top = -cfg.size[2] * 0.25
	local h = top - (groundY + 0.3)
	for _, z in { -sz * 0.32, sz * 0.32 } do
		local p = B.part(
			ctx.m,
			Vector3.new(sx * 0.8, h, 1),
			ctx.chassis.CFrame * CFrame.new(0, top - h / 2, z),
			{ name = "RestSkid", transparency = 1, canCollide = true, anchored = false }
		)
		p.Massless = true
		p.CollisionGroup = "Vehicle"
		p.CustomPhysicalProperties = PhysicalProperties.new(0.1, 0, 0, 100, 1)
		B.weld(ctx.chassis, p)
	end
end

-- slanted glass pane between two points (y, z) in the chassis' side profile, spanning `width`
local function pane(ctx: Ctx, width: number, y1: number, z1: number, y2: number, z2: number, name: string)
	local len = math.sqrt((y2 - y1) ^ 2 + (z2 - z1) ^ 2)
	local ang = math.atan2(z2 - z1, y2 - y1)
	local g = vis(
		ctx,
		Vector3.new(width, len, 0.15),
		CFrame.new(0, (y1 + y2) / 2, (z1 + z2) / 2) * CFrame.Angles(ang, 0, 0),
		C.Black,
		M.Glass,
		name
	)
	g.Transparency = 0.35
	return g
end

local function motor(name: string, p0: BasePart, p1: BasePart): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0, m.Part1 = p0, p1
	m.C0 = p0.CFrame:ToObjectSpace(p1.CFrame)
	m.Parent = p0
	return m
end

local function wheel(ctx: Ctx, i: number, rel: CFrame, radius: number, width: number)
	local w = B.part(ctx.m, Vector3.new(width, radius * 2, radius * 2), ctx.chassis.CFrame * rel, {
		name = "Wheel" .. i,
		color = C.Black,
		mat = M.Fabric,
		shape = Enum.PartType.Cylinder,
		canCollide = false,
		anchored = false,
	})
	w.Massless = true
	motor("Wheel" .. i, ctx.chassis, w)
	local hub = B.part(ctx.m, Vector3.new(width + 0.1, radius, radius), w.CFrame, {
		name = "Hub",
		color = C.DarkSteel,
		mat = M.Metal,
		shape = Enum.PartType.Cylinder,
		canCollide = false,
		anchored = false,
	})
	hub.Massless = true
	B.weld(w, hub)
end

-- wheel placed so its bottom touches the road at driving ride height (suspension rest = size.y/4 + ride below centre)
local function roadWheel(ctx: Ctx, cfg: any, i: number, x: number, z: number, r: number, width: number)
	local groundY = -(cfg.size[2] * 0.25 + cfg.ride)
	wheel(ctx, i, CFrame.new(x, groundY + r, z), r, width)
end

local function seats(ctx: Ctx, cfg: any)
	for i, s in cfg.seats do
		local o = s.offset
		local seat = Instance.new("Seat")
		seat.Name = s.role .. i
		seat.Size = Vector3.new(2, 0.4, 2)
		seat.Transparency, seat.CanCollide, seat.Massless, seat.Anchored = 1, false, true, false
		seat.CFrame = ctx.chassis.CFrame * CFrame.new(o[1], o[2] - 1.8, o[3])
		seat:SetAttribute("Role", s.role)
		seat:SetAttribute("SeatIndex", i)
		seat.Parent = ctx.m
		B.weld(ctx.chassis, seat)
	end
end

local function lights(ctx: Ctx, z: number, y: number, x: number)
	for _, sx in { -x, x } do
		local l = vis(ctx, Vector3.new(0.9, 0.6, 0.2), CFrame.new(sx, y, z), C.White, M.Neon, "Headlight")
		local s = Instance.new("SpotLight")
		s.Name, s.Range, s.Angle, s.Brightness, s.Face, s.Enabled =
			"Beam", 60, 50, 3, Enum.NormalId.Front, false
		s.Parent = l
	end
end

-- Turret: ring on the chassis, mantlet + barrel on the ring. Returns ring, mantlet.
local function turret(
	ctx: Ctx,
	cfg: any,
	ringSize: Vector3,
	barrelLen: number,
	barrelR: number,
	y: number,
	z: number,
	x: number?
): (Part, Part)
	local ring = B.part(
		ctx.m,
		ringSize,
		ctx.chassis.CFrame * CFrame.new(x or 0, y, z),
		{ name = "TurretRing", color = ctx.body, mat = M.Metal, canCollide = false, anchored = false }
	)
	ring.Massless = true
	motor("TurretYaw", ctx.chassis, ring)
	local mant = B.part(
		ctx.m,
		Vector3.new(ringSize.X * 0.45, ringSize.Y * 0.7, 1.4),
		ring.CFrame * CFrame.new(0, 0, -ringSize.Z / 2 - 0.4),
		{ name = "Mantlet", color = ctx.body, mat = M.Metal, canCollide = false, anchored = false }
	)
	mant.Massless = true
	motor("GunPitch", ring, mant)
	local barrel = B.part(
		ctx.m,
		Vector3.new(barrelLen, barrelR * 2, barrelR * 2),
		mant.CFrame * CFrame.new(0, 0, -barrelLen / 2) * CFrame.Angles(0, math.rad(90), 0),
		{
			name = "Barrel",
			color = C.DarkSteel,
			mat = M.Metal,
			shape = Enum.PartType.Cylinder,
			canCollide = false,
			anchored = false,
		}
	)
	barrel.Massless = true
	B.weld(mant, barrel)
	local muzzle = B.attachment(mant, "Muzzle", Vector3.new(0, 0, -barrelLen - 0.2))
	muzzle.Name = "Muzzle"
	return ring, mant
end

local function wheeledBody(ctx: Ctx, cfg: any)
	local sx, sy, sz = cfg.size[1], cfg.size[2], cfg.size[3]
	-- hull, hood, cabin, glass, bumpers, armor skirts
	vis(ctx, Vector3.new(sx, sy * 0.45, sz), CFrame.new(0, 0, 0), nil, nil, "Hull")
	vis(
		ctx,
		Vector3.new(sx * 0.95, sy * 0.25, sz * 0.3),
		CFrame.new(0, sy * 0.32, -sz * 0.33),
		nil,
		nil,
		"Hood"
	)
	vis(
		ctx,
		Vector3.new(sx * 0.92, sy * 0.45, sz * 0.38),
		CFrame.new(0, sy * 0.45, -sz * 0.02),
		nil,
		nil,
		"Cabin"
	)
	vis(
		ctx,
		Vector3.new(sx * 0.8, sy * 0.28, 0.2),
		CFrame.new(0, sy * 0.5, -sz * 0.21),
		C.Black,
		M.Plastic,
		"Windshield"
	).Transparency =
		0.3
	vis(
		ctx,
		Vector3.new(sx + 0.4, 0.8, 0.8),
		CFrame.new(0, -sy * 0.1, -sz / 2 - 0.3),
		C.DarkSteel,
		nil,
		"BumperF"
	)
	vis(
		ctx,
		Vector3.new(sx + 0.4, 0.8, 0.8),
		CFrame.new(0, -sy * 0.1, sz / 2 + 0.3),
		C.DarkSteel,
		nil,
		"BumperR"
	)
	for _, side in { -1, 1 } do
		vis(
			ctx,
			Vector3.new(0.3, sy * 0.3, sz * 0.8),
			CFrame.new(side * (sx / 2 + 0.15), sy * 0.05, 0),
			C.DarkSteel,
			nil,
			"Skirt"
		)
		vis(
			ctx,
			Vector3.new(0.2, 0.9, 1.2),
			CFrame.new(side * (sx / 2 + 0.25), sy * 0.45, -sz * 0.18),
			C.Black,
			M.Plastic,
			"Mirror"
		)
		vis(
			ctx,
			Vector3.new(0.25, 0.25, sz * 0.5),
			CFrame.new(side * (sx / 2 - 0.4), sy * 0.68, sz * 0.1),
			C.DarkSteel,
			nil,
			"RoofRail"
		)
	end
	-- spare wheel, jerrycans, antenna
	vis(
		ctx,
		Vector3.new(0.8, 2.4, 2.4),
		CFrame.new(0, sy * 0.25, sz / 2 + 0.7) * CFrame.Angles(0, math.rad(90), 0),
		C.Black,
		M.Fabric,
		"Spare"
	).Shape =
		Enum.PartType.Cylinder
	vis(
		ctx,
		Vector3.new(0.8, 1.2, 1.6),
		CFrame.new(sx * 0.3, sy * 0.25, sz / 2 + 0.6),
		C.Olive,
		nil,
		"Jerrycan"
	)
	vis(ctx, Vector3.new(0.12, 5, 0.12), CFrame.new(-sx * 0.4, sy * 0.95, sz * 0.35), C.Black, nil, "Antenna")
	lights(ctx, -sz / 2 - 0.05, sy * 0.15, sx * 0.35)
	taillights(ctx, sz / 2 + 0.75, -sy * 0.05, sx * 0.4)
	local axles = cfg.price > 10000 and 4 or 2
	local r = math.clamp(sy * 0.34, 1.4, 2.4)
	local i = 0
	for a = 1, axles do
		local z = -sz * 0.36 + (a - 1) * (sz * 0.72 / (axles - 1))
		for _, side in { -1, 1 } do
			i += 1
			wheel(ctx, i, CFrame.new(side * (sx / 2 - 0.2), -sy * 0.25, z), r, 1.3)
		end
	end
end

-- civilian saloon (Phase E5): low body, glass greenhouse, four doors, 4 seats under the roof
local function sedanBody(ctx: Ctx, cfg: any)
	local sx, sz = cfg.size[1], cfg.size[3]
	local groundY = -(cfg.size[2] * 0.25 + cfg.ride)
	vis(ctx, Vector3.new(sx, 1.9, sz), CFrame.new(0, -1.45, 0), nil, nil, "Body")
	vis(ctx, Vector3.new(sx * 0.96, 0.4, sz * 0.3), CFrame.new(0, -0.3, -sz * 0.34), nil, nil, "Hood")
	vis(ctx, Vector3.new(sx * 0.96, 0.4, sz * 0.2), CFrame.new(0, -0.3, sz * 0.39), nil, nil, "TrunkLid")
	vis(ctx, Vector3.new(sx * 0.86, 0.25, 3.8), CFrame.new(0, 1.87, 0.85), nil, nil, "Roof")
	pane(ctx, sx * 0.84, -0.1, -2.3, 1.75, -1.0, "Windshield")
	pane(ctx, sx * 0.84, 1.75, 2.7, -0.1, 3.7, "RearWindow")
	for _, side in { -1, 1 } do
		local x = side * sx * 0.44
		vis(ctx, Vector3.new(0.1, 1.8, 3.7), CFrame.new(x, 0.83, 0.85), C.Black, M.Glass, "SideGlass").Transparency =
			0.4
		vis(ctx, Vector3.new(0.25, 1.85, 0.3), CFrame.new(side * sx * 0.43, 0.83, 0.9), nil, nil, "Pillar")
		-- door seams + handles, wheel arches, mirror
		for _, dz in { -1.6, 0.9, 3.2 } do
			vis(
				ctx,
				Vector3.new(0.05, 1.6, 0.08),
				CFrame.new(side * (sx / 2 + 0.02), -1.25, dz),
				C.Black,
				M.Plastic,
				"Seam"
			)
		end
		for _, dz in { -0.2, 2.2 } do
			vis(
				ctx,
				Vector3.new(0.1, 0.15, 0.5),
				CFrame.new(side * (sx / 2 + 0.05), -0.75, dz),
				C.DarkSteel,
				M.Metal,
				"Handle"
			)
		end
		for _, az in { -sz * 0.32, sz * 0.32 } do
			vis(
				ctx,
				Vector3.new(0.12, 0.6, 3),
				CFrame.new(side * (sx / 2 + 0.02), -1.65, az),
				C.Black,
				M.Plastic,
				"Arch"
			)
		end
		vis(
			ctx,
			Vector3.new(0.5, 0.35, 0.25),
			CFrame.new(side * (sx / 2 + 0.25), 0, -1.9),
			nil,
			nil,
			"Mirror"
		)
	end
	vis(
		ctx,
		Vector3.new(sx + 0.2, 0.55, 0.45),
		CFrame.new(0, -2.1, -sz / 2 - 0.1),
		C.DarkSteel,
		M.Plastic,
		"BumperF"
	)
	vis(
		ctx,
		Vector3.new(sx + 0.2, 0.55, 0.45),
		CFrame.new(0, -2.1, sz / 2 + 0.1),
		C.DarkSteel,
		M.Plastic,
		"BumperR"
	)
	vis(
		ctx,
		Vector3.new(sx * 0.45, 0.45, 0.1),
		CFrame.new(0, -1.2, -sz / 2 - 0.03),
		C.Black,
		M.Metal,
		"Grille"
	)
	vis(ctx, Vector3.new(1.6, 0.5, 0.06), CFrame.new(0, -1.55, sz / 2 + 0.04), C.White, M.Plastic, "Plate")
	lights(ctx, -sz / 2 - 0.04, -0.95, sx * 0.36)
	taillights(ctx, sz / 2 + 0.04, -0.85, sx * 0.38)
	local r = 1.2
	local i = 0
	for _, z in { -sz * 0.32, sz * 0.32 } do
		for _, side in { -1, 1 } do
			i += 1
			roadWheel(ctx, cfg, i, side * (sx / 2 - 0.35), z, r, 0.9)
		end
	end
	skids(ctx, cfg, groundY)
end

-- civilian pickup (Phase E5): two-seat cab, open bed with side walls, tailgate and roll bar; bed riders sit on the rails
local function pickupBody(ctx: Ctx, cfg: any)
	local sx, sz = cfg.size[1], cfg.size[3]
	local groundY = -(cfg.size[2] * 0.25 + cfg.ride)
	vis(ctx, Vector3.new(sx, 1.9, sz), CFrame.new(0, -2.0, 0), nil, nil, "Body")
	vis(ctx, Vector3.new(sx * 0.96, 0.6, sz * 0.27), CFrame.new(0, -0.75, -sz * 0.365), nil, nil, "Hood")
	vis(ctx, Vector3.new(sx * 0.9, 0.25, 3.2), CFrame.new(0, 1.5, -1.3), nil, nil, "Roof")
	pane(ctx, sx * 0.86, -0.45, -3.9, 1.4, -2.9, "Windshield")
	vis(ctx, Vector3.new(sx * 0.86, 1.85, 0.2), CFrame.new(0, 0.48, 0.3), C.Black, M.Glass, "BackGlass").Transparency =
		0.35
	for _, side in { -1, 1 } do
		vis(
			ctx,
			Vector3.new(0.1, 1.85, 3.2),
			CFrame.new(side * sx * 0.44, 0.48, -1.3),
			C.Black,
			M.Glass,
			"SideGlass"
		).Transparency =
			0.4
		vis(ctx, Vector3.new(0.3, 1.9, 0.35), CFrame.new(side * sx * 0.44, 0.48, 0.3), nil, nil, "Pillar")
		vis(
			ctx,
			Vector3.new(0.3, 1.3, 7.4),
			CFrame.new(side * (sx / 2 - 0.15), -0.4, 4.05),
			nil,
			nil,
			"BedWall"
		)
		vis(
			ctx,
			Vector3.new(0.35, 0.15, 7.4),
			CFrame.new(side * (sx / 2 - 0.15), 0.3, 4.05),
			C.DarkSteel,
			M.Metal,
			"BedRail"
		)
		vis(
			ctx,
			Vector3.new(0.3, 1.7, 0.3),
			CFrame.new(side * (sx / 2 - 0.35), 0.75, 0.75),
			C.DarkSteel,
			M.Metal,
			"RollBarPost"
		)
		vis(
			ctx,
			Vector3.new(0.05, 1.6, 0.08),
			CFrame.new(side * (sx / 2 + 0.02), -1.8, -1.0),
			C.Black,
			M.Plastic,
			"Seam"
		)
		vis(
			ctx,
			Vector3.new(0.1, 0.15, 0.55),
			CFrame.new(side * (sx / 2 + 0.05), -1.2, -0.6),
			C.DarkSteel,
			M.Metal,
			"Handle"
		)
		for _, az in { -sz * 0.32, sz * 0.32 } do
			vis(
				ctx,
				Vector3.new(0.12, 0.7, 3.6),
				CFrame.new(side * (sx / 2 + 0.02), -2.2, az),
				C.Black,
				M.Plastic,
				"Arch"
			)
		end
		vis(
			ctx,
			Vector3.new(0.6, 0.45, 0.25),
			CFrame.new(side * (sx / 2 + 0.3), -0.2, -3.6),
			C.Black,
			M.Plastic,
			"Mirror"
		)
	end
	vis(ctx, Vector3.new(sx - 0.5, 0.3, 0.3), CFrame.new(0, 1.55, 0.75), C.DarkSteel, M.Metal, "RollBar")
	vis(ctx, Vector3.new(sx * 0.9, 1.3, 0.3), CFrame.new(0, -0.4, sz / 2 - 0.15), nil, nil, "Tailgate")
	vis(
		ctx,
		Vector3.new(sx * 0.86, 0.1, 7.3),
		CFrame.new(0, -1.0, 4.05),
		C.DarkSteel,
		Enum.Material.DiamondPlate,
		"BedFloor"
	)
	vis(
		ctx,
		Vector3.new(sx + 0.3, 0.7, 0.55),
		CFrame.new(0, -2.55, -sz / 2 - 0.15),
		C.DarkSteel,
		M.Metal,
		"BumperF"
	)
	vis(
		ctx,
		Vector3.new(sx + 0.3, 0.6, 0.5),
		CFrame.new(0, -2.6, sz / 2 + 0.15),
		C.DarkSteel,
		M.Metal,
		"BumperR"
	)
	vis(
		ctx,
		Vector3.new(sx * 0.55, 0.7, 0.1),
		CFrame.new(0, -1.5, -sz / 2 - 0.03),
		C.Black,
		M.Metal,
		"Grille"
	)
	vis(ctx, Vector3.new(1.6, 0.5, 0.06), CFrame.new(0, -2.05, sz / 2 + 0.03), C.White, M.Plastic, "Plate")
	lights(ctx, -sz / 2 - 0.04, -1.35, sx * 0.37)
	taillights(ctx, sz / 2 + 0.04, -0.55, sx * 0.44, Vector3.new(0.35, 0.9, 0.15))
	local r = 1.5
	local i = 0
	for _, z in { -sz * 0.32, sz * 0.32 } do
		for _, side in { -1, 1 } do
			i += 1
			roadWheel(ctx, cfg, i, side * (sx / 2 - 0.4), z, r, 1.1)
		end
	end
	skids(ctx, cfg, groundY)
end

local function bikeBody(ctx: Ctx, cfg: any)
	local sz = cfg.size[3]
	vis(ctx, Vector3.new(1.2, 1.4, sz * 0.55), CFrame.new(0, 0.6, 0), nil, nil, "Frame")
	vis(ctx, Vector3.new(1.4, 1.1, 1.8), CFrame.new(0, 1.3, -0.4), nil, nil, "Tank")
	vis(ctx, Vector3.new(1.2, 0.4, 2.6), CFrame.new(0, 1.5, 1.6), C.Black, M.Fabric, "SeatPad")
	vis(ctx, Vector3.new(2.6, 0.2, 0.2), CFrame.new(0, 2.4, -2), C.DarkSteel, nil, "Handlebar")
	vis(
		ctx,
		Vector3.new(0.25, 2, 0.25),
		CFrame.new(0, 1.5, -2.6) * CFrame.Angles(math.rad(-20), 0, 0),
		C.DarkSteel,
		nil,
		"Fork"
	)
	vis(ctx, Vector3.new(1, 0.9, 1.2), CFrame.new(0, 0.3, 0.6), C.DarkSteel, nil, "Engine")
	vis(ctx, Vector3.new(0.4, 0.4, 2), CFrame.new(0.6, 0, 1.8), C.Steel, nil, "Exhaust")
	lights(ctx, -sz / 2 + 0.2, 1.8, 0.01)
	taillights(ctx, sz / 2 - 0.4, 1.4, 0.01, Vector3.new(0.5, 0.3, 0.15))
	wheel(ctx, 1, CFrame.new(0, -0.6, -sz * 0.38), 1.3, 0.6)
	wheel(ctx, 2, CFrame.new(0, -0.6, sz * 0.38), 1.3, 0.7)
end

local function trackedBody(ctx: Ctx, cfg: any)
	local sx, sy, sz = cfg.size[1], cfg.size[2], cfg.size[3]
	vis(ctx, Vector3.new(sx * 0.72, sy * 0.5, sz), CFrame.new(0, 0.2, 0), nil, nil, "Hull")
	vis(
		ctx,
		Vector3.new(sx * 0.72, sy * 0.3, sz * 0.2),
		CFrame.new(0, 0.1, -sz * 0.55) * CFrame.Angles(math.rad(-35), 0, 0),
		nil,
		nil,
		"Glacis"
	)
	vis(ctx, Vector3.new(sx, 0.4, sz * 0.92), CFrame.new(0, sy * 0.3, 0), nil, nil, "Fenders")
	for _, side in { -1, 1 } do
		local tx = side * (sx / 2 - 1.1)
		vis(
			ctx,
			Vector3.new(2.2, sy * 0.42, sz * 0.95),
			CFrame.new(tx, -sy * 0.2, 0),
			C.Black,
			M.Fabric,
			"Track"
		)
		vis(
			ctx,
			Vector3.new(0.3, sy * 0.3, sz * 0.9),
			CFrame.new(side * (sx / 2 + 0.1), 0, 0),
			nil,
			nil,
			"SideSkirt"
		)
		for k = 1, 6 do
			local z = -sz * 0.38 + (k - 1) * (sz * 0.76 / 5)
			wheel(ctx, (side == -1 and 0 or 6) + k, CFrame.new(tx, -sy * 0.26, z), sy * 0.16, 1.6)
		end
		vis(
			ctx,
			Vector3.new(0.9, 1, 1.6),
			CFrame.new(side * sx * 0.3, sy * 0.45, sz * 0.38),
			C.Olive,
			nil,
			"Stowage"
		)
	end
	vis(
		ctx,
		Vector3.new(sx * 0.5, 0.6, 2),
		CFrame.new(0, sy * 0.4, sz * 0.44),
		C.DarkSteel,
		nil,
		"EngineDeck"
	)
	for g = -1, 1 do
		vis(
			ctx,
			Vector3.new(sx * 0.45, 0.1, 0.25),
			CFrame.new(0, sy * 0.45, sz * 0.32 + g * 0.6),
			C.Black,
			nil,
			"Grille"
		)
	end
	lights(ctx, -sz / 2, sy * 0.1, sx * 0.3)
	local ring, mant = turret(
		ctx,
		cfg,
		Vector3.new(sx * 0.6, sy * 0.38, sz * 0.36),
		cfg.price > 40000 and 12 or 7,
		cfg.price > 40000 and 0.45 or 0.3,
		sy * 0.62,
		0
	)
	-- turret details: cupola, hatch, smoke launchers, bustle
	local function onRing(size: Vector3, rel: CFrame, color: Color3?, name: string)
		local p = B.part(
			ctx.m,
			size,
			ring.CFrame * rel,
			{ name = name, color = color or ctx.body, mat = M.Metal, canCollide = false, anchored = false }
		)
		p.Massless = true
		B.weld(ring, p)
	end
	onRing(Vector3.new(1.8, 0.8, 1.8), CFrame.new(sx * 0.12, sy * 0.25, 0.8), nil, "Cupola")
	onRing(Vector3.new(1.2, 0.2, 1.2), CFrame.new(-sx * 0.12, sy * 0.2, 0.6), C.DarkSteel, "Hatch")
	onRing(Vector3.new(sx * 0.55, sy * 0.3, 2.2), CFrame.new(0, 0, sz * 0.2), nil, "Bustle")
	for _, side in { -1, 1 } do
		for k = 0, 2 do
			onRing(
				Vector3.new(0.35, 0.35, 0.9),
				CFrame.new(side * (sx * 0.3 + 0.2), sy * 0.05 + k * 0.4, -sz * 0.14),
				C.DarkSteel,
				"SmokeLauncher"
			)
		end
	end
	local coax = B.part(
		ctx.m,
		Vector3.new(0.2, 0.2, 1.6),
		mant.CFrame * CFrame.new(0.7, 0.2, -1),
		{ name = "Coax", color = C.Black, mat = M.Metal, canCollide = false, anchored = false }
	)
	coax.Massless = true
	B.weld(mant, coax)
end

local function mgTurret(ctx: Ctx, cfg: any)
	local h = cfg.turret.height - cfg.size[2] * 0.5
	local ring, mant = turret(ctx, cfg, Vector3.new(2.6, 0.7, 2.6), 3.6, 0.18, h, cfg.size[3] * 0.05)
	local shield = B.part(
		ctx.m,
		Vector3.new(2.4, 1.4, 0.2),
		ring.CFrame * CFrame.new(0, 0.9, -1.2),
		{ name = "GunShield", color = ctx.body, mat = M.Metal, canCollide = false, anchored = false }
	)
	shield.Massless = true
	B.weld(ring, shield)
	local box = B.part(
		ctx.m,
		Vector3.new(0.6, 0.6, 0.9),
		mant.CFrame * CFrame.new(0.6, -0.2, 0),
		{ name = "AmmoBox", color = C.Olive, mat = M.Metal, canCollide = false, anchored = false }
	)
	box.Massless = true
	B.weld(mant, box)
end

local function heliBody(ctx: Ctx, cfg: any)
	local sx, sy, sz = cfg.size[1], cfg.size[2], cfg.size[3]
	local cabinLen = sz * 0.55
	-- fuselage, nose, glazing, tail boom, fins, skids, engine cowling, exhausts
	vis(ctx, Vector3.new(sx, sy * 0.7, cabinLen), CFrame.new(0, 0.6, -sz * 0.12), nil, nil, "Fuselage")
	vis(
		ctx,
		Vector3.new(sx * 0.85, sy * 0.55, sz * 0.12),
		CFrame.new(0, 0.4, -sz * 0.12 - cabinLen / 2 - sz * 0.05),
		nil,
		nil,
		"Nose"
	)
	local glass = vis(
		ctx,
		Vector3.new(sx * 0.8, sy * 0.35, sz * 0.1),
		CFrame.new(0, sy * 0.3, -sz * 0.12 - cabinLen / 2 - sz * 0.03) * CFrame.Angles(math.rad(-25), 0, 0),
		C.Black,
		M.Plastic,
		"Canopy"
	)
	glass.Transparency = 0.35
	for _, side in { -1, 1 } do
		vis(
			ctx,
			Vector3.new(0.15, sy * 0.3, cabinLen * 0.4),
			CFrame.new(side * (sx / 2 + 0.05), sy * 0.2, -sz * 0.2),
			C.Black,
			M.Plastic,
			"SideWindow"
		).Transparency =
			0.4
		vis(
			ctx,
			Vector3.new(0.4, 0.4, sz * 0.5),
			CFrame.new(side * sx * 0.45, -sy * 0.27, -sz * 0.1),
			C.DarkSteel,
			nil,
			"Skid"
		)
		for _, k in { -1, 1 } do
			vis(
				ctx,
				Vector3.new(0.3, sy * 0.3, 0.3),
				CFrame.new(side * sx * 0.42, -sy * 0.1, -sz * 0.1 + k * sz * 0.15),
				C.DarkSteel,
				nil,
				"SkidStrut"
			)
		end
		vis(
			ctx,
			Vector3.new(0.5, 0.5, 1.4),
			CFrame.new(side * sx * 0.3, sy * 0.55, sz * 0.05),
			C.Black,
			nil,
			"Exhaust"
		)
	end
	vis(
		ctx,
		Vector3.new(sx * 0.6, sy * 0.3, cabinLen * 0.5),
		CFrame.new(0, sy * 0.5, -sz * 0.05),
		C.DarkSteel,
		nil,
		"EngineCowl"
	)
	local boomLen = sz * 0.45
	vis(
		ctx,
		Vector3.new(sx * 0.25, sy * 0.25, boomLen),
		CFrame.new(0, sy * 0.25, sz * 0.15 + boomLen / 2),
		nil,
		nil,
		"TailBoom"
	)
	vis(
		ctx,
		Vector3.new(0.3, sy * 0.6, sz * 0.08),
		CFrame.new(0, sy * 0.55, sz / 2 - 0.5),
		nil,
		nil,
		"TailFin"
	)
	vis(
		ctx,
		Vector3.new(sx * 0.7, 0.25, sz * 0.05),
		CFrame.new(0, sy * 0.3, sz / 2 - 2),
		nil,
		nil,
		"Stabilizer"
	)
	-- main rotor: hub on Motor6D "Rotor" (spun by clients), four blades welded to the hub
	local hub = B.part(
		ctx.m,
		Vector3.new(1.4, 0.8, 1.4),
		ctx.chassis.CFrame * CFrame.new(0, sy * 0.85, -sz * 0.05),
		{ name = "RotorHub", color = C.DarkSteel, mat = M.Metal, canCollide = false, anchored = false }
	)
	hub.Massless = true
	motor("Rotor", ctx.chassis, hub)
	local bladeLen = sz * 0.48
	for k = 0, 3 do
		local b = B.part(
			ctx.m,
			Vector3.new(0.9, 0.12, bladeLen),
			hub.CFrame * CFrame.Angles(0, math.rad(90 * k), 0) * CFrame.new(0, 0.3, -bladeLen / 2),
			{ name = "Blade", color = C.Black, mat = M.Metal, canCollide = false, anchored = false }
		)
		b.Massless = true
		B.weld(hub, b)
	end
	local tail = B.part(
		ctx.m,
		Vector3.new(0.4, 0.8, 0.8),
		ctx.chassis.CFrame * CFrame.new(0.45, sy * 0.6, sz / 2 - 0.4),
		{ name = "TailHub", color = C.DarkSteel, mat = M.Metal, canCollide = false, anchored = false }
	)
	tail.Massless = true
	motor("TailRotor", ctx.chassis, tail)
	for k = 0, 1 do
		local b = B.part(
			ctx.m,
			Vector3.new(0.15, sy * 0.55, 0.4),
			tail.CFrame * CFrame.Angles(math.rad(90 * k), 0, 0),
			{ name = "TailBlade", color = C.Black, mat = M.Metal, canCollide = false, anchored = false }
		)
		b.Massless = true
		B.weld(tail, b)
	end
	-- searchlight under the nose (toggled with the vehicle lights)
	local sl = vis(
		ctx,
		Vector3.new(0.8, 0.8, 0.8),
		CFrame.new(0, -sy * 0.3, -sz * 0.36),
		C.White,
		M.Neon,
		"Headlight"
	)
	local spot = Instance.new("SpotLight")
	spot.Name, spot.Range, spot.Angle, spot.Brightness, spot.Face, spot.Enabled =
		"Beam", 90, 35, 4, Enum.NormalId.Bottom, false
	spot.Parent = sl
	if cfg.turret then
		turret(
			ctx,
			cfg,
			Vector3.new(1.2, 0.5, 1.2),
			3,
			0.16,
			cfg.turret.height - sy * 0.5,
			0,
			cfg.turret.side
		)
	end
	if cfg.winch then
		vis(
			ctx,
			Vector3.new(2.8, 0.4, 0.4),
			CFrame.new(sx / 2 + 1.2, sy * 0.4, -sz * 0.05),
			C.DarkSteel,
			nil,
			"WinchArm"
		)
		local hook = vis(
			ctx,
			Vector3.new(0.5, 0.8, 0.5),
			CFrame.new(sx / 2 + 2.4, sy * 0.1, -sz * 0.05),
			C.Amber,
			nil,
			"WinchHook"
		)
		B.attachment(hook, "Winch", Vector3.zero)
	end
	if cfg.sling then
		local hook = vis(ctx, Vector3.new(1, 1, 1), CFrame.new(0, -sy * 0.5, 0), C.Amber, nil, "SlingHook")
		B.attachment(hook, "Sling", Vector3.new(0, -0.5, 0))
	end
end

-- Fixed-wing airframes. Style comes from the id: ATLAS = high-wing four-prop cargo hauler, SPARROW = swept-wing jet.
-- Motor6D "Prop<i>" (clients spin them from RotorRPM); landing gear parts carry the attribute GearPart (hidden when
-- the server attribute GearDown is false). Chassis bottom is y = -size.y/4 so the wheels sit on the runway.
local function ballv(
	ctx: Ctx,
	size: Vector3,
	rel: CFrame,
	color: Color3?,
	mat: Enum.Material?,
	name: string?
): Part
	local p = B.ball(ctx.m, size, ctx.chassis.CFrame * rel, {
		name = name or "Nose",
		color = color or ctx.body,
		mat = mat or M.Metal,
		canCollide = false,
		anchored = false,
	})
	p.Massless = true
	B.weld(ctx.chassis, p)
	return p
end

local function zcyl(
	ctx: Ctx,
	r: number,
	len: number,
	rel: CFrame,
	color: Color3,
	name: string,
	mat: Enum.Material?
): Part
	local p = B.part(
		ctx.m,
		Vector3.new(len, r * 2, r * 2),
		ctx.chassis.CFrame * rel * CFrame.Angles(0, math.rad(90), 0),
		{
			name = name,
			color = color,
			mat = mat or M.Metal,
			shape = Enum.PartType.Cylinder,
			canCollide = false,
			anchored = false,
		}
	)
	p.Massless = true
	B.weld(ctx.chassis, p)
	return p
end

local function prop(ctx: Ctx, i: number, rel: CFrame, radius: number, blades: number)
	local hub = B.part(ctx.m, Vector3.new(0.9, 0.9, 0.9), ctx.chassis.CFrame * rel, {
		name = "PropHub" .. i,
		color = C.DarkSteel,
		mat = M.Metal,
		shape = Enum.PartType.Ball,
		canCollide = false,
		anchored = false,
	})
	hub.Massless = true
	motor("Prop" .. i, ctx.chassis, hub)
	for k = 0, blades - 1 do
		local b = B.part(
			ctx.m,
			Vector3.new(0.3, radius, 0.12),
			hub.CFrame * CFrame.Angles(0, 0, math.rad(360 / blades * k)) * CFrame.new(0, radius / 2, 0),
			{ name = "PropBlade", color = C.Black, mat = M.Metal, canCollide = false, anchored = false }
		)
		b.Massless = true
		B.weld(hub, b)
	end
end

local function planeBody(ctx: Ctx, cfg: any, id: string)
	local sx, sy, sz = cfg.size[1], cfg.size[2], cfg.size[3]
	local floorY = -sy * 0.25 -- chassis bottom
	if id == "SPARROW" then
		vis(ctx, Vector3.new(2.6, 2.4, 14), CFrame.new(0, 0.5, 0), nil, nil, "Fuselage")
		vis(ctx, Vector3.new(1.8, 1.6, 5), CFrame.new(0, 0.3, -9.2), nil, nil, "Nose")
		vis(ctx, Vector3.new(0.9, 0.9, 3), CFrame.new(0, 0.2, -12.5), C.DarkSteel, nil, "NoseTip")
		ballv(ctx, Vector3.new(0.9, 0.9, 1.4), CFrame.new(0, 0.2, -14.3), C.Black, M.Plastic, "Radome")
		ballv(ctx, Vector3.new(1.9, 1.5, 4.6), CFrame.new(0, 1.7, -3.2), C.Black, M.Glass, "Canopy").Transparency =
			0.35
		for _, side in { -1, 1 } do
			vis(
				ctx,
				Vector3.new(1.1, 1.5, 3.4),
				CFrame.new(side * 1.7, 0.1, -2.2),
				C.DarkSteel,
				nil,
				"Intake"
			)
			vis(
				ctx,
				Vector3.new(7, 0.3, 4.2),
				CFrame.new(side * 4.6, 0.1, 2.8) * CFrame.Angles(0, math.rad(side * 36), 0),
				nil,
				nil,
				"Wing"
			)
			vis(
				ctx,
				Vector3.new(0.3, 3.2, 3.2),
				CFrame.new(side * 1.4, 2.4, 7.4) * CFrame.Angles(0, 0, math.rad(-side * 12)),
				nil,
				nil,
				"Fin"
			)
			vis(
				ctx,
				Vector3.new(3.4, 0.25, 2.4),
				CFrame.new(side * 2.7, 0.4, 9) * CFrame.Angles(0, math.rad(side * 28), 0),
				nil,
				nil,
				"Stabilizer"
			)
			vis(
				ctx,
				Vector3.new(0.2, 0.2, 0.5),
				CFrame.new(side * 8.2, 0.1, 4.6),
				side < 0 and C.Red or C.Glow,
				M.Neon,
				"NavLight"
			)
		end
		zcyl(ctx, 0.95, 1.8, CFrame.new(0, 0.4, 7.4), C.DarkSteel, "Nozzle")
		zcyl(ctx, 0.7, 0.3, CFrame.new(0, 0.4, 8.4), C.Amber, "Afterburner", M.Neon)
		vis(ctx, Vector3.new(0.5, 0.5, 4), CFrame.new(0, -0.9, -2), C.DarkSteel, nil, "Keel")
		local nose = Vector3.new(0, floorY + 0.45, -7.5)
		wheel(ctx, 1, CFrame.new(nose.X, nose.Y, nose.Z), 0.45, 0.35)
		for k, side in { -1, 1 } do
			wheel(ctx, 1 + k, CFrame.new(side * 1.6, floorY + 0.55, 1.6), 0.55, 0.45)
			vis(
				ctx,
				Vector3.new(0.25, 0.9, 0.25),
				CFrame.new(side * 1.6, floorY + 1.1, 1.6),
				C.Steel,
				nil,
				"GearStrut"
			)
		end
		vis(ctx, Vector3.new(0.25, 0.9, 0.25), CFrame.new(0, floorY + 0.9, -7.5), C.Steel, nil, "GearStrut")
	else
		-- ATLAS: cargo hauler
		vis(ctx, Vector3.new(9, 8, 30), CFrame.new(0, 1.7, 0), nil, nil, "Fuselage")
		vis(ctx, Vector3.new(8, 6.5, 6), CFrame.new(0, 1.2, -18), nil, nil, "Nose")
		ballv(ctx, Vector3.new(6.4, 5.4, 4.5), CFrame.new(0, 0.7, -21), C.DarkSteel, M.Metal, "Radome")
		vis(
			ctx,
			Vector3.new(7.2, 2.2, 3.4),
			CFrame.new(0, 4.6, -17.2) * CFrame.Angles(math.rad(8), 0, 0),
			C.Black,
			M.Glass,
			"Canopy"
		).Transparency =
			0.35
		vis(
			ctx,
			Vector3.new(7, 6.4, 11),
			CFrame.new(0, 3.1, 20) * CFrame.Angles(math.rad(-9), 0, 0),
			nil,
			nil,
			"TailCone"
		)
		vis(
			ctx,
			Vector3.new(6, 0.5, 7),
			CFrame.new(0, -1.4, 22.5) * CFrame.Angles(math.rad(-14), 0, 0),
			C.DarkSteel,
			nil,
			"CargoRamp"
		)
		vis(
			ctx,
			Vector3.new(0.9, 9.5, 7),
			CFrame.new(0, 10, 21.5) * CFrame.Angles(math.rad(8), 0, 0),
			nil,
			nil,
			"Fin"
		)
		vis(ctx, Vector3.new(17, 0.7, 4.8), CFrame.new(0, 14.6, 22.6), nil, nil, "Stabilizer")
		vis(ctx, Vector3.new(9, 0.6, 12), CFrame.new(0, -0.4, 2), C.DarkSteel, nil, "WingBox")
		for _, side in { -1, 1 } do
			vis(ctx, Vector3.new(19, 0.9, 7.4), CFrame.new(side * 14, 5.8, -1), nil, nil, "Wing")
			vis(ctx, Vector3.new(9, 0.6, 4.8), CFrame.new(side * 28.5, 5.8, 0.3), nil, nil, "WingTip")
			vis(ctx, Vector3.new(7, 0.3, 1.8), CFrame.new(side * 15, 5.6, 3.6), C.Steel, nil, "Flap")
			vis(
				ctx,
				Vector3.new(0.3, 0.3, 0.6),
				CFrame.new(side * 33, 5.8, 0.3),
				side < 0 and C.Red or C.Glow,
				M.Neon,
				"NavLight"
			)
			vis(
				ctx,
				Vector3.new(0.05, 1.8, 6),
				CFrame.new(side * 4.55, 1.8, -8),
				C.Black,
				M.Glass,
				"SideWindow"
			).Transparency =
				0.4
		end
		local i = 0
		for _, ex in { -19, -9.5, 9.5, 19 } do
			i += 1
			zcyl(ctx, 1.15, 5.5, CFrame.new(ex, 4.4, -3.5), C.DarkSteel, "Nacelle")
			vis(ctx, Vector3.new(1.4, 1.1, 2.4), CFrame.new(ex, 3.4, -4.5), C.Steel, nil, "Intake")
			prop(ctx, i, CFrame.new(ex, 4.4, -7), 4.1, 4)
		end
		-- landing gear: nose strut + wheel, two main-gear sponsons with twin wheels
		wheel(ctx, 1, CFrame.new(0, floorY + 1.0, -14), 1.0, 0.9)
		vis(ctx, Vector3.new(0.5, 2.4, 0.5), CFrame.new(0, floorY + 2.2, -14), C.Steel, nil, "GearStrut")
		for k, side in { -1, 1 } do
			vis(ctx, Vector3.new(2.4, 3.2, 10), CFrame.new(side * 4.9, floorY + 2.4, 3), nil, nil, "GearPod")
			wheel(ctx, 1 + k * 2, CFrame.new(side * 4.9, floorY + 1.1, 0.8), 1.1, 1.1)
			wheel(ctx, 2 + k * 2, CFrame.new(side * 4.9, floorY + 1.1, 4.8), 1.1, 1.1)
		end
	end
	-- landing gear visuals toggle with the GearDown attribute (wheels, hubs, struts; pods stay as fairings)
	for _, d in ctx.m:GetDescendants() do
		if
			d:IsA("BasePart")
			and (string.sub(d.Name, 1, 5) == "Wheel" or d.Name == "Hub" or d.Name == "GearStrut")
		then
			d:SetAttribute("GearPart", true)
		end
	end
	lights(ctx, -sz / 2 + 1, 0.2, sx * 0.2)
end

function V.build(parent: Instance?, id: string, cfg: any, cf: CFrame): Model
	local m = B.model(parent, "Vehicle_" .. id, id)
	local sx, sy, sz = cfg.size[1], cfg.size[2], cfg.size[3]
	local chassis = B.part(
		m,
		Vector3.new(sx, sy * 0.5, sz),
		cf,
		{ name = "Chassis", transparency = 1, anchored = false, canCollide = true }
	)
	chassis.CollisionGroup = "Vehicle"
	local density = ({ tracked = 2.4, bike = 0.6, heli = 0.5, plane = 0.5 } :: any)[cfg.class] or 1.2
	chassis.CustomPhysicalProperties = PhysicalProperties.new(density, 0.3, 0, 1, 1)
	local ctx: Ctx = { m = m, chassis = chassis, body = C[cfg.color] or C.Olive }
	if cfg.class == "plane" then
		planeBody(ctx, cfg, id)
	elseif cfg.class == "heli" then
		heliBody(ctx, cfg)
	elseif cfg.class == "bike" then
		bikeBody(ctx, cfg)
	elseif cfg.class == "tracked" then
		trackedBody(ctx, cfg)
	elseif cfg.style == "sedan" then
		sedanBody(ctx, cfg)
	elseif cfg.style == "pickup" then
		pickupBody(ctx, cfg)
	else
		wheeledBody(ctx, cfg)
		if cfg.turret then
			mgTurret(ctx, cfg)
		end
	end
	if cfg.legendary then
		-- Old Margaret: hand-painted nose art panel and extra rust patches
		vis(
			ctx,
			Vector3.new(0.1, 1.6, 3),
			CFrame.new(-sx * 0.36 - 0.05, 0.4, -sz * 0.2),
			C.Amber,
			M.Plastic,
			"NoseArt"
		)
		vis(
			ctx,
			Vector3.new(sx * 0.3, 0.05, 2),
			CFrame.new(sx * 0.1, sy * 0.32, -sz * 0.1),
			C.Rust,
			M.Metal,
			"RustPatch"
		)
	end
	seats(ctx, cfg)
	-- exhaust attachment for VFX
	B.attachment(chassis, "Exhaust", Vector3.new(sx * 0.3, sy * 0.3, sz / 2))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d ~= chassis then
			d.CollisionGroup = "Vehicle"
			d.CanQuery = d.Name ~= "Headlight" and d.Name ~= "RestSkid" and d.Name ~= "Taillight"
		end
	end
	m:SetAttribute("VehicleType", id)
	if cfg.turret and cfg.turret.yawMax then
		m:SetAttribute("FixedTurret", true)
	end
	-- E47: textured 3D body when the art library has one (the part-built look is the fallback)
	local art = Art.find(id)
	if art then
		if cfg.class ~= "heli" and cfg.class ~= "plane" and not m:FindFirstChild("RestSkid") then
			-- parked, it rests on its wheels instead of sinking to the hull
			skids(ctx, cfg, -(sy * 0.25 + cfg.ride))
		end
		Art.apply(m, chassis, id, art)
	end
	B.artSwap(m, cfg)
	return B.finish(m, chassis, { "Vehicle" })
end

-- Phase E5 paint jobs: recolour every body panel (Paint attribute); nil restores each vehicle's factory colour.
function V.paint(m: Model, cfg: any, color: Color3?)
	local c = color or C[cfg.color] or C.Olive
	if m:GetAttribute("ArtSource") then
		Art.paint(m, m:GetAttribute("VehicleType"), color)
		m:SetAttribute("PaintColor", c)
		return
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Paint") then
			d.Color = c
		end
	end
	m:SetAttribute("PaintColor", c)
end

-- E47: scorched look of a destroyed vehicle
function V.burn(m: Model)
	if m:GetAttribute("ArtSource") then
		Art.burn(m)
	end
end

return V
