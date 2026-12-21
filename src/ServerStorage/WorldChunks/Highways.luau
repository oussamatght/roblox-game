--!strict
-- Phase E5 roads between regions (Config.Roads): asphalt slabs, white edge lines, amber centre dashes (skipped at
-- junctions), street lamps on long stretches, region signs at every entrance, and roadside parking lots with painted
-- bays, a lamp, a sign and a "Parking" terminal. Bays are invisible "ParkingBay" markers used by VehicleService.
-- Budget: ~600 anchored parts for the whole network, built once by WorldService.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage.Shared.Config)
local RoadLogic = require(ReplicatedStorage.Shared.Logic.Roads)
local MF = script.Parent.Parent.ModelFactory
local B = require(MF.Build)
local Kits = require(MF.Kits)
local Palette = require(MF.Palette)
local C, M = Palette.Color, Palette.Mat

local H = {}

local ROAD_Y = 0.2 -- slab top (ground top is 0, zone ground 0.05)

local function slab(parent: Instance, seg: any, width: number, junctions: { { number } })
	local ax, az, bx, bz = seg.a[1], seg.a[2], seg.b[1], seg.b[2]
	local alongX = az == bz
	local segLen = math.abs(bx - ax) + math.abs(bz - az)
	local len = segLen + width -- overlap the junction squares
	local cx, cz = (ax + bx) / 2, (az + bz) / 2
	local size = alongX and Vector3.new(len, 0.4, width) or Vector3.new(width, 0.4, len)
	local road = B.part(
		parent,
		size,
		CFrame.new(cx, ROAD_Y - 0.2, cz),
		{ name = "Road_" .. seg.id, color = C.Asphalt, mat = M.Asphalt }
	)
	road:SetAttribute("Road", seg.id)
	-- edge lines, broken where another road joins (junctions strictly inside the segment) and at both ends
	local dx, dz = (bx - ax) / segLen, (bz - az) / segLen
	local cuts = {}
	for _, j in junctions do
		local t = math.abs(j[1] - ax) + math.abs(j[2] - az)
		if RoadLogic.distToSegment(seg, j[1], j[2]) < 0.01 and t > 0.01 and t < segLen - 0.01 then
			table.insert(cuts, t)
		end
	end
	table.sort(cuts)
	local pieces, from = {}, width / 2
	for _, t in cuts do
		table.insert(pieces, { from, t - width / 2 - 1 })
		from = t + width / 2 + 1
	end
	table.insert(pieces, { from, segLen - width / 2 })
	for _, side in { -1, 1 } do
		local off = side * (width / 2 - 0.8)
		for _, pc in pieces do
			local l = pc[2] - pc[1]
			if l > 1 then
				local mid = (pc[1] + pc[2]) / 2
				local x, z = ax + dx * mid + (alongX and 0 or off), az + dz * mid + (alongX and off or 0)
				local lineSize = alongX and Vector3.new(l, 0.05, 0.4) or Vector3.new(0.4, 0.05, l)
				B.part(parent, lineSize, CFrame.new(x, ROAD_Y + 0.02, z), {
					name = "EdgeLine",
					color = C.White,
					mat = M.Plastic,
					canCollide = false,
					canQuery = false,
				})
			end
		end
	end
	return alongX
end

-- road signs are painted on the board (SurfaceGui on its front face) instead of floating billboards
local function paintedSign(parent: Instance, cf: CFrame, key: string)
	local m = Kits.sign(parent, cf, key)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("LocKey") then
			d:SetAttribute("Surface", true)
		end
	end
	return m
end

local function lotModel(parent: Instance, lot: any, zones: any)
	local m = B.model(parent, "Parking_" .. lot.id, "PROP_PARKING")
	local cx, cz = lot.pos[1], lot.pos[2]
	local w, d = lot.size[1], lot.size[2]
	local base = B.part(
		m,
		Vector3.new(w, 0.4, d),
		CFrame.new(cx, ROAD_Y - 0.21, cz),
		{ name = "Lot", color = C.Asphalt, mat = M.Asphalt }
	)
	local far = lot.road == "north" and -1 or 1 -- side away from the road
	-- curb on the far side and both ends
	B.part(
		m,
		Vector3.new(w, 0.5, 0.6),
		CFrame.new(cx, ROAD_Y + 0.05, cz + far * (d / 2 - 0.3)),
		{ name = "Curb", color = C.Concrete, mat = M.Concrete }
	)
	for _, side in { -1, 1 } do
		B.part(
			m,
			Vector3.new(0.6, 0.5, d),
			CFrame.new(cx + side * (w / 2 - 0.3), ROAD_Y + 0.05, cz),
			{ name = "Curb", color = C.Concrete, mat = M.Concrete }
		)
	end
	local bays = RoadLogic.bays(lot)
	for _, b in bays do
		-- invisible bay marker at ground level, facing the road (VehicleService spawns parked cars here)
		local cf = CFrame.new(b.x, ROAD_Y + 0.1, b.z) * CFrame.Angles(0, b.yaw, 0)
		local marker = B.part(
			m,
			Vector3.new(6, 0.2, 13),
			cf,
			{ name = "Bay" .. b.index, transparency = 1, canCollide = false, canQuery = false }
		)
		marker:SetAttribute("Lot", lot.id)
		marker:SetAttribute("Bay", b.index)
		CollectionService:AddTag(marker, "ParkingBay")
		-- painted bay number on the asphalt
		local num = B.part(
			m,
			Vector3.new(2.4, 0.05, 2.4),
			cf * CFrame.new(0, 0.02, 4.5),
			{ name = "BayNumber", color = C.Asphalt, mat = M.Asphalt, canCollide = false, canQuery = false }
		)
		num:SetAttribute("LocKey", "parking.bay" .. b.index)
		num:SetAttribute("Surface", true)
		num:SetAttribute("SurfaceFace", "Top")
		CollectionService:AddTag(num, "ZoneLabel")
	end
	-- white separators between bays
	for i = 0, lot.bays do
		local x = cx - lot.bays * 4 + i * 8
		B.part(
			m,
			Vector3.new(0.35, 0.05, 13),
			CFrame.new(x, ROAD_Y + 0.02, cz + far * (d / 2 - 8)),
			{ name = "BayLine", color = C.White, mat = M.Plastic, canCollide = false, canQuery = false }
		)
	end
	-- terminal (interact), lamp, region sign at the road-side corner
	local roadSide = -far
	local corner = Vector3.new(cx + w / 2 - 2.5, 0, cz + roadSide * (d / 2 - 2.5))
	local term = B.part(
		m,
		Vector3.new(1.4, 3.2, 1),
		CFrame.new(corner + Vector3.new(0, 1.6 + ROAD_Y, 0))
			* CFrame.Angles(0, lot.road == "north" and math.pi or 0, 0),
		{ name = "Terminal", color = C.DarkSteel, mat = M.Metal }
	)
	B.part(
		m,
		Vector3.new(1.1, 0.8, 0.1),
		term.CFrame * CFrame.new(0, 0.8, -0.52),
		{ name = "Screen", color = C.Glow, mat = M.Neon, canCollide = false }
	)
	local interact = B.part(
		m,
		Vector3.new(3, 3, 3),
		CFrame.new(corner + Vector3.new(0, 2, 0)),
		{ name = "Interact_Parking", canCollide = false, transparency = 1, tag = "Interactable" }
	)
	interact:SetAttribute("InteractId", "Parking")
	interact:SetAttribute("Lot", lot.id)
	interact:SetAttribute("LocKey", "parking.title")
	local pp = Instance.new("ProximityPrompt")
	pp.ObjectText, pp.ActionText = "", ""
	pp.MaxActivationDistance, pp.HoldDuration, pp.RequiresLineOfSight = 10, 0, false
	pp.Parent = interact
	Kits.lamp(m, CFrame.new(cx - w / 2 + 1.5, ROAD_Y, cz + far * (d / 2 - 1.5)), C.White)
	local zone = zones[lot.zone]
	-- board front (-Z) faces the road: road on +Z ("north") -> turn half a circle
	paintedSign(
		m,
		CFrame.new(cx - w / 2 + 6, ROAD_Y, cz + roadSide * (d / 2 + 0.5))
			* CFrame.Angles(0, lot.road == "north" and math.pi or 0, 0),
		zone and zone.nameKey or "parking.title"
	)
	return B.finish(m, base, { "Prop" })
end

function H.build(root: Instance)
	local cfg = Config.get("Roads")
	local zones = Config.get("Zones")
	local folder = Instance.new("Folder")
	folder.Name = "Highways"
	local junctions = RoadLogic.junctions(cfg)
	for _, seg in cfg.segments do
		local sf = Instance.new("Folder")
		sf.Name = seg.id
		local alongX = slab(sf, seg, cfg.width, junctions)
		for _, p in RoadLogic.dashes(cfg, seg, junctions) do
			local size = alongX and Vector3.new(cfg.dashLength, 0.05, 0.4)
				or Vector3.new(0.4, 0.05, cfg.dashLength)
			B.part(
				sf,
				size,
				CFrame.new(p[1], ROAD_Y + 0.02, p[2]),
				{ name = "Dash", color = C.Amber, mat = M.Plastic, canCollide = false, canQuery = false }
			)
		end
		-- street lamps on long stretches, alternating sides
		local len = math.abs(seg.b[1] - seg.a[1]) + math.abs(seg.b[2] - seg.a[2])
		if len >= cfg.lampEvery * 1.5 then
			local dx, dz = (seg.b[1] - seg.a[1]) / len, (seg.b[2] - seg.a[2]) / len
			local k = 0
			for t = cfg.lampEvery / 2, len - cfg.lampEvery / 2, cfg.lampEvery do
				k += 1
				local side = k % 2 == 0 and 1 or -1
				local off = cfg.width / 2 + 2
				local x = seg.a[1] + dx * t + (alongX and 0 or side * off)
				local z = seg.a[2] + dz * t + (alongX and side * off or 0)
				-- the lamp arm points along +X of its CFrame: turn it toward the road
				local face = alongX and (side > 0 and math.rad(90) or math.rad(-90))
					or (side > 0 and math.pi or 0)
				Kits.lamp(sf, CFrame.new(x, ROAD_Y, z) * CFrame.Angles(0, face, 0), C.White)
			end
		end
		sf.Parent = folder
	end
	-- region sign at each entrance, beside the road, readable by drivers arriving from the network
	for id, e in cfg.entrances do
		local zone = zones[id]
		if zone and not zone.altitude then -- E26: a sky region's "entrance" is its landing pad, not a road end
			local zc = zone.center
			local inward = Vector3.new(zc[1] - e[1], 0, zc[2] - e[2]).Unit -- toward the region
			local side = Vector3.new(-inward.Z, 0, inward.X)
			local pos = Vector3.new(e[1], ROAD_Y, e[2]) - inward * 10 + side * (cfg.width / 2 + 3)
			-- board faces drivers coming toward the region (its front = -inward)
			paintedSign(folder, CFrame.lookAt(pos, pos - inward), zone.nameKey)
		end
	end
	local lots = Instance.new("Folder")
	lots.Name = "ParkingLots"
	for _, lot in cfg.lots do
		lotModel(lots, lot, zones)
	end
	lots.Parent = folder
	folder.Parent = root
	return folder
end

return H
