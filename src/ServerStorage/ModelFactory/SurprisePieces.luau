--!strict
-- Phase E63: the things you carry to a surprise that is missing something (Config/Surprises, kind "gather"): a rocket
-- fuel drum, a power cell, a gun shell. The PrimaryPart carries the prompt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes = require(ReplicatedStorage.Shared.Models.Shapes)
local Kit = require(script.Parent.SurpriseKit)
local part, pole, bar, v, rgb = Shapes.part, Shapes.pole, Shapes.bar, Shapes.v, Shapes.rgb
local P = {}

local M = Enum.Material
local DARK, STEEL, AMBER, RED = rgb(44, 46, 50), rgb(104, 110, 116), rgb(255, 176, 60), rgb(166, 36, 34)

local build: { [string]: (Model) -> () } = {}

build.fuel = function(m)
	pole(m, 0.95, 2.6, v(0, 0.2, 0), RED, M.Metal, { solid = true })
	for _, y in { 0.2, 1.4, 2.6 } do
		pole(m, 1.02, 0.18, v(0, y, 0), DARK, M.Metal, { solid = false })
	end
	pole(m, 0.3, 0.5, v(0.4, 2.8, 0), STEEL, M.Metal, { solid = false })
	bar(m, v(-0.6, 2.8, 0), v(-0.6, 3.5, 0), 0.14, STEEL, M.Metal)
	bar(m, v(0.6, 2.8, 0), v(0.6, 3.5, 0), 0.14, STEEL, M.Metal)
	bar(m, v(-0.6, 3.5, 0), v(0.6, 3.5, 0), 0.18, STEEL, M.Metal)
	part(
		m,
		v(0.9, 0.9, 0.08),
		v(0, 1.95, -0.97),
		AMBER,
		M.SmoothPlastic,
		{ rot = v(0, 0, 45), solid = false }
	)
	part(m, v(1.1, 0.12, 0.1), v(0, 0.8, -1), AMBER, M.Neon, { solid = false, light = { 12, 1.1 } })
end

build.cell = function(m)
	part(m, v(2, 0.5, 2), v(0, 0.35, 0), DARK, M.Metal, { solid = true })
	part(m, v(2, 0.5, 2), v(0, 2.75, 0), DARK, M.Metal, { solid = false })
	pole(m, 0.7, 2, v(0, 0.55, 0), rgb(90, 200, 255), M.Neon, { solid = false, light = { 14, 1.3 } })
	pole(m, 0.82, 2, v(0, 0.55, 0), rgb(190, 230, 250), M.Glass, { solid = false, alpha = 0.6 })
	for _, x in { -0.85, 0.85 } do
		for _, z in { -0.85, 0.85 } do
			bar(m, v(x, 0.5, z), v(x, 2.6, z), 0.2, STEEL, M.Metal)
		end
	end
	bar(m, v(-0.7, 3.4, 0), v(0.7, 3.4, 0), 0.2, STEEL, M.Metal)
	bar(m, v(-0.7, 2.9, 0), v(-0.7, 3.4, 0), 0.16, STEEL, M.Metal)
	bar(m, v(0.7, 2.9, 0), v(0.7, 3.4, 0), 0.16, STEEL, M.Metal)
end

build.shell = function(m)
	part(m, v(2.4, 0.3, 2.4), v(0, 0.15, 0), rgb(104, 76, 50), M.WoodPlanks, { solid = true })
	pole(m, 0.85, 2.4, v(0, 0.3, 0), rgb(176, 132, 62), M.Metal, { solid = true })
	pole(m, 0.92, 0.2, v(0, 0.3, 0), rgb(120, 86, 40), M.Metal, { solid = false })
	pole(m, 0.8, 1, v(0, 2.7, 0), rgb(76, 84, 60), M.Metal, { solid = false })
	pole(m, 0.6, 0.6, v(0, 3.7, 0), rgb(76, 84, 60), M.Metal, { solid = false })
	pole(m, 0.32, 0.5, v(0, 4.3, 0), RED, M.Metal, { solid = false })
	pole(m, 0.83, 0.16, v(0, 3, 0), AMBER, M.Neon, { solid = false, light = { 12, 1.1 } })
	Kit.chain(
		m,
		{ v(-1.1, 0.3, 0.6), v(-0.6, 1.5, 0.95), v(0.6, 1.5, 0.95), v(1.1, 0.3, 0.6) },
		0.08,
		0.08,
		DARK,
		M.Metal
	)
end

function P.kinds(): { string }
	return { "fuel", "cell", "shell" }
end

function P.build(kind: string): Model
	local m = Instance.new("Model")
	m.Name = "Piece_" .. kind
	local grip = part(
		m,
		v(2.6, 3.6, 2.6),
		v(0, 1.8, 0),
		AMBER,
		M.SmoothPlastic,
		{ name = "Grip", alpha = 1, solid = false }
	)
	grip.PivotOffset = CFrame.new(0, -1.8, 0)
	m.PrimaryPart = grip
	build[kind](m)
	return m
end

return P
