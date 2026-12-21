--!strict
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Mission = require(Shared.Logic.Mission)
local Factory = require(ServerStorage.ModelFactory.Vehicles)
local B = require(ServerStorage.ModelFactory.Build)

return function(t)
	t.test("every vehicle builds within the 400-part budget with matching seats", function()
		for id, cfg in Config.get("Vehicles").vehicles do
			local m = Factory.build(nil, id, cfg, CFrame.new(0, 500, 0))
			t.ok(B.partCount(m) < 400, id .. " parts " .. B.partCount(m))
			t.ok(m.PrimaryPart ~= nil and m.PrimaryPart.Name == "Chassis", id .. " chassis")
			local seats = 0
			for _, d in m:GetChildren() do
				if d:IsA("Seat") then
					seats += 1
				end
			end
			t.eq(seats, #cfg.seats)
			if cfg.turret then
				t.ok(m:FindFirstChild("Mantlet") ~= nil, id .. " has a gun mantlet")
			end
			m:Destroy()
		end
	end)
	t.test("aircraft: planes have a valid flight envelope and fly from the runway", function()
		local n = 0
		for id, cfg in Config.get("Vehicles").vehicles do
			if cfg.class == "plane" then
				n += 1
				t.ok(
					cfg.air == true and cfg.stall < cfg.rotate and cfg.rotate < cfg.maxSpeed,
					id .. " envelope"
				)
				t.ok(cfg.thrust / cfg.drag > cfg.maxSpeed, id .. " thrust can reach max speed")
				t.ok(cfg.gear == true, id .. " has landing gear")
				local m = Factory.build(nil, id, cfg, CFrame.new(0, 500, 0))
				local props, gearParts = 0, 0
				for _, d in m:GetDescendants() do
					if d:IsA("Motor6D") and string.sub(d.Name, 1, 4) == "Prop" then
						props += 1
					end
					if d:IsA("BasePart") and d:GetAttribute("GearPart") then
						gearParts += 1
					end
				end
				t.ok(gearParts >= 3, id .. " gear parts " .. gearParts)
				t.ok(id ~= "ATLAS" or props == 4, id .. " has four propellers")
				m:Destroy()
			end
		end
		t.ok(n >= 2, "at least a cargo plane and a fighter")
	end)
	t.test("vehicle prices sit on the economy curve", function()
		local v = Config.get("Vehicles").vehicles
		t.ok(v.WOLFHOUND.price < v.BASTION.price and v.BASTION.price < v.TITAN.price, "price ladder")
		t.eq(v.MARGARET.price, 0) -- restored, never bought
	end)
	t.test("destroy and convoy objectives", function()
		local s = Mission.new("x", { { kind = "destroy", n = 2 }, { kind = "convoy" } })
		Mission.event(s, { kind = "destroy" })
		t.near(Mission.fraction(s), 0.5, 1e-6)
		Mission.event(s, { kind = "destroy" })
		t.eq(s.index, 2)
		t.eq(Mission.event(s, { kind = "arrive" }), true)
		t.eq(s.status, "complete")
	end)
end
