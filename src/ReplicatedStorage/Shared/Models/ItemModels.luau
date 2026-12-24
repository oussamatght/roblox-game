--!strict
-- Procedural item + gear models (no asset ids). Shared so the server can dress characters (helmet / plate carrier)
-- and the client can show 3D previews in shop ViewportFrames. Every model is built around the origin, unanchored
-- parts welded to a "Root" part (PrimaryPart), CanCollide/CanQuery/CanTouch off, Massless.
local M = {}

local MAT = Enum.Material
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local COL = {
	olive = rgb(75, 83, 32),
	darkOlive = rgb(45, 52, 30),
	steel = rgb(96, 104, 110),
	dark = rgb(28, 30, 34),
	black = rgb(16, 16, 18),
	white = rgb(225, 225, 218),
	red = rgb(176, 36, 36),
	amber = rgb(235, 160, 30),
	blue = rgb(70, 140, 200),
	tan = rgb(176, 150, 104),
	green = rgb(70, 140, 70),
	wood = rgb(110, 80, 52),
	brass = rgb(181, 148, 72),
}

type Ctx = { model: Model, root: BasePart }

local function newModel(name: string): Ctx
	local m = Instance.new("Model")
	m.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.CanCollide, root.CanQuery, root.CanTouch, root.Massless = false, false, false, true
	root.Parent = m
	m.PrimaryPart = root
	return { model = m, root = root }
end

local function part(
	c: Ctx,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	shape: Enum.PartType?,
	alpha: number?
): Part
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Material = mat or MAT.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.Transparency = alpha or 0
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.Anchored = false, false, false, true, false
	p.CastShadow = false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = c.root, p
	w.Parent = p
	p.Parent = c.model
	return p
end

-- cylinder standing along Y
local function cyl(
	c: Ctx,
	radius: number,
	height: number,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	alpha: number?
): Part
	return part(
		c,
		Vector3.new(height, radius * 2, radius * 2),
		cf * CFrame.Angles(0, 0, math.rad(90)),
		color,
		mat,
		Enum.PartType.Cylinder,
		alpha
	)
end

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

------------------------------------------------------------------ operator gear (worn)

-- helmet centred on the head's centre (head ~1.2 studs)
function M.helmet(color: Color3): Model
	local c = newModel("GearHelmet")
	part(c, Vector3.new(1.55, 1.05, 1.62), at(0, 0.3, 0.02), color, MAT.SmoothPlastic, Enum.PartType.Ball)
	for _, x in { -0.62, 0.62 } do
		part(
			c,
			Vector3.new(0.22, 0.5, 0.62),
			at(x, -0.05, 0.05),
			color:Lerp(COL.black, 0.25),
			MAT.SmoothPlastic
		) -- ear guards
	end
	part(c, Vector3.new(0.36, 0.26, 0.16), at(0, 0.5, -0.8), COL.dark, MAT.Metal) -- night-vision mount plate
	for _, x in { -0.8, 0.8 } do
		part(c, Vector3.new(0.08, 0.16, 0.9), at(x, 0.12, 0), COL.dark, MAT.Metal) -- side rails
		part(c, Vector3.new(0.06, 0.62, 0.12), at(x * 0.86, -0.32, 0.05), COL.black, MAT.Fabric) -- chin strap
	end
	part(c, Vector3.new(0.5, 0.18, 0.3), at(0, 0.66, 0.6), color:Lerp(COL.black, 0.35), MAT.Fabric) -- counterweight pouch
	return c.model
end

-- plate carrier centred on the torso's centre (torso ~2 x 2 x 1)
function M.vest(color: Color3): Model
	local c = newModel("GearVest")
	local trim = color:Lerp(COL.black, 0.3)
	part(c, Vector3.new(1.75, 1.45, 0.22), at(0, 0.1, -0.6), color, MAT.Fabric) -- front plate bag
	part(c, Vector3.new(1.75, 1.45, 0.22), at(0, 0.1, 0.6), color, MAT.Fabric) -- back plate bag
	for _, x in { -0.98, 0.98 } do
		part(c, Vector3.new(0.18, 0.95, 1.18), at(x, -0.15, 0), trim, MAT.Fabric) -- cummerbund
		part(c, Vector3.new(0.42, 0.12, 1.3), at(x * 0.55, 0.88, 0), trim, MAT.Fabric) -- shoulder strap
	end
	for i, x in { -0.52, 0, 0.52 } do
		part(c, Vector3.new(0.4, 0.5, 0.2), at(x, -0.32, -0.8), i == 2 and trim or color, MAT.Fabric) -- mag pouches
	end
	part(c, Vector3.new(0.3, 0.42, 0.14), at(-0.55, 0.42, -0.78), COL.black, MAT.SmoothPlastic) -- radio
	part(c, Vector3.new(0.5, 0.22, 0.06), at(0.45, 0.5, -0.73), COL.amber, MAT.Fabric) -- name tape
	return c.model
end

------------------------------------------------------------------ item previews

local function box(c: Ctx, size: Vector3, color: Color3, mat: Enum.Material?)
	return part(c, size, CFrame.new(), color, mat)
end

local BUILD: { [string]: (Ctx) -> () } = {}

BUILD.MEDKIT = function(c)
	box(c, Vector3.new(1.6, 1.0, 0.6), COL.red)
	part(c, Vector3.new(0.5, 0.14, 0.62), at(0, 0, 0), COL.white) -- cross bars on front face
	part(c, Vector3.new(0.14, 0.5, 0.62), at(0, 0, 0), COL.white)
	part(c, Vector3.new(0.7, 0.12, 0.2), at(0, 0.56, 0), COL.black) -- handle
end
BUILD.BANDAGE = function(c)
	cyl(c, 0.45, 0.6, CFrame.Angles(math.rad(90), 0, 0), COL.white, MAT.Fabric)
	cyl(c, 0.16, 0.62, CFrame.Angles(math.rad(90), 0, 0), rgb(200, 190, 170), MAT.SmoothPlastic)
	part(c, Vector3.new(0.6, 0.04, 0.5), at(0.5, -0.43, 0), COL.white, MAT.Fabric) -- loose tail
end
BUILD.CANNED_FOOD = function(c)
	cyl(c, 0.42, 1.0, CFrame.new(), COL.steel, MAT.Metal)
	cyl(c, 0.43, 0.6, CFrame.new(), COL.red, MAT.SmoothPlastic) -- label
	cyl(c, 0.38, 1.04, CFrame.new(), rgb(150, 155, 160), MAT.Metal)
end
BUILD.WATER = function(c)
	cyl(c, 0.34, 1.2, CFrame.new(), COL.blue, MAT.Glass, 0.35)
	cyl(c, 0.22, 0.3, at(0, 0.72, 0), COL.blue, MAT.Glass, 0.35)
	cyl(c, 0.16, 0.16, at(0, 0.92, 0), COL.white)
	cyl(c, 0.35, 0.36, at(0, 0.1, 0), COL.white) -- label
end
BUILD.BATTERY = function(c)
	cyl(c, 0.3, 1.1, CFrame.new(), COL.black)
	cyl(c, 0.31, 0.4, at(0, 0.25, 0), COL.amber)
	cyl(c, 0.1, 0.14, at(0, 0.62, 0), rgb(200, 200, 200), MAT.Metal)
end
BUILD.HAND_WARMER = function(c) -- Phase E7: foil pouch with a heat strip
	part(c, Vector3.new(0.9, 1.2, 0.18), CFrame.new(), rgb(185, 60, 45), MAT.SmoothPlastic)
	part(c, Vector3.new(0.7, 0.25, 0.2), at(0, 0.3, 0), COL.amber, MAT.Neon)
end
BUILD.ARMOR_PLATE = function(c)
	part(c, Vector3.new(1.3, 1.6, 0.22), CFrame.Angles(math.rad(-8), 0, 0), COL.olive, MAT.Fabric)
	part(c, Vector3.new(1.0, 0.25, 0.24), at(0, 0.7, 0.02), COL.darkOlive, MAT.Fabric)
end
BUILD.ADRENALINE = function(c)
	cyl(c, 0.14, 1.1, CFrame.Angles(0, 0, math.rad(60)), COL.white, MAT.SmoothPlastic, 0.2)
	cyl(c, 0.12, 0.5, CFrame.Angles(0, 0, math.rad(60)) * at(0, 0.1, 0), COL.amber, MAT.Neon)
	cyl(c, 0.03, 0.4, CFrame.Angles(0, 0, math.rad(60)) * at(0, -0.75, 0), rgb(200, 200, 200), MAT.Metal)
end
BUILD.SELF_REVIVE = function(c)
	box(c, Vector3.new(1.1, 0.7, 0.4), COL.green)
	part(c, Vector3.new(0.4, 0.4, 0.42), at(0, 0, 0), COL.white)
end
BUILD.REPAIR_KIT = function(c)
	box(c, Vector3.new(1.7, 0.8, 0.7), COL.red, MAT.Metal)
	part(c, Vector3.new(1.72, 0.1, 0.72), at(0, 0.25, 0), COL.dark, MAT.Metal)
	part(c, Vector3.new(0.8, 0.12, 0.14), at(0, 0.6, 0), COL.black)
	for _, x in { -0.3, 0.3 } do
		part(c, Vector3.new(0.1, 0.25, 0.1), at(x, 0.48, 0), COL.black)
	end
end
BUILD.FRAG = function(c)
	part(c, Vector3.new(0.9, 1.05, 0.9), CFrame.new(), COL.olive, MAT.SmoothPlastic, Enum.PartType.Ball)
	cyl(c, 0.18, 0.3, at(0, 0.6, 0), COL.steel, MAT.Metal)
	part(c, Vector3.new(0.12, 0.7, 0.08), at(0.3, 0.3, 0), COL.steel, MAT.Metal) -- lever
	part(c, Vector3.new(0.25, 0.25, 0.04), at(-0.2, 0.75, 0), COL.steel, MAT.Metal, Enum.PartType.Ball) -- ring
end
BUILD.FLASH = function(c)
	cyl(c, 0.3, 1.1, CFrame.new(), rgb(70, 74, 80), MAT.Metal)
	cyl(c, 0.31, 0.12, at(0, 0.3, 0), COL.white)
	cyl(c, 0.18, 0.25, at(0, 0.68, 0), COL.steel, MAT.Metal)
end
BUILD.SMOKE = function(c)
	cyl(c, 0.32, 1.1, CFrame.new(), rgb(120, 124, 128), MAT.Metal)
	cyl(c, 0.33, 0.25, at(0, 0.2, 0), COL.green)
	cyl(c, 0.18, 0.25, at(0, 0.68, 0), COL.steel, MAT.Metal)
end
BUILD.FLARE = function(c)
	cyl(c, 0.16, 1.3, CFrame.new(), COL.red)
	cyl(c, 0.17, 0.2, at(0, -0.4, 0), COL.black)
	cyl(c, 0.12, 0.16, at(0, 0.72, 0), rgb(255, 120, 80), MAT.Neon)
end
BUILD.DECOY = function(c)
	box(c, Vector3.new(0.8, 0.5, 0.5), COL.dark)
	cyl(c, 0.03, 0.8, at(0.25, 0.6, 0), COL.black)
	part(c, Vector3.new(0.12, 0.12, 0.12), at(-0.2, 0.3, -0.2), COL.red, MAT.Neon)
end
BUILD.SENTRY = function(c)
	for i = 0, 2 do
		local a = math.rad(i * 120)
		part(
			c,
			Vector3.new(0.1, 1.1, 0.1),
			CFrame.Angles(0, a, 0) * at(0, -0.4, 0.35) * CFrame.Angles(math.rad(25), 0, 0),
			COL.dark,
			MAT.Metal
		)
	end
	box(c, Vector3.new(0.6, 0.45, 0.9), COL.olive, MAT.Metal)
	cyl(c, 0.07, 0.9, at(0, 0.05, -0.8) * CFrame.Angles(math.rad(90), 0, 0), COL.black, MAT.Metal)
end
BUILD.BARRICADE = function(c)
	for i = -1, 1 do
		part(c, Vector3.new(1.8, 0.3, 0.14), at(0, i * 0.4, 0), COL.wood, MAT.Wood)
	end
	for _, x in { -0.6, 0.6 } do
		part(c, Vector3.new(0.2, 1.3, 0.16), at(x, 0, 0.12), COL.wood:Lerp(COL.black, 0.2), MAT.Wood)
	end
end
BUILD.RADIO_BEACON = function(c)
	box(c, Vector3.new(0.9, 0.7, 0.6), COL.olive)
	cyl(c, 0.03, 1.1, at(0.3, 0.9, 0), COL.black)
	part(c, Vector3.new(0.18, 0.18, 0.18), at(0.3, 1.45, 0), COL.red, MAT.Neon, Enum.PartType.Ball)
	part(c, Vector3.new(0.5, 0.2, 0.05), at(-0.1, 0.1, -0.31), COL.black)
end
BUILD.CLOTH = function(c)
	for i = 0, 2 do
		part(
			c,
			Vector3.new(1.3 - i * 0.05, 0.16, 1.0),
			at(0, i * 0.17, 0) * CFrame.Angles(0, math.rad(i * 7), 0),
			i == 1 and COL.tan or COL.olive,
			MAT.Fabric
		)
	end
end
BUILD.CHEMICALS = function(c)
	box(c, Vector3.new(0.9, 1.2, 0.45), rgb(200, 190, 60))
	cyl(c, 0.12, 0.25, at(0.25, 0.7, 0), COL.black)
	part(c, Vector3.new(0.4, 0.4, 0.46), at(0, 0, 0), COL.black) -- hazard label
	part(c, Vector3.new(0.3, 0.1, 0.47), at(0, 0.05, 0), rgb(200, 190, 60))
end
BUILD.PARTS = function(c)
	cyl(c, 0.45, 0.18, CFrame.Angles(math.rad(90), 0, 0), COL.steel, MAT.Metal)
	for i = 0, 7 do
		part(
			c,
			Vector3.new(0.18, 0.22, 0.2),
			CFrame.Angles(0, 0, math.rad(i * 45)) * at(0, 0.5, 0),
			COL.steel,
			MAT.Metal
		) -- gear teeth
	end
	part(
		c,
		Vector3.new(0.9, 0.16, 0.16),
		at(0.2, -0.55, 0.3) * CFrame.Angles(0, 0, math.rad(20)),
		COL.brass,
		MAT.Metal
	) -- bolt
end
BUILD.ammo = function(c)
	box(c, Vector3.new(1.4, 0.9, 0.7), COL.olive, MAT.Metal)
	part(c, Vector3.new(1.42, 0.12, 0.72), at(0, 0.4, 0), COL.darkOlive, MAT.Metal)
	part(c, Vector3.new(0.6, 0.1, 0.12), at(0, 0.53, 0), COL.black)
	part(c, Vector3.new(0.7, 0.25, 0.02), at(0, 0, -0.36), COL.amber) -- stencil
end
BUILD.attachment = function(c)
	cyl(c, 0.22, 1.2, CFrame.Angles(0, 0, math.rad(90)), COL.dark, MAT.Metal)
	cyl(c, 0.28, 0.3, at(-0.5, 0, 0) * CFrame.Angles(0, 0, math.rad(90)), COL.dark, MAT.Metal)
	cyl(c, 0.2, 0.02, at(-0.66, 0, 0) * CFrame.Angles(0, 0, math.rad(90)), COL.blue, MAT.Glass, 0.2)
	part(c, Vector3.new(0.5, 0.2, 0.3), at(0.05, -0.28, 0), COL.black, MAT.Metal)
end
BUILD.meal = function(c)
	part(c, Vector3.new(1.6, 0.1, 1.1), CFrame.new(), COL.steel, MAT.Metal)
	part(
		c,
		Vector3.new(0.6, 0.3, 0.6),
		at(-0.35, 0.18, 0),
		rgb(150, 100, 60),
		MAT.SmoothPlastic,
		Enum.PartType.Ball
	)
	part(c, Vector3.new(0.5, 0.15, 0.4), at(0.4, 0.12, 0.15), rgb(210, 190, 120))
	cyl(c, 0.15, 0.45, at(0.45, 0.25, -0.3), COL.white)
end
BUILD.crate = function(c)
	box(c, Vector3.new(1.1, 1.1, 1.1), COL.wood, MAT.Wood)
	for _, y in { -0.4, 0.4 } do
		part(c, Vector3.new(1.14, 0.14, 1.14), at(0, y, 0), COL.wood:Lerp(COL.black, 0.3), MAT.Wood)
	end
end

-- Phase E41 vehicle supply crates (Config/Supplies): carried in the hand and shown in the Garage. Each well under
-- the 40-part prop budget.
BUILD.FUEL_CAN = function(c) -- jerry can
	box(c, Vector3.new(1.3, 1.6, 0.6), COL.red, MAT.Metal)
	part(c, Vector3.new(1.32, 0.12, 0.62), at(0, 0.3, 0), rgb(140, 28, 28), MAT.Metal) -- pressed rib
	part(c, Vector3.new(0.9, 0.16, 0.24), at(-0.1, 0.95, 0), COL.dark, MAT.Metal) -- handle
	cyl(c, 0.12, 0.3, at(0.45, 0.95, 0) * CFrame.Angles(0, 0, math.rad(-30)), COL.steel, MAT.Metal) -- spout
end
BUILD.FUEL_DRUM = function(c)
	cyl(c, 0.75, 1.9, CFrame.new(), COL.blue, MAT.Metal)
	for _, y in { -0.55, 0.55 } do
		cyl(c, 0.78, 0.1, at(0, y, 0), rgb(48, 98, 150), MAT.Metal) -- rolling hoops
	end
	cyl(c, 0.12, 0.08, at(0.35, 0.98, 0), COL.steel, MAT.Metal) -- cap
	cyl(c, 0.6, 0.5, at(0, 0, 0), COL.amber, MAT.SmoothPlastic) -- hazard band
end
BUILD.MG_BELTS = function(c) -- ammo can with a belt
	box(c, Vector3.new(1.4, 0.9, 0.7), COL.olive, MAT.Metal)
	part(c, Vector3.new(1.42, 0.1, 0.72), at(0, 0.4, 0), COL.darkOlive, MAT.Metal) -- lid
	part(c, Vector3.new(0.6, 0.1, 0.16), at(0, 0.52, 0), COL.black) -- handle
	for i = 0, 4 do
		part(c, Vector3.new(0.1, 0.3, 0.1), at(-0.4 + i * 0.2, 0.62, 0.38), COL.brass, MAT.Metal) -- belt rounds
	end
end
BUILD.SHELL_CRATE = function(c)
	box(c, Vector3.new(1.8, 0.9, 1.0), COL.wood, MAT.Wood)
	part(c, Vector3.new(1.84, 0.14, 1.04), at(0, 0.3, 0), COL.wood:Lerp(COL.black, 0.3), MAT.Wood)
	for _, x in { -0.5, 0, 0.5 } do -- shell noses poking out of the open lid
		cyl(c, 0.16, 0.5, at(x, 0.55, 0), COL.brass, MAT.Metal)
	end
	part(c, Vector3.new(0.5, 0.2, 0.04), at(0, -0.05, 0.52), COL.amber) -- stencil plate
end
BUILD.ROCKET_POD = function(c)
	box(c, Vector3.new(0.9, 0.9, 1.8), COL.steel, MAT.Metal)
	for _, x in { -0.22, 0.22 } do
		for _, y in { -0.22, 0.22 } do
			cyl(c, 0.14, 0.12, at(x, y, 0.9) * CFrame.Angles(math.rad(90), 0, 0), COL.black) -- tube mouths
		end
	end
	part(c, Vector3.new(0.92, 0.12, 0.6), at(0, 0.3, -0.5), COL.red) -- warning band
end

-- 3D preview for a shop offer / item. Returns nil for things with their own models (weapons: use Prefabs).
function M.forItem(kind: string, id: string, cosmetic: any?): Model?
	if kind == "cosmetic" and cosmetic then
		-- shown on a mannequin bust so the gear reads at a glance
		local col = Color3.fromRGB(cosmetic.color[1], cosmetic.color[2], cosmetic.color[3])
		local c = newModel("Preview_" .. id)
		local white = rgb(205, 205, 198)
		part(c, Vector3.new(2, 2, 1), at(0, 0, 0), white)
		part(c, Vector3.new(1.2, 1.2, 1.2), at(0, 1.6, 0), white)
		part(c, Vector3.new(0.5, 0.2, 0.5), at(0, 1.05, 0), white)
		local gear = cosmetic.slot == "helmet" and M.helmet(col) or M.vest(col)
		gear:PivotTo(CFrame.new(0, cosmetic.slot == "helmet" and 1.6 or 0, 0))
		for _, d in gear:GetChildren() do
			d.Parent = c.model
		end
		return c.model
	end
	local builder = BUILD[id] or BUILD[kind] or (kind == "item" and BUILD.crate) or nil
	if not builder then
		return nil
	end
	local c = newModel("Preview_" .. id)
	builder(c)
	return c.model
end

return M
