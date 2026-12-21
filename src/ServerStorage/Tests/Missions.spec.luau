--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Mission = require(Shared.Logic.Mission)
local Pois = require(Shared.Logic.Pois)
local Config = require(Shared.Config)

return function(t)
	t.test("kill objective counts matching kills only", function()
		local s = Mission.new("x", { { kind = "kill", n = 2, zone = "B" }, { kind = "deliver" } })
		t.eq(Mission.event(s, { kind = "kill", zombie = "Walker", zone = "A" }), false)
		t.eq(s.count, 0)
		Mission.event(s, { kind = "kill", zombie = "Walker", zone = "B" })
		t.eq(Mission.event(s, { kind = "kill", zombie = "Runner", zone = "B" }), true)
		t.eq(s.index, 2)
		t.eq(Mission.event(s, { kind = "deliver" }), true)
		t.eq(s.status, "complete")
	end)
	t.test("restore progresses only inside, decays outside", function()
		local s = Mission.new("x", { { kind = "restore", seconds = 10, poi = "Hospital" } })
		Mission.event(s, { kind = "tick", dt = 4, inside = true })
		t.near(Mission.fraction(s), 0.4, 1e-6)
		Mission.event(s, { kind = "tick", dt = 2, inside = false })
		t.near(s.timer, 3, 1e-6)
		Mission.event(s, { kind = "tick", dt = 7, inside = true })
		t.eq(s.status, "complete")
	end)
	t.test("failed missions ignore events", function()
		local s = Mission.new("x", { { kind = "reach", poi = "Mall" } })
		Mission.fail(s)
		t.eq(Mission.event(s, { kind = "reach", poi = "Mall" }), false)
		t.eq(s.status, "failed")
	end)
	t.test("every mission POI and interact resolves", function()
		local interactIds: { [string]: boolean } = { MissionItem = true }
		-- every world layout config: building interacts and outpost terminals
		local function collect(node: any)
			if type(node) ~= "table" then
				return
			end
			if type(node.interact) == "string" then
				interactIds[node.interact] = true
			end
			if type(node.outpost) == "table" and node.outpost.id then
				interactIds[node.outpost.id] = true
			end
			for _, v in node do
				collect(v)
			end
		end
		for _, name in { "Greywood", "Airfield", "ZoneLayouts" } do
			collect(Config.get(name))
		end
		-- facility elevators emit "Descend<k>" for every sublevel (FacilityService)
		for k = 0, #Config.get("Facility").sublevels - 1 do -- Elevator<k> on level k descends to level k+1
			interactIds["Descend" .. k] = true
		end
		interactIds.ChoirChamber = true -- placed by WorldChunks/ZoneF (Prototype arena)
		for _, s in Config.get("Story").interactables do
			interactIds[s.id] = true
		end
		for id, m in Config.get("Missions") do
			for _, o in m.objectives do
				if o.poi then
					t.ok(Pois.get(o.poi) ~= nil, id .. " poi " .. o.poi)
				end
				if o.kind == "interact" then
					t.ok(interactIds[o.id] == true, id .. " interact " .. tostring(o.id))
				end
				if o.kind == "boss" then
					t.ok(Config.get("Zombies")[o.boss] ~= nil, id .. " boss " .. tostring(o.boss))
				end
			end
		end
	end)
	t.test("story collectibles sit at known POIs and have unique ids", function()
		local seen = {}
		for _, c in Config.get("Story").collectibles do
			t.ok(Pois.get(c.poi) ~= nil, c.id)
			t.ok(not seen[c.id], "dup " .. c.id)
			seen[c.id] = true
		end
	end)
	t.test("events reference real configs", function()
		for id, e in Config.get("Events") do
			t.ok(e.duration > 0 and e.weight >= 0, id)
		end
	end)
end
