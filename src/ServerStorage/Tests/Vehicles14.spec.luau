--!strict
-- Phase E14: Vehicle Testing Yard layout, map maths and markers, money reasons, first-person hold config.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local MapData = require(Shared.Logic.MapData)
local Loc = require(Shared.Localization)
local ServerStorage = game:GetService("ServerStorage")

return function(t)
	t.test("testing yard pads fit inside the yard and the yard inside Fort Sentinel", function()
		local y = Config.get("Vehicles").testYard
		local vehicles = Config.get("Vehicles").vehicles
		local fortHalf = Config.get("Fort").size / 2
		t.ok(y.enabled, "yard enabled")
		t.ok(math.abs(y.pos[1]) + y.size[1] / 2 < fortHalf, "yard inside the walls (x)")
		t.ok(math.abs(y.pos[2]) + y.size[2] / 2 < fortHalf, "yard inside the walls (z)")
		local boxes = {}
		for _, pad in y.pads do
			local vc = vehicles[pad.vehicle]
			t.ok(vc ~= nil, "pad vehicle exists " .. pad.vehicle)
			if pad.spawnAt then
				-- E14b aircraft kiosk: only a post in the yard; the aircraft spawns on the helipad / runway
				t.ok(vc.air == true, pad.vehicle .. " kiosk is an aircraft")
				t.ok(pad.spawnAt == "helipad" or pad.spawnAt == "runway", pad.vehicle .. " spawn place")
				t.ok(pad.spawnAt ~= "runway" or vc.class == "plane", "only planes use the runway")
				t.ok(math.abs(pad.offset[1]) + 1.5 <= y.size[1] / 2, pad.vehicle .. " kiosk inside the yard")
				for _, bx in boxes do
					local clear = math.abs(bx.z - pad.offset[2]) >= bx.hz + 1.5
						or math.abs(bx.x - pad.offset[1]) >= bx.hx + 1.5
					t.ok(clear, "kiosk on a pad lane: " .. pad.vehicle)
				end
				t.ok(Loc.has("yard.pad." .. pad.vehicle), "pad name key " .. pad.vehicle)
				continue
			end
			-- vehicles face +X on the pads: length runs along X, width along Z
			local hx, hz = vc.size[3] / 2, vc.size[1] / 2
			t.ok(math.abs(pad.offset[1]) + hx <= y.size[1] / 2, pad.vehicle .. " fits along X")
			t.ok(math.abs(pad.offset[2]) + hz <= y.size[2] / 2, pad.vehicle .. " fits along Z")
			for _, b in boxes do
				local apart = math.abs(b.z - pad.offset[2]) >= b.hz + hz
					or math.abs(b.x - pad.offset[1]) >= b.hx + hx
				t.ok(apart, "pads overlap: " .. pad.vehicle)
			end
			table.insert(boxes, { x = pad.offset[1], z = pad.offset[2], hx = hx, hz = hz })
			t.ok(Loc.has("yard.pad." .. pad.vehicle), "pad name key " .. pad.vehicle)
		end
		-- one free car and one free tank (owner request)
		local classes = {}
		for _, pad in y.pads do
			classes[vehicles[pad.vehicle].class] = true
		end
		t.ok(classes.wheeled and classes.tracked, "a car and a tank")
		t.ok(classes.heli and classes.plane, "a helicopter and a plane (E14b)")
	end)

	t.test("map maths: north is +Z, east is -X, headings match the compass", function()
		local p = MapData.toPixels(10, 0, 0, 0, 1)
		t.ok(p.X < 0, "+X (west) is drawn left")
		p = MapData.toPixels(0, 10, 0, 0, 1)
		t.ok(p.Y < 0, "+Z (north) is drawn up")
		t.near(MapData.heading(Vector3.new(0, 0, 1)), 0, 1e-6, "facing +Z = north")
		t.near(MapData.heading(Vector3.new(-1, 0, 0)), 90, 1e-6, "facing -X = east")
		local v, clamped = MapData.clampToRim(Vector2.new(300, 0), 70)
		t.ok(clamped and math.abs(v.Magnitude - 70) < 1e-6, "rim clamp")
	end)

	t.test("map markers: yard and garage present, every kind and name localized", function()
		local kinds: { [string]: boolean } = {}
		for _, m in MapData.static() do
			kinds[m.kind] = true
			t.ok(string.sub(m.id, 1, 5) ~= "zone_", "zone labels are not markers")
			t.ok(Loc.has(m.locKey), "marker name " .. m.id)
		end
		t.ok(kinds.yard and kinds.garage, "yard + garage on the map")
		for _, k in Config.get("Interface").map.kinds do
			t.ok(Loc.has("map.kind." .. k.id), "legend " .. k.id)
		end
	end)

	t.test("money pop-up reasons are localized for every reward source", function()
		for _, r in
			{
				"kill",
				"mission",
				"op",
				"event",
				"loot",
				"levelup",
				"ach",
				"dawn",
				"siege",
				"sell",
				"shop",
				"death",
			}
		do
			t.ok(Loc.has("money.reason." .. r), r)
		end
	end)

	t.test("first-person hold keeps the gun in the lower right and clear of the camera", function()
		local vcfg = Config.get("Viewmodel")
		local h = vcfg.hold
		t.ok(math.abs(h.hipRoll) <= 15, "gentle cant")
		-- E14b: every class is shrunk to a first-person length; its barrel line starts low-right (the right hand
		-- shows under it) and its muzzle just right of / under the crosshair, never over it
		for cat, c in vcfg.classes do
			t.ok(c.length >= 0.5 and c.length <= 2.6, cat .. " first-person length")
			t.ok(
				c.bore[1] > 0.55 and c.bore[1] < 0.95 and c.bore[2] > 0.6 and c.bore[2] < 0.9,
				cat .. " barrel line starts low-right"
			)
			t.ok(
				c.muzzle[1] > 0.52 and c.muzzle[1] < c.bore[1] and c.muzzle[2] > 0.53,
				cat .. " muzzle near the crosshair"
			)
			t.ok(c.gripDepth >= 0.6 and c.gripDepth <= 2, cat .. " grip depth")
		end
		for _, cat in { "assault", "smg", "pistol", "shotgun", "sniper", "lmg", "special" } do
			t.ok(vcfg.classes[cat] ~= nil, "hold for " .. cat)
		end
		t.ok(vcfg.melee.scale > 0 and vcfg.melee.scale < 1, "melee shrunk")
		local a = Config.get("Viewmodel").arms
		t.ok(a.rightShoulder[2] < -1 and a.leftShoulder[2] < -1, "shoulders below the screen edge")
	end)

	t.test("weapon art is fitted along the barrel at full size (E14b fix)", function()
		local W = require(ServerStorage:WaitForChild("ModelFactory"):WaitForChild("Weapons")) :: any
		local checked = 0
		for id, cfg in Config.get("Weapons") do
			if type(cfg) ~= "table" or not cfg.kind or cfg.kind == "melee" then
				continue
			end
			local m = W.build(id, cfg)
			local root = m.PrimaryPart :: BasePart
			for _, d in m:GetChildren() do
				if d.Name == "ArtMesh" and d:IsA("BasePart") then
					-- the art's longest side must run along the receiver's Z (the barrel), and be gun-sized
					local rel = root.CFrame:ToObjectSpace(d.CFrame)
					local zAxis = rel:VectorToWorldSpace(Vector3.zAxis)
					t.ok(math.abs(zAxis.Z) > 0.99, id .. " art along the barrel")
					t.ok(d.Size.Z >= math.max(d.Size.X, d.Size.Y), id .. " art longest along Z")
					t.ok(d.Size.Z >= 1, id .. " art full size (" .. string.format("%.2f", d.Size.Z) .. ")")
					checked += 1
				end
			end
			m:Destroy()
		end
		t.ok(checked >= 10, "art checked on " .. checked .. " guns")
	end)

	t.test("Raven Airfield runway is clear for the free plane's take-off roll (E14b)", function()
		local a = Config.get("Airfield")
		local half = a.runway.width / 2
		for _, w in a.wrecks do
			-- a wreck plane is ~30 long and ~26 wide whatever its yaw: keep 16 studs clear of the runway edge
			t.ok(math.abs(w[2] - a.runway.z) >= half + 16, "wreck off the runway at x " .. w[1])
		end
	end)
end
