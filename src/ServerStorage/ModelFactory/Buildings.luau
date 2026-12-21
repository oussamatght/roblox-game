--!strict
-- Enterable modular building: floor slab, 4 walls (door + windows), interior floors w/ stairwell, roof parapet,
-- interior lights and loot/zombie spawn markers. All dimensions in studs; origin = centre of ground footprint.
local Palette = require(script.Parent.Palette)
local B = require(script.Parent.Build)
local Kits = require(script.Parent.Kits)
local Interiors = require(script.Parent.Interiors)
local ShelterLogic = require(game:GetService("ReplicatedStorage").Shared.Logic.Shelter)
local CollectionService = game:GetService("CollectionService")
local C, M = Palette.Color, Palette.Mat

local Buildings = {}

export type Cfg = {
	name: string,
	w: number,
	d: number,
	floors: number?,
	floorH: number?,
	color: Color3?,
	roofColor: Color3?,
	doorSide: string?,
	loot: number?,
	zombies: number?,
	zone: string?,
	locKey: string?,
	rooftop: boolean?,
	safe: boolean?,
	door: any?, -- Config.Shelter.door: hinged front door (Phase E6a)
	interior: any?, -- { pieces = {string}, opts = Config.Shelter.furnish }: furniture (Phase E6a)
}

local FLOOR_T = 0.8
local WALL_T = 1

local function marker(parent: Instance, name: string, cf: CFrame, tag: string, zone: string?)
	local p = B.part(
		parent,
		Vector3.new(1, 1, 1),
		cf,
		{ name = name, canCollide = false, canQuery = false, transparency = 1, tag = tag }
	)
	p.Anchored = true
	if zone then
		p:SetAttribute("Zone", zone)
	end
	return p
end

function Buildings.build(parent: Instance, cf: CFrame, cfg: Cfg): Model
	local floors = cfg.floors or 1
	local fh = cfg.floorH or 12
	local w, d = cfg.w, cfg.d
	local H = floors * fh
	local color = cfg.color or C.Concrete
	local m = B.model(parent, cfg.name, "BLD_" .. string.upper(cfg.name))
	local slab = B.part(
		m,
		Vector3.new(w, FLOOR_T, d),
		cf * CFrame.new(0, FLOOR_T / 2, 0),
		{ name = "Floor", color = C.Concrete }
	)

	local doorW, doorH = 6, 8
	local function openings(isFront: boolean, length: number)
		local ops = {}
		if isFront then
			table.insert(ops, { x = 0, w = doorW, y0 = 0, y1 = doorH })
		end
		local n = math.floor((length - 8) / 14)
		for i = 1, n do
			local x = -length / 2 + i * length / (n + 1)
			if not (isFront and math.abs(x) < doorW + 2) then
				for f = 0, floors - 1 do
					table.insert(ops, { x = x, w = 4, y0 = f * fh + 4, y1 = f * fh + 8.5 })
				end
			end
		end
		return ops
	end
	local sides = {
		front = CFrame.new(0, FLOOR_T, d / 2) * CFrame.Angles(0, 0, 0),
		back = CFrame.new(0, FLOOR_T, -d / 2) * CFrame.Angles(0, math.rad(180), 0),
		left = CFrame.new(-w / 2, FLOOR_T, 0) * CFrame.Angles(0, math.rad(-90), 0),
		right = CFrame.new(w / 2, FLOOR_T, 0) * CFrame.Angles(0, math.rad(90), 0),
	}
	local lens = { front = w, back = w, left = d, right = d }
	local door = cfg.doorSide or "front"
	for side, off in sides do
		Kits.wall(m, cf * off, lens[side], H, WALL_T, openings(side == door, lens[side]), color, M.Concrete)
	end
	-- upper floors with a stairwell gap in a back corner, plus stairs (wedge ramps)
	for f = 1, floors - 1 do
		local y = f * fh
		B.part(
			m,
			Vector3.new(w - 2, FLOOR_T, d - 2 - 12),
			cf * CFrame.new(0, y, 6),
			{ name = "Floor" .. f, color = C.Concrete }
		)
		B.part(
			m,
			Vector3.new(w - 2 - 12, FLOOR_T, 12),
			cf * CFrame.new(-6, y, -d / 2 + 7),
			{ name = "Floor" .. f .. "b", color = C.Concrete }
		)
		B.wedge(
			m,
			Vector3.new(6, fh, 12),
			cf * CFrame.new(w / 2 - 4, y - fh / 2 + FLOOR_T, -d / 2 + 7) * CFrame.Angles(0, math.rad(180), 0),
			{ name = "Stairs" .. f, color = C.Steel }
		)
	end
	-- roof + parapet
	B.part(
		m,
		Vector3.new(w, FLOOR_T, d),
		cf * CFrame.new(0, H + FLOOR_T, 0),
		{ name = "Roof", color = cfg.roofColor or C.DarkSteel }
	)
	if cfg.rooftop ~= false then
		for _, s in { { 0, d / 2 - 0.5, w, 1 }, { 0, -d / 2 + 0.5, w, 1 } } do
			B.part(
				m,
				Vector3.new(s[3], 3, s[4]),
				cf * CFrame.new(s[1], H + 2.3, s[2]),
				{ name = "Parapet", color = color }
			)
		end
		B.part(
			m,
			Vector3.new(1, 3, d),
			cf * CFrame.new(w / 2 - 0.5, H + 2.3, 0),
			{ name = "Parapet", color = color }
		)
		B.part(
			m,
			Vector3.new(1, 3, d),
			cf * CFrame.new(-w / 2 + 0.5, H + 2.3, 0),
			{ name = "Parapet", color = color }
		)
		-- roof access: external ladder on the back wall
		local ladder = Instance.new("TrussPart")
		ladder.Size = Vector3.new(2, H + 3, 2)
		ladder.CFrame = cf * CFrame.new(w / 4, (H + 3) / 2, -d / 2 - 1.2)
		ladder.Anchored = true
		ladder.Color = C.Steel
		ladder.Parent = m
	end
	-- interior lights: InteriorLightController decides on each client whether a bulb is on, dead, flickering or on
	-- red emergency power (Phase E10: depends on the zone and the Substation grid)
	for f = 0, floors - 1 do
		for _, x in { -w / 4, w / 4 } do
			local bulb = B.part(
				m,
				Vector3.new(3, 0.3, 1),
				cf * CFrame.new(x, f * fh + fh - 0.9, 0),
				{ name = "Light", color = C.White, mat = M.Neon, canCollide = false }
			)
			local pl = Instance.new("PointLight")
			pl.Range, pl.Brightness = 16, 0.8
			pl.Parent = bulb
			bulb:SetAttribute("Zone", cfg.zone)
			CollectionService:AddTag(bulb, "InteriorLight")
		end
	end
	-- spawn / loot markers (their spots are kept clear of furniture)
	local zone = cfg.zone
	local reserved: { { number } } = {}
	for i = 1, cfg.loot or 0 do
		local f = (i - 1) % floors
		local x = ((i * 7) % (w - 8)) - (w - 8) / 2
		local z = ((i * 11) % (d - 8)) - (d - 8) / 2
		marker(m, "LootSpawn", cf * CFrame.new(x, f * fh + FLOOR_T + 1, z), "LootSpawn", zone)
		table.insert(reserved, { x, z, f })
	end
	if not cfg.safe then
		for i = 1, cfg.zombies or 0 do
			local f = (i - 1) % floors
			local x = ((i * 5 + 3) % (w - 8)) - (w - 8) / 2
			local z = ((i * 13 + 1) % (d - 8)) - (d - 8) / 2
			marker(m, "ZombieSpawn", cf * CFrame.new(x, f * fh + FLOOR_T + 3, z), "ZombieSpawn", zone)
			table.insert(reserved, { x, z, f })
		end
	end
	-- Phase E6a: furniture
	if cfg.interior then
		local furn = Instance.new("Folder")
		furn.Name = "Interior"
		furn.Parent = m
		for _, pl in ShelterLogic.furnish(w, d, floors, cfg.interior.pieces, reserved, cfg.interior.opts) do
			local y = if pl.floor == 0 then FLOOR_T else pl.floor * fh + FLOOR_T / 2
			Interiors.build(furn, pl.piece, cf * CFrame.new(pl.x, y, pl.z) * CFrame.Angles(0, pl.yaw, 0))
		end
	end
	-- Phase E6a: hinged front door (DoorService swings it and lets zombies bash it open)
	if cfg.door then
		local dc = cfg.door
		local hinge = cf * CFrame.new(-dc.width / 2, FLOOR_T + dc.height / 2, d / 2)
		local panel =
			B.part(m, Vector3.new(dc.width, dc.height, 0.4), hinge * CFrame.new(dc.width / 2, 0, 0), {
				name = "Door",
				color = cfg.safe and C.DarkSteel or C.Wood,
				mat = cfg.safe and M.Metal or M.Wood,
				tag = "Door",
			})
		panel:SetAttribute("Hinge", hinge)
		panel:SetAttribute("Open", false)
		panel:SetAttribute("LocKey", "door.name")
		panel:SetAttribute("ActionKey", "door.open")
		local pp = Instance.new("ProximityPrompt")
		pp.ObjectText, pp.ActionText, pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight =
			"", "", 0, 8, false
		pp.Parent = panel
	end
	if cfg.locKey then
		slab:SetAttribute("LocKey", cfg.locKey)
		CollectionService:AddTag(slab, "ZoneLabel")
	end
	m:SetAttribute("Floors", floors)
	return B.finish(m, slab, { "Building" })
end

return Buildings
