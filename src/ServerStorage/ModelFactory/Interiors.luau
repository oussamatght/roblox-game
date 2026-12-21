--!strict
-- Phase E6a furniture pieces for building interiors. Each piece: (parent, cf) -> Model, origin on the floor, back on
-- local -Z, 2-6 parts (interiors are many; keep the part budget low). Procedural only, no asset ids.
local Palette = require(script.Parent.Palette)
local B = require(script.Parent.Build)
local Kits = require(script.Parent.Kits)
local C, M = Palette.Color, Palette.Mat

local I = {}

local function V(x: number, y: number, z: number)
	return Vector3.new(x, y, z)
end
local function at(cf: CFrame, x: number, y: number, z: number)
	return cf * CFrame.new(x, y, z)
end
local function piece(parent: Instance, name: string)
	return B.model(parent, name, "INT_" .. string.upper(name))
end

function I.desk(parent: Instance, cf: CFrame)
	local m = piece(parent, "Desk")
	local top = B.part(m, V(5, 0.3, 2.6), at(cf, 0, 2.6, -1.4), { color = C.Wood, mat = M.Wood })
	B.part(m, V(0.4, 2.45, 2.4), at(cf, -2.2, 1.22, -1.4), { color = C.DarkSteel, mat = M.Metal })
	B.part(m, V(1.6, 2.45, 2.4), at(cf, 1.6, 1.22, -1.4), { color = C.DarkSteel, mat = M.Metal })
	B.part(
		m,
		V(1.6, 1.1, 0.2),
		at(cf, -0.6, 3.35, -2.3),
		{ name = "Monitor", color = C.Black, mat = M.Plastic }
	)
	B.part(m, V(1.8, 0.25, 1.8), at(cf, 0, 1.5, 0.6), { name = "Chair", color = C.Black, mat = M.Fabric })
	return B.finish(m, top, { "Prop" })
end

function I.table(parent: Instance, cf: CFrame)
	local m = piece(parent, "Table")
	local top = B.part(m, V(5, 0.3, 3.4), at(cf, 0, 2.6, 0), { color = C.Wood, mat = M.Wood })
	B.part(m, V(0.6, 2.45, 0.6), at(cf, 0, 1.22, 0), { color = C.DarkSteel, mat = M.Metal })
	for _, x in { -1.6, 1.6 } do
		B.part(m, V(1.4, 1.5, 1.4), at(cf, x, 0.75, 2.4), { name = "Chair", color = C.Rust, mat = M.Wood })
	end
	return B.finish(m, top, { "Prop" })
end

function I.sofa(parent: Instance, cf: CFrame)
	local m = piece(parent, "Sofa")
	local seat = B.part(m, V(6, 1.4, 2.6), at(cf, 0, 0.7, -2), { color = C.DarkOlive, mat = M.Fabric })
	B.part(m, V(6, 2, 0.8), at(cf, 0, 1.8, -3.1), { color = C.DarkOlive, mat = M.Fabric })
	B.part(m, V(0.8, 1.2, 2.6), at(cf, -2.8, 1.8, -2), { color = C.DarkOlive, mat = M.Fabric })
	B.part(m, V(0.8, 1.2, 2.6), at(cf, 2.8, 1.8, -2), { color = C.DarkOlive, mat = M.Fabric })
	return B.finish(m, seat, { "Prop" })
end

function I.cabinet(parent: Instance, cf: CFrame)
	local m = piece(parent, "Cabinet")
	local body = B.part(m, V(3, 5, 2), at(cf, 0, 2.5, -3), { color = C.Steel, mat = M.Metal })
	for i = 0, 2 do
		B.part(m, V(1, 0.2, 0.1), at(cf, 0, 1.2 + i * 1.6, -1.95), { color = C.DarkSteel, mat = M.Metal })
	end
	return B.finish(m, body, { "Prop" })
end

function I.locker(parent: Instance, cf: CFrame)
	local m = piece(parent, "Locker")
	local body = B.part(m, V(4.5, 7, 1.8), at(cf, 0, 3.5, -3.1), { color = C.DarkOlive, mat = M.Metal })
	for _, x in { -1.5, 0, 1.5 } do
		B.part(m, V(1.3, 6.4, 0.1), at(cf, x, 3.5, -2.15), { color = C.Olive, mat = M.Metal })
	end
	return B.finish(m, body, { "Prop" })
end

function I.counter(parent: Instance, cf: CFrame)
	local m = piece(parent, "Counter")
	local body = B.part(m, V(7, 3.4, 2.2), at(cf, 0, 1.7, -1), { color = C.Khaki, mat = M.Wood })
	B.part(m, V(7.4, 0.3, 2.6), at(cf, 0, 3.55, -1), { color = C.DarkSteel, mat = M.Metal })
	B.part(m, V(1.4, 1, 1.2), at(cf, -2, 4.2, -1), { name = "Register", color = C.Black, mat = M.Plastic })
	return B.finish(m, body, { "Prop" })
end

-- shop shelving / storage rack (free-standing, open on both sides)
function I.rack(parent: Instance, cf: CFrame)
	local m = piece(parent, "Rack")
	local base = B.part(m, V(7, 0.3, 2.4), at(cf, 0, 0.3, 0), { color = C.Steel, mat = M.Metal })
	for i = 1, 3 do
		B.part(m, V(7, 0.25, 2.4), at(cf, 0, 0.3 + i * 1.9, 0), { color = C.Steel, mat = M.Metal })
	end
	B.part(m, V(0.3, 6.2, 2.4), at(cf, -3.35, 3.1, 0), { color = C.DarkSteel, mat = M.Metal })
	B.part(m, V(0.3, 6.2, 2.4), at(cf, 3.35, 3.1, 0), { color = C.DarkSteel, mat = M.Metal })
	return B.finish(m, base, { "Prop" })
end

function I.workbench(parent: Instance, cf: CFrame)
	local m = piece(parent, "Workbench")
	local top = B.part(m, V(6, 0.5, 2.6), at(cf, 0, 3, -2.2), { color = C.Wood, mat = M.Wood })
	B.part(m, V(5.6, 2.75, 2.2), at(cf, 0, 1.37, -2.2), { color = C.DarkSteel, mat = M.Metal })
	B.part(m, V(1.2, 0.8, 0.8), at(cf, 1.8, 3.65, -2.2), { name = "Vise", color = C.Red, mat = M.Metal })
	B.part(m, V(6, 3, 0.2), at(cf, 0, 5, -3.4), { name = "Pegboard", color = C.Khaki, mat = M.Wood })
	return B.finish(m, top, { "Prop" })
end

function I.machine(parent: Instance, cf: CFrame)
	local m = piece(parent, "Machine")
	local body = B.part(m, V(5, 4.5, 4), at(cf, 0, 2.25, -1.5), { color = C.Olive, mat = M.Metal })
	B.part(m, V(2, 2, 2), at(cf, 0, 5.5, -1.5), { color = C.DarkSteel, mat = M.Metal })
	B.part(
		m,
		V(1.2, 0.6, 0.2),
		at(cf, 1.4, 3.2, 0.55),
		{ name = "Lamp", color = C.Amber, mat = M.Neon, canCollide = false }
	)
	B.part(m, V(5.4, 0.3, 4.4), at(cf, 0, 0.15, -1.5), { color = C.Amber, mat = M.Plastic })
	return B.finish(m, body, { "Prop" })
end

function I.crateStack(parent: Instance, cf: CFrame)
	local m = piece(parent, "CrateStack")
	local a = B.part(m, V(3, 3, 3), at(cf, -1.6, 1.5, -1.5), { color = C.Wood, mat = M.Wood })
	B.part(m, V(3, 3, 3), at(cf, 1.6, 1.5, -1.5), { color = C.Wood, mat = M.Wood })
	B.part(m, V(3, 3, 3), at(cf, 0, 4.5, -1.5) * CFrame.Angles(0, 0.3, 0), { color = C.Khaki, mat = M.Wood })
	return B.finish(m, a, { "Prop" })
end

function I.bench(parent: Instance, cf: CFrame)
	local m = piece(parent, "Bench")
	local seat = B.part(m, V(7, 0.4, 1.8), at(cf, 0, 1.6, -2), { color = C.Wood, mat = M.Wood })
	B.part(m, V(7, 1.6, 0.3), at(cf, 0, 2.6, -2.8), { color = C.Wood, mat = M.Wood })
	for _, x in { -3, 3 } do
		B.part(m, V(0.4, 1.4, 1.6), at(cf, x, 0.7, -2), { color = C.DarkSteel, mat = M.Metal })
	end
	return B.finish(m, seat, { "Prop" })
end

function I.stove(parent: Instance, cf: CFrame)
	local m = piece(parent, "Stove")
	local body = B.part(m, V(3, 3, 2.6), at(cf, 0, 1.5, -2.5), { color = C.Black, mat = M.Metal })
	B.part(m, V(0.8, 6, 0.8), at(cf, 0, 6, -3.2), { name = "Flue", color = C.DarkSteel, mat = M.Metal })
	B.part(
		m,
		V(1.6, 0.8, 0.1),
		at(cf, 0, 1.2, -1.2),
		{ name = "Fire", color = C.Amber, mat = M.Neon, canCollide = false }
	)
	return B.finish(m, body, { "Prop" })
end

-- Kits.bed and Kits.shelf already exist (hospital bed, wall shelf); reuse them so both look the same everywhere.
function I.bed(parent: Instance, cf: CFrame)
	return Kits.bed(parent, cf * CFrame.new(0, 0, -0.5))
end

function I.shelf(parent: Instance, cf: CFrame)
	return Kits.shelf(parent, cf * CFrame.new(0, 0, -3.2))
end

function I.build(parent: Instance, name: string, cf: CFrame): Model?
	local f = (I :: any)[name]
	if type(f) ~= "function" or name == "build" then
		return nil
	end
	return f(parent, cf)
end

return I
