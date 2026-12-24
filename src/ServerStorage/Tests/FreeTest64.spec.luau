--!strict
-- Phase E64: the free test shop (Logic/FreeTest, FreeTestService) and the German tanks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Services = game:GetService("ServerScriptService").Server.Services
local Config = require(Shared.Config)
local F = require(Shared.Logic.FreeTest)
local Loc = require(Shared.Localization)
local Free = require(Services.FreeTestService) :: any

return function(t)
	local cfg = Free.configs()
	local list = F.catalogue(cfg)

	t.test("free shop: every category has items, every item has a name, none is listed twice", function()
		for _, c in list do
			t.ok(#c.items > 0, c.id .. " has items")
			t.ok(Loc.has("test.free.c." .. c.id), c.id .. " has a title")
			local seen = {}
			for _, it in c.items do
				t.ok(not seen[it.id], c.id .. " lists " .. it.id .. " once")
				seen[it.id] = true
				t.ok(Loc.has(it.nameKey), c.id .. "/" .. it.id .. " has a name")
				t.ok(F.find(list, c.id, it.id) ~= nil, it.id .. " can be found")
			end
		end
		t.ok(F.find(list, "weapons", "NOT_A_GUN") == nil, "unknown ids are refused")
	end)

	t.test("free shop: nothing the real shops sell is missing", function()
		local function has(categories: { string }, id: string): boolean
			for _, c in categories do
				if F.find(list, c, id) then
					return true
				end
			end
			return false
		end
		for id in cfg.Vehicles.vehicles do
			t.ok(has({ "german", "tanks", "cars", "air" }, id), "vehicle " .. id)
		end
		for id, w in cfg.Weapons do
			if type(w) == "table" and w.nameKey then
				t.ok(has({ "weapons" }, id), "weapon " .. id)
			end
		end
		for id in cfg.Attachments do
			t.ok(has({ "attachments" }, id), "attachment " .. id)
		end
		for id in cfg.Ammo do
			t.ok(has({ "ammo" }, id), "ammo " .. id)
		end
		for id in cfg.Market.cosmetics do
			t.ok(has({ "cosmetics" }, id), "gear " .. id)
		end
		for id in cfg.BaseUpgrades do
			t.ok(has({ "facilities" }, id), "facility " .. id)
		end
		for id in cfg.Supplies.crates do
			t.ok(has({ "supplies" }, id), "supply " .. id)
		end
		for _, p in cfg.Vehicles.paints do
			t.ok(has({ "paints" }, p.id), "paint " .. p.id)
		end
		for _, id in cfg.FortBuild.order do
			t.ok(has({ "structures" }, id), "structure " .. id)
		end
	end)

	t.test("free shop: open to every player, but the public still gets no money or world commands", function()
		local pub = Config.get("PublicTest")
		t.ok(pub.free.enabled, "on")
		for _, bad in
			{ "money", "credits", "xp", "god", "allweapons", "goto", "mission", "skip", "boss", "base" }
		do
			t.ok(not table.find(pub.commands, bad), bad .. " stays a tester command")
		end
	end)

	t.test("german tanks: twelve of them, drawn from meshes with a gun, tracks and a hull", function()
		local lib = ServerStorage:FindFirstChild("ArtLibrary") :: any
		local german = 0
		for id, v in cfg.Vehicles.vehicles do
			if v.origin ~= "german" then
				continue
			end
			german += 1
			t.eq(v.class, "tracked", id .. " is a tank")
			t.ok(v.price > 0 and v.level > 0, id .. " can be bought for real too")
			local art = lib and lib.Vehicles:FindFirstChild(id)
			t.ok(art ~= nil, id .. " has a mesh")
			if art then
				local names = {}
				for _, p in art:GetDescendants() do
					if p:IsA("MeshPart") then
						names[p.Name] = true
						t.ok(p.MeshId ~= "", id .. " " .. p.Name .. " mesh id")
					end
				end
				t.ok(names.Body and names.Gun and names.Track, id .. " has body, gun and tracks")
			end
		end
		t.eq(german, 12, "german tanks")
		for _, id in { "TIGER1", "TIGER2", "PANTHER", "LEOPARD" } do
			t.eq(cfg.Vehicles.vehicles[id].origin, "german", id)
		end
	end)

	t.test("casemate tanks aim only in front of them", function()
		for _, id in { "STUG3", "JAGDPANTHER", "JAGDTIGER" } do
			local yaw = cfg.Vehicles.vehicles[id].turret.yawMax
			t.ok(yaw and yaw > 5 and yaw < 20, id .. " swings a little")
		end
		t.ok(cfg.Vehicles.vehicles.TIGER1.turret.yawMax == nil, "the Tiger turns all the way")
	end)
end
