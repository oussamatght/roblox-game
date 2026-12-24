--!strict
-- Phase E63: helpers of the surprise models (SurprisesLow, SurprisesHigh): moving pieces, rings, balls, tapered chains, the
-- lever that starts a surprise and the lamps that show how far it is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes = require(ReplicatedStorage.Shared.Models.Shapes)
local part, v, rgb = Shapes.part, Shapes.v, Shapes.rgb
local K = {}

local M = Enum.Material
local BALL = Enum.PartType.Ball
local DARK, STEEL, RED = rgb(44, 46, 50), rgb(104, 110, 116), rgb(166, 36, 34)

-- a piece of the model that moves on its own
local function mover(parent: Instance, name: string, anim: string, at: Vector3 | CFrame, n: number?): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Anim", anim)
	m:SetAttribute("At", at)
	if n then
		m:SetAttribute("N", n)
	end
	m.Parent = parent
	return m
end

local function ring(n: number, r: number, fn: (number, number, number, number) -> ()) -- i, x, z, yaw (looks outwards)
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		fn(i, math.sin(a) * r, math.cos(a) * r, math.deg(a))
	end
end

local function ball(
	parent: Instance,
	size: Vector3,
	at: Vector3,
	color: Color3,
	mat: Enum.Material,
	o: any?
): BasePart
	local p = part(parent, size, at, color, mat, o)
	if size.X == size.Y and size.Y == size.Z then
		(p :: Part).Shape = BALL
	else
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	return p
end

-- a rope, root or tentacle: tapered pieces through the points
local function chain(
	parent: Instance,
	pts: { Vector3 },
	r0: number,
	r1: number,
	color: Color3,
	mat: Enum.Material,
	solid: boolean?
)
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local r = r0 + (r1 - r0) * (i - 1) / math.max(1, #pts - 2)
		local p = part(parent, v((b - a).Magnitude + r * 0.7, r * 2, r * 2), (a + b) / 2, color, mat, {
			shape = Enum.PartType.Cylinder,
			solid = solid == true,
		})
		p.CFrame = CFrame.lookAt(
			(a + b) / 2,
			b,
			if math.abs((b - a).Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
		) * CFrame.Angles(0, math.pi / 2, 0)
	end
end

local function lever(m: Instance, at: Vector3, yaw: number?): BasePart
	local rot = v(0, yaw or 0, 0)
	part(m, v(1.6, 2.6, 1.2), at + v(0, 1.3, 0), DARK, M.Metal, { rot = rot })
	part(m, v(1.8, 0.25, 1.4), at + v(0, 2.7, 0), STEEL, M.DiamondPlate, { rot = rot })
	part(m, v(0.2, 1.3, 0.2), at + v(0, 3.4, 0), STEEL, M.Metal, { rot = rot + v(-18, 0, 0) })
	ball(m, v(0.55, 0.55, 0.55), at + v(0, 4.05, 0), RED, M.SmoothPlastic)
	return part(
		m,
		v(2, 3.4, 1.7),
		at + v(0, 1.9, 0),
		RED,
		M.SmoothPlastic,
		{ name = "Lever", alpha = 1, solid = false, rot = rot }
	)
end

local function slot(m: Instance, n: number, size: Vector3, at: Vector3)
	part(m, size, at, rgb(70, 30, 26), M.Glass, { name = "Slot", solid = false }):SetAttribute("N", n)
end

K.mover, K.ring, K.ball, K.chain, K.lever, K.slot = mover, ring, ball, chain, lever, slot

return K
