--!strict
-- Market Row stalls (Phase E3): striped canopy stall with counter, header board, hanging lamp and real 3D goods on
-- display (built from Shared.Models.ItemModels, anchored). Front of the stall = local -Z. ~45-60 parts per stall.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Palette = require(script.Parent.Palette)
local B = require(script.Parent.Build)
local Kits = require(script.Parent.Kits)
local ItemModels = require(ReplicatedStorage.Shared.Models.ItemModels)
local C, M = Palette.Color, Palette.Mat

local Market = {}

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- place a procedural item/gear model as an anchored display piece
local function display(parent: Instance, model: Model?, cf: CFrame, scale: number?)
	if not model then
		return
	end
	if scale and scale ~= 1 then
		model:ScaleTo(scale)
	end
	model:PivotTo(cf)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	model.Parent = parent
end

local GOODS: { [string]: (Model, CFrame) -> () } = {
	Trader = function(m, cf)
		local ids = { "MEDKIT", "WATER", "CANNED_FOOD", "BATTERY", "BANDAGE", "CHEMICALS" }
		for i, id in ids do
			display(
				m,
				ItemModels.forItem("item", id),
				cf * CFrame.new(-4 + (i - 1) * 1.6, 3.75, -2.2) * CFrame.Angles(0, math.rad(20 * i), 0),
				0.8
			)
		end
		Kits.crate(m, cf * CFrame.new(4.2, 0.4, 2.4), 2.2)
		Kits.crate(m, cf * CFrame.new(-4.4, 0.4, 2.6), 2)
	end,
	Outfitter = function(m, cf)
		-- two mannequin torsos wearing the gear
		for i, x in { -3, 3 } do
			local stand = cf * CFrame.new(x, 0.4, 1.6)
			B.part(m, V(0.3, 3.2, 0.3), stand * CFrame.new(0, 1.6, 0), { color = C.DarkSteel, mat = M.Metal })
			B.part(
				m,
				V(1.8, 2, 0.9),
				stand * CFrame.new(0, 4.2, 0),
				{ name = "Mannequin", color = C.White, mat = M.Plastic }
			)
			B.part(m, V(1.1, 1.1, 1.1), stand * CFrame.new(0, 5.8, 0), { color = C.White, mat = M.Plastic })
			local colors = { Color3.fromRGB(176, 150, 104), Color3.fromRGB(28, 30, 34) }
			display(m, ItemModels.vest(colors[i]), stand * CFrame.new(0, 4.2, 0))
			display(m, ItemModels.helmet(colors[3 - i]), stand * CFrame.new(0, 5.8, 0), 0.92)
		end
		display(m, ItemModels.helmet(Color3.fromRGB(75, 83, 32)), cf * CFrame.new(0, 3.85, -2.2), 0.9)
	end,
	Warehouse = function(m, cf)
		for i = 0, 2 do
			for j = 0, 1 do
				Kits.crate(m, cf * CFrame.new(-3.6 + i * 3.6, 0.4 + j * 2.5, 2.4), 2.4)
			end
		end
		display(m, ItemModels.forItem("ammo", "ammo"), cf * CFrame.new(-2, 3.75, -2.2), 0.9)
		display(m, ItemModels.forItem("item", "REPAIR_KIT"), cf * CFrame.new(2, 3.75, -2.2), 0.9)
		-- clipboard ledger
		B.part(m, V(1, 0.05, 1.3), cf * CFrame.new(0, 3.62, -2.3), { color = C.White, mat = M.Plastic })
	end,
}

function Market.stall(parent: Instance, cf: CFrame, kind: string, color: Color3, signKey: string): Model
	local m = B.model(parent, "Stall_" .. kind, "PROP_STALL")
	local floor =
		B.part(m, V(13, 0.4, 9), cf * CFrame.new(0, 0.2, 0), { name = "Floor", color = C.Wood, mat = M.Wood })
	-- posts
	for _, x in { -6, 6 } do
		for _, z in { -4, 4 } do
			B.part(m, V(0.5, 9.4, 0.5), cf * CFrame.new(x, 4.9, z), { color = C.DarkSteel, mat = M.Metal })
		end
	end
	-- back cloth wall + side half walls
	B.part(
		m,
		V(12, 7, 0.25),
		cf * CFrame.new(0, 3.9, 4.1),
		{ color = color:Lerp(C.Black, 0.35), mat = M.Fabric }
	)
	for _, x in { -6.1, 6.1 } do
		B.part(m, V(0.25, 3, 8), cf * CFrame.new(x, 1.9, 0), { color = C.Wood, mat = M.Wood })
	end
	-- counter: body, top slab, colour band
	B.part(
		m,
		V(11, 3, 1.6),
		cf * CFrame.new(0, 1.9, -2.2),
		{ name = "Counter", color = C.Wood, mat = M.Wood }
	)
	B.part(m, V(11.4, 0.25, 2), cf * CFrame.new(0, 3.5, -2.2), { color = C.DarkSteel, mat = M.Metal })
	B.part(
		m,
		V(11.05, 0.45, 0.1),
		cf * CFrame.new(0, 2.6, -3.03),
		{ color = color, mat = M.Plastic, canCollide = false }
	)
	-- striped, sloped canopy (higher at the back)
	local stripes = 6
	for i = 0, stripes - 1 do
		local x = -6.5 + (i + 0.5) * (13 / stripes)
		B.part(
			m,
			V(13 / stripes, 0.2, 10.2),
			cf * CFrame.new(x, 9.4, 0) * CFrame.Angles(math.rad(-10), 0, 0),
			{
				color = i % 2 == 0 and color or C.White,
				mat = M.Fabric,
				canCollide = false,
			}
		)
	end
	-- scalloped front valance
	for i = 0, 5 do
		B.wedge(
			m,
			V(0.15, 0.7, 2.1),
			cf * CFrame.new(-5.4 + i * 2.17, 8.2, -5.05) * CFrame.Angles(0, math.rad(90), math.rad(180)),
			{
				color = i % 2 == 0 and color or C.White,
				mat = M.Fabric,
			}
		)
	end
	-- header board (text drawn by the client's ZoneLabel renderer)
	local board = B.part(
		m,
		V(9, 1.5, 0.25),
		cf * CFrame.new(0, 7.3, -4.4),
		{ name = "Header", color = C.DarkOlive, mat = M.Metal, canCollide = false }
	)
	board:SetAttribute("LocKey", signKey)
	board:SetAttribute("Surface", true)
	CollectionService:AddTag(board, "ZoneLabel")
	-- hanging work lamp
	B.part(m, V(0.08, 1.2, 0.08), cf * CFrame.new(0, 8.4, 0), { color = C.Black, canCollide = false })
	local bulb = B.part(
		m,
		V(0.6, 0.4, 0.6),
		cf * CFrame.new(0, 7.7, 0),
		{ name = "Bulb", color = Color3.fromRGB(255, 214, 150), mat = M.Neon, canCollide = false }
	)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 200, 140), 18, 1.4, false
	light.Parent = bulb
	CollectionService:AddTag(bulb, "NightLight")
	local goods = GOODS[kind]
	if goods then
		goods(m, cf)
	end
	return B.finish(m, floor, { "Prop" })
end

return Market
