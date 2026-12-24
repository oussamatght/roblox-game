--!strict
-- Phase E65: a landmark in every world and the network of checkpoint flags.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local L = require(Shared.Logic.Wonders)
local Pois = require(Shared.Logic.Pois)
local Schema = require(Shared.Logic.ProfileSchema)
local Loc = require(Shared.Localization)
local Art = require(ServerStorage.ModelFactory.PropArt)
local Factory = require(ServerStorage.ModelFactory.Wonders)

return function(t)
	local cfg = Config.get("Wonders")
	local zones = Config.get("Zones")
	local final = Config.get("Campaign").finalWorld

	local function apart(a: Vector3, b: Vector3): number
		return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
	end

	t.test("landmarks: one in every world, each with its own sculpture, name and story", function()
		local worlds, arts = {}, {}
		for _, s in cfg.sites do
			t.ok(not worlds[s.world] and not arts[s.art], s.id .. " is unique")
			worlds[s.world], arts[s.art] = true, true
			t.eq(zones[s.zone].world, s.world, s.id .. " zone")
			t.ok(Art.size(s.art, s.size) ~= nil, s.art .. " has a mesh")
			t.ok(Loc.has("wonder." .. s.art) and Loc.has("wonder." .. s.art .. ".d"), s.art .. " texts")
		end
		for w = 1, final do
			t.ok(worlds[w], "world " .. w .. " has a landmark")
		end
		for _, k in { "Cherry", "Willow", "Shrooms", "Flowers", "Ferns", "FlowerLantern" } do
			t.ok(Art.size(k, 5) ~= nil, k .. " has a mesh")
		end
	end)

	t.test("landmarks: inside their world, away from ruins, surprises and giants", function()
		local places = L.places(cfg, zones)
		for _, s in cfg.sites do
			local at, z = places[s.id], zones[s.zone]
			local more = if s.world == 1 then 60 else 0
			t.ok(math.abs(s.pos[1]) + cfg.radius <= z.size[1] / 2 + more, s.id .. " x inside")
			t.ok(math.abs(s.pos[2]) + cfg.radius <= z.size[2] / 2 + more, s.id .. " z inside")
			for _, r in Config.get("Ruins").sites do
				t.ok(
					apart(at, Pois.get(r.id) :: Vector3) >= cfg.radius + Config.get("Ruins").radius,
					s.id .. " / " .. r.id
				)
			end
			for _, o in Config.get("Surprises").sites do
				t.ok(
					apart(at, Pois.get(o.id) :: Vector3) >= cfg.radius + Config.get("Surprises").radius,
					s.id .. " / " .. o.id
				)
			end
			for _, g in Config.get("Siege").sites do
				t.ok(
					apart(at, Pois.get(g.id .. "Field") :: Vector3) >= cfg.radius + 40,
					s.id .. " / " .. g.id
				)
			end
		end
	end)

	t.test("landmarks: the plaza stays small enough to stream and draw", function()
		for _, s in cfg.sites do
			local m = Factory.build(s)
			local n, lights = 0, 0
			for _, d in m:GetDescendants() do
				n += d:IsA("BasePart") and 1 or 0
				lights += d:IsA("Light") and 1 or 0
			end
			m:Destroy()
			t.ok(n < 130, s.id .. " parts " .. n)
			t.ok(lights <= 6, s.id .. " lights " .. lights)
			local g = Factory.grove(s, 1)
			t.ok(#g:GetDescendants() < 45, s.id .. " grove " .. #g:GetDescendants())
			g:Destroy()
		end
	end)

	t.test("checkpoints: four flags in every world, all of them on known places", function()
		local cp = Config.get("Checkpoints")
		t.eq(#cp.more, 3, "three more kinds")
		for w = 1, final do
			local seen = { Pois.get(cp.worlds[w].poi) :: Vector3 }
			for _, k in cp.more do
				local at = Pois.get(L.poi(k, w))
				t.ok(at ~= nil, "world " .. w .. " " .. k.id)
				t.ok(Loc.has(L.spot(k, w).nameKey), k.id .. " name in world " .. w)
				for _, o in seen do
					t.ok(at == nil or apart(at, o) > 40, "world " .. w .. " " .. k.id .. " is another place")
				end
				if at then
					table.insert(seen, at)
				end
			end
		end
		for _, why in { "unknown", "unfound", "locked", "busy", "far", "cooldown", "danger", "here" } do
			t.ok(Loc.has("checkpoint.err." .. why), why .. " is explained")
		end
	end)

	t.test("checkpoints: flag names go there and back, old saves get an empty list", function()
		local w, kind = L.parse(L.flagId(12, "haven"))
		t.ok(w == 12 and kind == "haven", "parse")
		t.ok(L.parse("nonsense") == nil, "refuses nonsense")
		local old = Schema.default()
		old.story.flags = nil :: any
		t.ok(Schema.migrate(old).story.flags ~= nil, "old save")
	end)
end
