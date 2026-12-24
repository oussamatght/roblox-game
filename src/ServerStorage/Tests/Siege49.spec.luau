--!strict
-- Phase E49: the German tanks and the TAM, and the armoured giants that need a tank (Config/Siege).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Siege = require(Shared.Logic.Siege)
local Mission = require(Shared.Logic.Mission)
local Pois = require(Shared.Logic.Pois)
local Loc = require(Shared.Localization)

return function(t)
	local cfg = Config.get("Siege")
	local zombies, vehicles, missions =
		Config.get("Zombies"), Config.get("Vehicles").vehicles, Config.get("Missions")

	t.test("Tiger H1, Tiger II, Panther, TAM and Leopard: real bodies, cannon, tracks, names", function()
		for _, id in { "TIGER1", "TIGER2", "PANTHER", "TAM", "LEOPARD" } do
			local v = vehicles[id]
			t.ok(v ~= nil and v.class == "tracked", id .. " is a tank")
			t.eq(v.turret.kind, "cannon", id .. " cannon")
			t.ok(v.hullGun ~= nil, id .. " hull gun")
			t.ok(Loc.has("veh." .. id), id .. " name")
			local art = ServerStorage.ArtLibrary.Vehicles:FindFirstChild(id)
			t.ok(art ~= nil, id .. " mesh")
			for _, part in { "Body", "Turret", "Gun", "Track" } do
				t.ok(art:FindFirstChild(part) ~= nil, id .. " " .. part)
			end
		end
		t.ok(
			vehicles.TIGER2.hp > vehicles.TIGER1.hp and vehicles.TIGER1.hp > vehicles.PANTHER.hp,
			"heavier is tougher"
		)
		t.ok(vehicles.TAM.maxSpeed > vehicles.LEOPARD.maxSpeed, "the TAM is the fast one")
		t.ok(vehicles.LEOPARD.maxSpeed > vehicles.TIGER2.maxSpeed, "the Tiger II is the slow one")
	end)

	t.test("one giant per ground world: known places, room for the fight, its tank exists", function()
		local seen = {}
		for _, s in cfg.sites do
			t.ok(not seen[s.world], "one in world " .. s.world)
			seen[s.world] = true
			local z = Config.get("Zones")[s.zone]
			t.eq(z.world, s.world, s.id .. " zone")
			local field, tank = Pois.get(s.id .. "Field") :: Vector3, Pois.get(s.id .. "Tank") :: Vector3
			t.ok(field ~= nil and tank ~= nil, s.id .. " places")
			for _, at in { field, tank } do
				t.ok(math.abs(at.X - z.center[1]) < z.size[1] / 2, s.id .. " inside (x)")
				t.ok(math.abs(at.Z - z.center[2]) < z.size[2] / 2, s.id .. " inside (z)")
			end
			local d = (field - tank).Magnitude
			t.ok(d > 60 and d < cfg.wake, s.id .. " tank near, not on top (" .. d .. ")")
			t.eq(vehicles[s.tank.id].class, "tracked", s.id .. " tank")
			t.ok(cfg.creatures[s.mob] ~= nil, s.id .. " giant")
		end
		for w = 1, Config.get("Campaign").finalWorld do
			t.ok(seen[w] or w == 14, "world " .. w) -- world 14 floats: no ground for tanks
		end
	end)

	t.test("bullets bounce, shells and rockets do not", function()
		t.eq(Siege.through(cfg, { weapon = "AR" }), cfg.plate)
		t.eq(Siege.through(cfg, { weapon = "veh_TIGER1" }), cfg.plate, "a hull machine gun")
		t.eq(Siege.through(cfg, { weapon = "veh_TIGER1", explosive = true }), 1, "a shell")
		t.eq(Siege.through(cfg, nil), cfg.plate)
	end)

	t.test("a giant takes a real fight: 8 to 40 direct shells in any world", function()
		local shell = Config.get("Vehicles").shells.Standard.damage * 1.6
		for _, s in cfg.sites do
			local hp = zombies[s.mob].hp * (1 + cfg.stats.hpPerWorld * (s.world - 1))
			local n = hp / shell
			t.ok(n >= 8 and n <= 40, s.id .. " " .. math.floor(n) .. " shells")
		end
	end)

	t.test("mission: tank, climb in, kill the giant, clean up", function()
		for _, s in cfg.sites do
			local m = missions[Siege.missionId(s.world)]
			t.ok(m ~= nil, s.id .. " mission")
			t.eq(m.objectives[2].kind, "mount")
			t.eq(m.objectives[3].kind, "hunt")
			t.eq(m.objectives[3].boss, s.mob)
			t.ok(
				table.find(Config.get("Campaign").worlds[s.world].side, Siege.missionId(s.world)) ~= nil,
				"side list"
			)
		end
		local st = Mission.new("t", { { kind = "mount" }, { kind = "hunt", boss = "IronColossus" } })
		Mission.event(st, { kind = "mount" })
		t.eq(st.index, 2, "climbing in counts")
		Mission.event(st, { kind = "hunt", id = "SlagTitan" })
		t.eq(st.status, "active", "the wrong giant does not count")
		Mission.event(st, { kind = "hunt", id = "IronColossus" })
		t.eq(st.status, "complete")
	end)

	t.test("texts exist in English, French and Arabic", function()
		for _, lang in { "en", "fr", "ar" } do
			local d = require(Shared.Localization[lang]) :: any
			for _, k in
				{
					"siege.mission",
					"siege.mission.d",
					"siege.awake",
					"siege.bounce",
					"siege.slain",
					"obj.mount",
					"obj.hunt",
					"map.kind.siege",
					"siege.d",
					"siege.tank",
					"siege.field",
				}
			do
				t.ok(type(d[k]) == "string", lang .. " " .. k)
			end
		end
	end)
end
