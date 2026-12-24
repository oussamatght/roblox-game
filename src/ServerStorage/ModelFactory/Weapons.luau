--!strict
-- Procedural weapon models. Build(id, cfg) -> Model. Forward (muzzle) = -Z, origin at the grip.
-- If cfg.meshId is set, a MeshPart is used instead (art swap without code changes).
local ServerStorage = game:GetService("ServerStorage")
local MeshTint = require(game:GetService("ReplicatedStorage").Shared.Util.MeshTint)
local Palette = require(script.Parent.Palette)
local B = require(script.Parent.Build)
local C, M = Palette.Color, Palette.Mat

local W = {}

local function at(x: number, y: number, z: number)
	return CFrame.new(x, y, z)
end

local function px(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	name: string?
)
	return B.part(
		parent,
		size,
		cf,
		{ name = name or "Part", color = color, mat = mat or M.Metal, canCollide = false, canQuery = false }
	)
end

-- Detailed silhouette builders. Forward (muzzle) = -Z, +Y up, origin at the grip. All values are studs and fictional.
-- Each builder returns (receiver, muzzleCFramePosition). Part budget per gun: <= 45 (viewmodel budget is 150).
type Ctx = { m: Model, accent: Color3 }

local function box(
	c: Ctx,
	name: string,
	sx: number,
	sy: number,
	sz: number,
	x: number,
	y: number,
	z: number,
	color: Color3,
	mat: Enum.Material?,
	rx: number?
): BasePart
	local cf = CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), 0, 0)
	return px(c.m, Vector3.new(sx, sy, sz), cf, color, mat or M.Metal, name)
end

-- cylinder along Z (barrels, tubes, suppressors, scopes)
local function tube(
	c: Ctx,
	name: string,
	r: number,
	len: number,
	x: number,
	y: number,
	z: number,
	color: Color3,
	mat: Enum.Material?
): BasePart
	local p =
		B.part(c.m, Vector3.new(len, r * 2, r * 2), CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(90), 0), {
			name = name,
			shape = Enum.PartType.Cylinder,
			color = color,
			mat = mat or M.Metal,
			canCollide = false,
			canQuery = false,
		})
	return p
end

local function wedge(
	c: Ctx,
	name: string,
	sx: number,
	sy: number,
	sz: number,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?
): BasePart
	local w =
		B.wedge(c.m, Vector3.new(sx, sy, sz), cf, { name = name, color = color, mat = mat or M.Plastic })
	w.CanCollide = false
	w.CanQuery = false
	return w
end

local function finishGun(c: Ctx, recv: BasePart, muzzleZ: number, muzzleY: number): BasePart
	local rp = recv.Position
	B.attachment(recv, "Muzzle", Vector3.new(0, muzzleY - rp.Y, muzzleZ - rp.Z))
	B.attachment(recv, "EjectPort", Vector3.new(0.2, 0.1, 0))
	B.attachment(recv, "Optic", Vector3.new(0, 0.3, 0))
	B.attachment(recv, "UnderRail", Vector3.new(0, -0.3, -1.2))
	return recv
end

local function rifleAR(
	c: Ctx,
	carbine: boolean
): BasePart -- "AR-4" silhouette: flat-top upper, tube handguard, tube stock
	local K, D, S = C.Black, C.DarkSteel, C.Steel
	local hg = carbine and 1.1 or 1.5
	local recv = box(c, "Receiver", 0.38, 0.38, 1.5, 0, 0.42, -0.55, D)
	box(c, "Lower", 0.36, 0.42, 1.0, 0, 0.05, -0.15, D)
	box(c, "Rail", 0.2, 0.08, 1.5, 0, 0.67, -0.55, S)
	box(c, "ChargingHandle", 0.16, 0.08, 0.22, 0, 0.62, 0.3, K)
	box(c, "EjectCover", 0.05, 0.16, 0.4, 0.2, 0.42, -0.3, S)
	tube(c, "Handguard", 0.21, hg, 0, 0.4, -1.3 - hg / 2, K, M.Plastic)
	box(c, "HandguardRail", 0.12, 0.07, hg, 0, 0.66, -1.3 - hg / 2, S)
	box(c, "HandguardRailBottom", 0.12, 0.07, hg * 0.7, 0, 0.14, -1.3 - hg / 2, S)
	local bz = -1.3 - hg
	tube(c, "Barrel", 0.07, 0.8, 0, 0.4, bz - 0.4, D)
	tube(c, "FlashHider", 0.1, 0.35, 0, 0.4, bz - 0.97, K)
	box(c, "FrontSight", 0.07, 0.3, 0.1, 0, 0.8, bz + 0.1, S)
	box(c, "RearSight", 0.1, 0.18, 0.12, 0, 0.78, 0.1, S)
	wedge(
		c,
		"Grip",
		0.3,
		0.72,
		0.34,
		CFrame.new(0, -0.45, 0.35) * CFrame.Angles(0, math.rad(180), math.rad(0)),
		K
	)
	box(c, "TriggerGuard", 0.05, 0.08, 0.55, 0, -0.2, -0.3, D)
	box(c, "Trigger", 0.04, 0.2, 0.06, 0, -0.1, -0.22, S, M.Metal, 20)
	box(c, "Magazine", 0.3, 1.0, 0.42, 0, -0.5, -0.75, D, M.Metal, 10)
	box(c, "MagBase", 0.32, 0.08, 0.44, 0, -1.02, -0.8, c.accent, M.Metal, 10)
	tube(c, "BufferTube", 0.11, 0.9, 0, 0.36, 0.95, K)
	box(c, "Stock", 0.28, 0.55, 0.9, 0, 0.12, 1.55, K, M.Plastic)
	box(c, "StockPad", 0.3, 0.62, 0.1, 0, 0.1, 2.05, S, M.Plastic)
	return finishGun(c, recv, bz - 1.15, 0.4)
end

local function rifleAK(
	c: Ctx
): BasePart -- "AKR-74" silhouette: stamped receiver, curved mag, wood furniture, gas tube
	local K, D, S, WD = C.Black, C.DarkSteel, C.Steel, C.Wood
	local recv = box(c, "Receiver", 0.38, 0.5, 1.7, 0, 0.35, -0.6, D)
	box(c, "DustCover", 0.34, 0.12, 1.5, 0, 0.64, -0.6, S)
	box(c, "Lower", 0.36, 0.3, 0.9, 0, 0.0, -0.2, D)
	tube(c, "GasTube", 0.08, 1.0, 0, 0.56, -2.0, S)
	box(c, "GasBlock", 0.16, 0.34, 0.24, 0, 0.42, -2.55, D)
	box(c, "HandguardLower", 0.4, 0.38, 1.1, 0, 0.18, -1.95, WD, M.Wood)
	box(c, "HandguardUpper", 0.34, 0.14, 0.9, 0, 0.48, -1.85, WD, M.Wood)
	tube(c, "Barrel", 0.065, 1.0, 0, 0.35, -3.3, D)
	tube(c, "MuzzleBrake", 0.1, 0.3, 0, 0.35, -3.95, K)
	box(c, "FrontSightTower", 0.08, 0.38, 0.14, 0, 0.64, -3.5, S)
	box(c, "RearSight", 0.14, 0.16, 0.3, 0, 0.78, -0.05, S)
	wedge(
		c,
		"Grip",
		0.3,
		0.72,
		0.34,
		CFrame.new(0, -0.4, 0.35) * CFrame.Angles(0, math.rad(180), 0),
		WD,
		M.Wood
	)
	box(c, "TriggerGuard", 0.05, 0.08, 0.55, 0, -0.18, -0.3, D)
	-- banana magazine: two angled segments
	box(c, "MagUpper", 0.28, 0.6, 0.4, 0, -0.38, -0.8, D, M.Metal, 8)
	box(c, "MagLower", 0.28, 0.6, 0.4, 0, -0.88, -1.0, D, M.Metal, 24)
	box(c, "MagBase", 0.3, 0.08, 0.42, 0, -1.18, -1.1, c.accent, M.Metal, 24)
	box(c, "StockTop", 0.3, 0.34, 1.1, 0, 0.3, 1.5, WD, M.Wood, 4)
	box(c, "StockBack", 0.3, 0.62, 0.8, 0, 0.14, 2.1, WD, M.Wood, -4)
	box(c, "StockPad", 0.32, 0.66, 0.08, 0, 0.12, 2.52, K, M.Plastic)
	return finishGun(c, recv, -4.15, 0.35)
end

local function smg(c: Ctx): BasePart -- "SMG-5": boxy receiver, vertical stick mag, short folding stock
	local K, D, S = C.Black, C.DarkSteel, C.Steel
	local recv = box(c, "Receiver", 0.4, 0.5, 1.5, 0, 0.3, -0.5, D)
	box(c, "TopCover", 0.3, 0.1, 1.4, 0, 0.6, -0.5, S)
	box(c, "Shroud", 0.46, 0.46, 0.8, 0, 0.3, -1.65, K, M.Plastic)
	tube(c, "Barrel", 0.07, 0.4, 0, 0.3, -2.25, D)
	tube(c, "Suppressor", 0.12, 0.5, 0, 0.3, -2.7, K)
	box(c, "FrontSight", 0.07, 0.24, 0.08, 0, 0.72, -1.9, S)
	box(c, "RearSight", 0.12, 0.16, 0.1, 0, 0.7, 0.1, S)
	wedge(c, "Grip", 0.3, 0.7, 0.32, CFrame.new(0, -0.45, 0.3) * CFrame.Angles(0, math.rad(180), 0), K)
	box(c, "TriggerGuard", 0.05, 0.08, 0.5, 0, -0.18, -0.3, D)
	box(c, "Magazine", 0.28, 1.2, 0.3, 0, -0.65, -0.75, D, M.Metal, 2)
	box(c, "MagBase", 0.3, 0.07, 0.32, 0, -1.28, -0.75, c.accent, M.Metal)
	box(c, "StockRodL", 0.05, 0.05, 1.0, 0.12, 0.3, 1.3, S)
	box(c, "StockRodR", 0.05, 0.05, 1.0, -0.12, 0.3, 1.3, S)
	box(c, "StockPad", 0.32, 0.55, 0.1, 0, 0.25, 1.85, K, M.Plastic)
	return finishGun(c, recv, -2.95, 0.3)
end

local function pistol(c: Ctx): BasePart -- "Pistol-17": slide + frame
	local K, D, S = C.Black, C.DarkSteel, C.Steel
	local recv = box(c, "Slide", 0.3, 0.34, 1.3, 0, 0.45, -0.45, D)
	box(c, "SlideSerrations", 0.32, 0.2, 0.3, 0, 0.45, 0.05, S)
	box(c, "Frame", 0.28, 0.2, 1.1, 0, 0.18, -0.4, K, M.Plastic)
	tube(c, "Barrel", 0.06, 0.2, 0, 0.45, -1.2, S)
	box(c, "FrontSight", 0.06, 0.12, 0.08, 0, 0.68, -1.0, S)
	box(c, "RearSight", 0.12, 0.1, 0.08, 0, 0.67, 0.15, S)
	wedge(c, "Grip", 0.3, 0.8, 0.4, CFrame.new(0, -0.35, 0.2) * CFrame.Angles(0, math.rad(180), 0), K)
	box(c, "TriggerGuard", 0.05, 0.08, 0.45, 0, 0.0, -0.4, K, M.Plastic)
	box(c, "Trigger", 0.04, 0.16, 0.05, 0, 0.1, -0.3, S, M.Metal, 15)
	box(c, "MagBase", 0.28, 0.08, 0.36, 0, -0.78, 0.25, c.accent, M.Metal)
	return finishGun(c, recv, -1.3, 0.45)
end

local function pump(c: Ctx, auto: boolean): BasePart -- "Pump Shotgun 12": tube magazine, pump forearm
	local K, D, S, WD = C.Black, C.DarkSteel, C.Steel, C.Wood
	local recv = box(c, "Receiver", 0.4, 0.5, 1.2, 0, 0.3, -0.3, D)
	tube(c, "Barrel", 0.13, 2.3, 0, 0.42, -2.0, D)
	tube(c, "MagTube", 0.12, 2.0, 0, 0.08, -1.9, S)
	box(c, "Pump", 0.4, 0.34, 0.9, 0, 0.08, -1.7, auto and K or WD, auto and M.Plastic or M.Wood)
	box(c, "BarrelBand", 0.3, 0.46, 0.1, 0, 0.25, -3.0, K)
	box(c, "Bead", 0.05, 0.1, 0.05, 0, 0.62, -3.1, S)
	box(c, "EjectPort", 0.05, 0.18, 0.4, 0.2, 0.35, -0.2, S)
	wedge(
		c,
		"Grip",
		0.3,
		0.7,
		0.34,
		CFrame.new(0, -0.35, 0.3) * CFrame.Angles(0, math.rad(180), 0),
		auto and K or WD,
		auto and M.Plastic or M.Wood
	)
	box(c, "TriggerGuard", 0.05, 0.08, 0.5, 0, -0.1, -0.15, D)
	box(c, "Stock", 0.3, 0.5, 1.3, 0, 0.18, 1.4, auto and K or WD, auto and M.Plastic or M.Wood, 3)
	box(c, "StockPad", 0.32, 0.6, 0.1, 0, 0.12, 2.1, K, M.Plastic)
	if auto then
		box(c, "Magazine", 0.34, 0.8, 0.6, 0, -0.4, -0.7, K, M.Plastic, 6)
		box(c, "MagBase", 0.36, 0.08, 0.62, 0, -0.8, -0.72, c.accent, M.Metal, 6)
	end
	return finishGun(c, recv, -3.15, 0.42)
end

local function boltRifle(
	c: Ctx,
	scope: number
): BasePart -- "Bolt Rifle SR-1": long barrel, scope, bolt handle
	local K, D, S = C.Black, C.DarkSteel, C.Steel
	local recv = box(c, "Receiver", 0.36, 0.42, 1.4, 0, 0.35, -0.3, D)
	tube(c, "Barrel", 0.085, 2.6, 0, 0.38, -2.3, D)
	tube(c, "MuzzleBrake", 0.12, 0.35, 0, 0.38, -3.7, K)
	box(c, "Chassis", 0.34, 0.34, 1.6, 0, 0.1, -1.7, K, M.Plastic)
	box(c, "BoltHandle", 0.28, 0.08, 0.1, 0.2, 0.42, 0.15, S, M.Metal, 0)
	tube(c, "BoltKnob", 0.07, 0.14, 0.34, 0.42, 0.15, S)
	wedge(c, "Grip", 0.3, 0.72, 0.34, CFrame.new(0, -0.4, 0.3) * CFrame.Angles(0, math.rad(180), 0), K)
	box(c, "TriggerGuard", 0.05, 0.08, 0.5, 0, -0.12, -0.15, D)
	box(c, "Magazine", 0.28, 0.5, 0.5, 0, -0.2, -0.45, D, M.Metal)
	box(c, "StockMain", 0.34, 0.5, 1.5, 0, 0.1, 1.45, K, M.Plastic, 2)
	box(c, "CheekRest", 0.3, 0.2, 0.8, 0, 0.45, 1.3, K, M.Plastic)
	box(c, "StockPad", 0.34, 0.62, 0.1, 0, 0.1, 2.25, S, M.Plastic)
	if scope > 0 then
		box(c, "ScopeMountA", 0.12, 0.3, 0.14, 0, 0.7, -0.6, S)
		box(c, "ScopeMountB", 0.12, 0.3, 0.14, 0, 0.7, 0.2, S)
		tube(c, "ScopeTube", 0.17, scope, 0, 0.98, -0.2, K)
		tube(c, "ScopeObjective", 0.24, 0.3, 0, 0.98, -0.2 - scope / 2, K)
		tube(c, "ScopeEyepiece", 0.2, 0.25, 0, 0.98, -0.2 + scope / 2, K)
		local lens =
			tube(c, "ScopeLens", 0.21, 0.02, 0, 0.98, -0.2 - scope / 2 - 0.16, C.Glow, Enum.Material.Glass)
		lens.Transparency = 0.3
	end
	box(c, "BipodL", 0.05, 0.06, 0.9, 0.2, -0.1, -2.7, S, M.Metal, 0)
	box(c, "BipodR", 0.05, 0.06, 0.9, -0.2, -0.1, -2.7, S, M.Metal, 0)
	return finishGun(c, recv, -3.9, 0.38)
end

local function dmr(c: Ctx): BasePart -- "DMR-14": AR-pattern receiver with long handguard and optic
	local K, S = C.Black, C.Steel
	local recv = rifleAR(c, false)
	tube(c, "ScopeTube", 0.15, 0.9, 0, 0.98, -0.5, K)
	box(c, "ScopeMount", 0.12, 0.28, 0.5, 0, 0.8, -0.5, S)
	tube(c, "ScopeObjective", 0.21, 0.22, 0, 0.98, -0.95, K)
	return recv
end

local function lmg(c: Ctx): BasePart -- "LMG-249": box-fed, heat shield, carry handle, bipod
	local K, D, S = C.Black, C.DarkSteel, C.Steel
	local recv = box(c, "Receiver", 0.42, 0.6, 1.8, 0, 0.35, -0.5, D)
	box(c, "FeedCover", 0.44, 0.14, 0.9, 0, 0.72, -0.4, S)
	box(c, "CarryHandle", 0.1, 0.12, 0.8, 0, 0.98, -0.9, K)
	box(c, "HandleLegA", 0.1, 0.3, 0.1, 0, 0.84, -0.55, K)
	box(c, "HandleLegB", 0.1, 0.3, 0.1, 0, 0.84, -1.25, K)
	box(c, "HeatShield", 0.5, 0.5, 1.2, 0, 0.35, -2.0, K, M.Plastic)
	tube(c, "Barrel", 0.1, 1.3, 0, 0.35, -3.25, D)
	tube(c, "FlashHider", 0.13, 0.3, 0, 0.35, -4.05, K)
	box(c, "FrontSight", 0.08, 0.3, 0.1, 0, 0.8, -3.6, S)
	wedge(c, "Grip", 0.3, 0.72, 0.34, CFrame.new(0, -0.45, 0.4) * CFrame.Angles(0, math.rad(180), 0), K)
	box(c, "TriggerGuard", 0.05, 0.08, 0.55, 0, -0.2, -0.3, D)
	box(c, "AmmoBox", 0.5, 0.8, 0.9, 0, -0.75, -0.7, c.accent, M.Metal)
	box(c, "AmmoBoxLid", 0.46, 0.08, 0.86, 0, -0.32, -0.7, D)
	box(c, "BeltFeed", 0.12, 0.3, 0.3, -0.25, -0.1, -0.5, S, M.Metal, 20)
	box(c, "Stock", 0.34, 0.62, 1.3, 0, 0.15, 1.6, K, M.Plastic)
	box(c, "StockPad", 0.36, 0.7, 0.1, 0, 0.12, 2.3, S, M.Plastic)
	box(c, "BipodL", 0.05, 0.05, 1.0, 0.25, 0.05, -3.0, S)
	box(c, "BipodR", 0.05, 0.05, 1.0, -0.25, 0.05, -3.0, S)
	return finishGun(c, recv, -4.2, 0.35)
end

-- generic fallback for launcher / flare / projector / coil (special weapons)
local SPECIAL: { [string]: any } = {
	launcher = {
		bodyLen = 2.6,
		bodyH = 0.8,
		handguard = 0.4,
		barrelR = 0.35,
		barrelLen = 1.6,
		stockLen = 0.5,
	},
	flare = { bodyLen = 1.2, bodyH = 0.6, handguard = 0, barrelR = 0.25, barrelLen = 0.5, stockLen = 0 },
	projector = {
		bodyLen = 1.8,
		bodyH = 0.7,
		handguard = 0.6,
		barrelR = 0.2,
		barrelLen = 0.8,
		stockLen = 0.5,
	},
	coil = { bodyLen = 1.5, bodyH = 0.6, handguard = 0.4, barrelR = 0.14, barrelLen = 0.9, stockLen = 0.5 },
}

local function special(c: Ctx, p: any): BasePart
	local body, poly, dark = C.DarkSteel, C.Black, C.Steel
	local recv = box(c, "Receiver", 0.5, p.bodyH, p.bodyLen, 0, p.bodyH / 2 - 0.1, -p.bodyLen / 2 + 0.3, body)
	box(c, "Rail", 0.3, 0.12, p.bodyLen * 0.9, 0, p.bodyH, -p.bodyLen / 2 + 0.3, dark)
	wedge(c, "Grip", 0.3, 0.8, 0.36, CFrame.new(0, -0.4, 0.35) * CFrame.Angles(0, math.rad(180), 0), poly)
	local bz = -p.bodyLen + 0.3 - p.handguard
	if p.handguard > 0 then
		box(
			c,
			"Handguard",
			0.5,
			0.5,
			p.handguard,
			0,
			0.25,
			-p.bodyLen + 0.3 - p.handguard / 2 + 0.3,
			poly,
			M.Plastic
		)
	end
	tube(c, "Barrel", p.barrelR, p.barrelLen, 0, 0.3, bz - p.barrelLen / 2, body)
	tube(c, "MuzzleRing", p.barrelR * 1.2, 0.15, 0, 0.3, bz - p.barrelLen, c.accent)
	if p.stockLen > 0 then
		box(c, "Stock", 0.4, 0.6, p.stockLen, 0, 0.15, 0.3 + p.stockLen / 2, poly, M.Plastic)
	end
	box(c, "Magazine", 0.4, 0.7, 0.5, 0, -0.45, -0.6, c.accent)
	return finishGun(c, recv, bz - p.barrelLen, 0.3)
end

-- weapon id -> builder (distinct silhouettes); falls back to cfg.model family
local BY_ID: { [string]: (Ctx) -> BasePart } = {
	VG7 = function(c)
		return rifleAR(c, false)
	end,
	KR47 = rifleAK,
	T9 = function(c)
		return rifleAR(c, true)
	end,
	ARX = function(c)
		return rifleAR(c, true)
	end,
	LW2 = function(c)
		return boltRifle(c, 1.1)
	end,
	NIGHTGLASS = function(c)
		return boltRifle(c, 1.3)
	end,
	H14 = dmr,
	B12 = function(c)
		return pump(c, false)
	end,
	STORMLINE = function(c)
		return pump(c, true)
	end,
	HAILSTORM = function(c)
		return pump(c, true)
	end,
	HAMMERFALL = lmg,
	BULWARK = lmg,
	HORNET = smg,
	SIDEWINDER = smg,
	P9 = pistol,
	MK4 = pistol,
	WHISPER = pistol,
}
local BY_MODEL: { [string]: (Ctx) -> BasePart } = {
	rifle = function(c)
		return rifleAR(c, false)
	end,
	carbine = function(c)
		return rifleAR(c, true)
	end,
	smg = smg,
	pistol = pistol,
	sniper = function(c)
		return boltRifle(c, 1.1)
	end,
	dmr = dmr,
	shotgun = function(c)
		return pump(c, false)
	end,
	lmg = lmg,
	-- Phase E15 arsenal
	ak = rifleAK,
	autoshotgun = function(c)
		return pump(c, true)
	end,
	heavysniper = function(c)
		return boltRifle(c, 1.4)
	end,
}

-- Realistic art: Studio-authored meshes live in ServerStorage/ArtLibrary/Weapons/<Key> (saved in the place file, not in
-- Rojo; see docs/ASSET_SOURCES.md). One mesh per silhouette family. The procedural model stays underneath, invisible,
-- so muzzle / optic attachments and hit logic are unchanged. Missing library entry = procedural model (PLACEHOLDER art).
local ART: { [string]: string } = {
	VG7 = "AR",
	ARX = "AR",
	KR47 = "AK",
	HORNET = "SMG",
	SIDEWINDER = "SMG",
	P9 = "Pistol",
	MK4 = "Pistol",
	WHISPER = "Pistol",
	B12 = "Pump",
	STORMLINE = "AutoShotgun",
	HAILSTORM = "AutoShotgun",
	LW2 = "Sniper",
	NIGHTGLASS = "Sniper",
	H14 = "DMR",
	HAMMERFALL = "LMG",
	BULWARK = "LMG",
	-- Phase E27: own meshes for the weapons whose shape differs most from their family (Studio generate_mesh)
	BULLDOG = "Revolver",
	WARDEN = "Revolver",
	STINGER = "MachinePistol",
	SAWBACK = "CoachGun",
	RIOT8 = "RiotShotgun",
	WARDOG = "RiotShotgun",
	IRONCLAD = "Bullpup",
	GRIZZLY = "BattleRifle",
	T9 = "Carbine",
	SABER = "Carbine",
	SPECTRE = "SuppressedSniper",
	KODIAK = "AntiMateriel",
}

-- E47: melee meshes are modelled upright (tip up, flat side facing Z). `roll` turns them in their own plane until the
-- blade is straight, then they are laid down (tip = -Z); `length` = studs from butt to tip, `grip` = where the hand is
-- (0 butt .. 1 tip); `flip` puts the cutting edge down.
local MELEE_ART: { [string]: { art: string, roll: number, length: number, grip: number, flip: boolean } } = {
	knife = { art = "Knife", roll = 40, length = 2.3, grip = 0.2, flip = false },
	axe = { art = "Axe", roll = 0, length = 3.4, grip = 0.15, flip = false },
	machete = { art = "Machete", roll = -40.6, length = 3.2, grip = 0.15, flip = true },
	baton = { art = "Baton", roll = 0, length = 2.8, grip = 0.17, flip = false },
}

-- Phase E15: weapons without their own entry use their silhouette family's mesh
local ART_BY_MODEL: { [string]: string } = {
	rifle = "AR",
	carbine = "AR",
	ak = "AK",
	smg = "SMG",
	pistol = "Pistol",
	sniper = "Sniper",
	heavysniper = "Sniper",
	dmr = "DMR",
	shotgun = "Pump",
	autoshotgun = "AutoShotgun",
	lmg = "LMG",
	-- E47: the special weapons had no mesh at all
	launcher = "Launcher",
	flare = "Flare",
	projector = "Projector",
	coil = "Coil",
}

-- Phase E15: weapon finishes (Config.Weapons[id].finish): the generated textures are one grey, so a finish
-- tints it; this is what tells the 40 weapons apart at a glance. E47: tinted, not replaced (the detail stays)
local FINISH: { [string]: Color3 } = {
	tan = Color3.fromRGB(150, 128, 92),
	olive = Color3.fromRGB(76, 84, 56),
	grey = Color3.fromRGB(104, 108, 114),
	arctic = Color3.fromRGB(196, 202, 206),
}
W.FINISH = FINISH
local GUNMETAL = Color3.fromRGB(76, 79, 85) -- a gun without its own finish
local ART_GREY = Color3.fromRGB(150, 152, 156) -- average colour of the grey gun textures
local TINT_MAX = 2.2
-- meshes textured in their real colours: never tinted by default
local TRUE_COLOUR = { Pistol = true, Launcher = true, Flare = true, Projector = true, Coil = true }

-- Phase E27: which ArtLibrary mesh a weapon uses (nil = procedural only); used by Weapons27.spec
function W.artKey(id: string, cfg: any): string?
	return cfg.art or ART[id] or ART_BY_MODEL[cfg.model or ""]
end

local function artFor(id: string, cfg: any): Model?
	local lib = ServerStorage:FindFirstChild("ArtLibrary")
	local folder = lib and lib:FindFirstChild("Weapons")
	local key = cfg.art or ART[id] or ART_BY_MODEL[cfg.model or ""]
	local found = key and folder and folder:FindFirstChild(key)
	return if found and found:IsA("Model") then found else nil
end

-- Fit the library mesh to the procedural silhouette: same length along Z (muzzle at -Z), bounding boxes centred.
local function applyArt(m: Model, art: Model)
	local bbCF, bbSize = m:GetBoundingBox()
	local clone = art:Clone()
	-- adopt the gun's orientation (art is authored muzzle = -Z about its own pivot, like the procedural guns)
	clone:PivotTo(m:GetPivot())
	local _, aSize = clone:GetBoundingBox()
	-- fit INSIDE the procedural silhouette: generated meshes are often taller (magazine, optic) than our blockout, and
	-- matching length alone made them fill the screen in first person. Then align centres in X/Z and the top edge in
	-- Y, so the art's sight line sits where the procedural Optic/ADS attachments are.
	local fit = math.min(bbSize.Z / math.max(aSize.Z, 0.01), bbSize.Y / math.max(aSize.Y, 0.01))
	clone:ScaleTo(clone:GetScale() * fit)
	local aCF, aSz = clone:GetBoundingBox()
	local topDelta = (bbCF.Position.Y + bbSize.Y / 2) - (aCF.Position.Y + aSz.Y / 2)
	clone:PivotTo(
		clone:GetPivot()
			+ Vector3.new(bbCF.Position.X - aCF.Position.X, topDelta, bbCF.Position.Z - aCF.Position.Z)
	)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = 1
		end
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = true, false, false, false, true
			d.Name = "ArtMesh"
			d.Parent = m
		end
	end
	clone:Destroy()
	m:SetAttribute("ArtSource", art.Name)
end

-- E47: lay an upright melee mesh along the handle (tip = -Z, hand at the origin)
local function applyMeleeArt(m: Model, kind: string): boolean
	local def = MELEE_ART[kind]
	local lib = ServerStorage:FindFirstChild("ArtLibrary")
	local folder = lib and lib:FindFirstChild("Weapons")
	local art = def and folder and folder:FindFirstChild(def.art)
	local src = art and art:FindFirstChildWhichIsA("MeshPart")
	if not def or not src then
		return false
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = 1
		end
	end
	local p = src:Clone()
	-- a turned blade spans the mesh box's diagonal
	local span = if def.roll == 0 then src.Size.Y else math.sqrt(src.Size.X ^ 2 + src.Size.Y ^ 2)
	p.Size = src.Size * (def.length / span)
	p.Name = "ArtMesh"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = true, false, false, false, true
	p.CFrame = CFrame.new(0, 0, -def.length * (0.5 - def.grip))
		* CFrame.Angles(math.rad(-90), 0, 0) -- up -> -Z
		* CFrame.Angles(0, math.rad(if def.flip then -90 else 90), 0) -- flat side sideways, edge down
		* CFrame.Angles(0, 0, math.rad(def.roll))
	p.Parent = m
	m:SetAttribute("ArtSource", def.art)
	return true
end

local RARITY_ACCENT = {
	Common = C.Steel,
	Uncommon = C.Olive,
	Rare = C.Glow,
	Epic = C.Amber,
	Legendary = C.Red,
}

local EDGE = Color3.fromRGB(196, 202, 208) -- honed edge, brighter than the blade flat

-- E14b (owner: "make the knife realistic"): a fixed-blade combat knife instead of two boxes: rubber grip with finger
-- ridges, steel guard and pommel, a blade with a fuller groove, a bright honed edge and a drop point.
local function combatKnife(m: Model, handle: BasePart)
	for i, z in { -0.24, 0, 0.24 } do
		px(m, Vector3.new(0.23, 0.07, 0.07), at(0, -0.13, z), C.DarkSteel, M.Plastic, "GripRidge" .. i)
	end
	px(m, Vector3.new(0.23, 0.28, 0.1), at(0, 0, 0.47), C.DarkSteel, M.Metal, "Pommel")
	px(m, Vector3.new(0.1, 0.46, 0.07), at(0, -0.03, -0.46), C.Steel, M.Metal, "Guard")
	px(m, Vector3.new(0.045, 0.3, 0.95), at(0, 0.02, -0.97), C.Steel, M.Metal, "Blade")
	px(m, Vector3.new(0.05, 0.05, 0.6), at(0, 0.07, -0.9), C.DarkSteel, M.Metal, "Fuller")
	px(m, Vector3.new(0.03, 0.07, 0.92), at(0, -0.15, -0.98), EDGE, M.Metal, "Edge")
	-- drop point: the spine slopes down to the tip, the edge stays straight
	local tip =
		B.wedge(m, Vector3.new(0.045, 0.3, 0.34), at(0, 0.02, -1.615) * CFrame.Angles(0, math.rad(180), 0), {
			name = "Tip",
			color = C.Steel,
			mat = M.Metal,
		})
	tip.CanCollide, tip.CanQuery = false, false
	handle.Size = Vector3.new(0.2, 0.26, 0.85)
end

local function melee(m: Model, kind: string): BasePart
	local handle = px(m, Vector3.new(0.3, 0.3, 1.0), at(0, 0, 0), C.Black, M.Plastic, "Handle")
	if kind == "knife" then
		combatKnife(m, handle)
	elseif kind == "axe" then
		px(m, Vector3.new(0.25, 0.25, 3.0), at(0, 0, -1.2), C.Wood, M.Wood, "Shaft")
		px(m, Vector3.new(0.2, 1.2, 1.0), at(0, 0.3, -2.6), C.Red, M.Metal, "Head")
	elseif kind == "machete" then
		px(m, Vector3.new(0.08, 0.7, 2.0), at(0, 0.1, -1.4), C.Steel, M.Metal, "Blade")
	else -- baton
		px(m, Vector3.new(0.3, 0.3, 2.2), at(0, 0, -1.0), C.DarkSteel, M.Plastic, "Shaft")
	end
	B.attachment(handle, "Muzzle", Vector3.new(0, 0, -1.5))
	return handle
end

function W.build(id: string, cfg: any): Model
	local m = B.model(nil, id, id)
	local primary: BasePart
	if cfg.kind == "melee" then
		primary = melee(m, string.lower(cfg.model))
		if applyMeleeArt(m, string.lower(cfg.model)) then
			m:SetAttribute("Category", cfg.category)
			m:SetAttribute("Rarity", cfg.rarity)
			return B.finish(m, primary, { "WeaponModel" })
		end
	else
		local ctx: Ctx = { m = m, accent = RARITY_ACCENT[cfg.rarity] or C.Steel }
		local fn = BY_ID[id] or BY_MODEL[cfg.model]
		if fn then
			primary = fn(ctx)
		else
			primary = special(ctx, SPECIAL[cfg.model] or SPECIAL.launcher)
		end
	end
	m:SetAttribute("Category", cfg.category)
	m:SetAttribute("Rarity", cfg.rarity)
	local art = artFor(id, cfg)
	if art then
		-- E14b fix: fit the art in the receiver's frame. Without a PrimaryPart the model's pivot is its FIRST part's
		-- CFrame; for guns whose first part is a barrel cylinder (turned 90 degrees) the art was fitted along the
		-- wrong axis: 13% size and sideways (VG7/T9/ARX, H14, B12, STORMLINE, HAILSTORM).
		m.PrimaryPart = primary
		applyArt(m, art)
		local finish = FINISH[cfg.finish or ""]
		if finish or not TRUE_COLOUR[art.Name] then
			for _, d in m:GetChildren() do
				if d.Name == "ArtMesh" and d:IsA("MeshPart") then
					MeshTint.set(d, MeshTint.ratio(finish or GUNMETAL, ART_GREY, TINT_MAX))
				end
			end
		end
		if finish then
			m:SetAttribute("Finish", cfg.finish)
		end
	else
		m:SetAttribute("Placeholder", true) -- procedural stand-in (docs/KNOWN_ISSUES.md)
		B.artSwap(m, cfg)
	end
	return B.finish(m, primary, { "WeaponModel" })
end

return W
