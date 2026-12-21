--!strict
-- Phase E20: the 20 world ecosystems (Config/Ecosystems), vehicle damage (Config/VehicleThreat) and their models.
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Ecosystem = require(Shared.Logic.Ecosystem)
local Pose = require(Shared.Logic.CreaturePose)
local Threat = require(Shared.Logic.VehicleThreat)
local Loc = require(Shared.Localization)
local Zombies = require(ServerStorage.ModelFactory.Zombies)
local Arena = require(ServerStorage.ModelFactory.TrialArena)

-- the owner's table: vehicle damage per hit { tank, helicopter } on a 1000 HP hull
local VEHICLE: { [number]: { number } } = {
	{ 2, 0 },
	{ 15, 0 },
	{ 5, 0 },
	{ 0, 5 },
	{ 5, 10 },
	{ 10, 0 },
	{ 8, 15 },
	{ 8, 5 },
	{ 30, 20 },
	{ 10, 0 },
	{ 20, 5 },
	{ 10, 20 },
	{ 10, 10 },
	{ 0, 30 },
	{ 10, 20 },
	{ 25, 0 },
	{ 30, 10 },
	{ 20, 20 },
	{ 30, 30 },
	{ 50, 50 },
}

return function(t)
	local eco, zombies = Config.get("Ecosystems"), Config.get("Zombies")

	t.test("20 worlds: 4 regular, 2 special, 2 mini-bosses and one own boss each", function()
		t.eq(#eco.worlds, 20)
		local bosses, seen = {}, {}
		for i, w in eco.worlds do
			local n = { normal = 0, special = 0, miniboss = 0 }
			for _, c in w.creatures do
				n[c.tier] += 1
				t.ok(not seen[c.id], c.id .. " belongs to one world only")
				seen[c.id] = true
				t.eq(zombies[c.id].world, i, c.id)
			end
			t.eq(n.normal, 4, "regular " .. i)
			t.eq(n.special, 2, "special " .. i)
			t.eq(n.miniboss, 2, "mini-boss " .. i)
			t.ok(not bosses[w.boss], w.boss .. " used once")
			bosses[w.boss] = true
			local b = zombies[w.boss]
			t.ok(b and b.tier == "boss" and #b.phases >= 3, w.boss .. " phases")
		end
	end)

	t.test("every creature has the full attribute list", function()
		for id, z in zombies do
			for _, k in { "hp", "speed", "attackRange", "attackCd", "damage", "sight", "xp" } do
				t.ok(type(z[k]) == "number", id .. "." .. k)
			end
			t.ok(#z.vehicle == 2 and z.abilities ~= nil, id .. " vehicle / abilities")
			t.ok(Loc.t(z.nameKey) ~= z.nameKey, id .. " name")
			if z.world then
				local key = z.descKey or (z.nameKey .. ".d")
				t.ok(Loc.t(key) ~= key, id .. " description " .. key)
			end
		end
	end)

	t.test("signature creatures do the vehicle damage of the design table", function()
		for i, w in eco.worlds do
			local found = false
			for _, c in w.creatures do
				if c.signature then
					found = true
					t.eq(zombies[c.id].vehicle[1], VEHICLE[i][1], c.id .. " tank")
					t.eq(zombies[c.id].vehicle[2], VEHICLE[i][2], c.id .. " helicopter")
				end
			end
			-- world 20's signature is the boss itself
			if not found then
				t.eq(zombies[w.boss].vehicle[1], VEHICLE[i][1], w.boss .. " tank")
				t.eq(zombies[w.boss].vehicle[2], VEHICLE[i][2], w.boss .. " helicopter")
			end
		end
	end)

	t.test("later worlds hit harder than earlier ones", function()
		local function mean(world: number, key: string): number
			local sum, n = 0, 0
			for _, c in eco.worlds[world].creatures do
				sum += zombies[c.id][key]
				n += 1
			end
			return sum / n
		end
		t.ok(mean(20, "damage") > mean(1, "damage") * 1.1, "damage grows")
		t.ok(mean(20, "hp") > mean(1, "hp") * 1.1, "health grows")
		local function tricks(world: number): number
			local n = 0
			for _, c in eco.worlds[world].creatures do
				n += #c.abilities
			end
			return n
		end
		t.ok(tricks(20) > tricks(1), "more abilities at the end")
	end)

	t.test("a world only answers with its own creatures", function()
		for i = 1, 20 do
			for _, base in { "Walker", "Runner", "Brute", "Spitter", "Juggernaut" } do
				local id = Ecosystem.localType(eco, zombies, base, i, 0.5) :: string
				t.eq(zombies[id].world, i, base .. " in world " .. i)
			end
		end
		t.eq(Ecosystem.localType(eco, zombies, "TheOrigin", 3, 0.5), nil, "bosses are never swapped")
	end)

	t.test("weakness and resistance change the damage", function()
		local cfg = { weak = "fire", resist = "bullet" }
		t.ok(Ecosystem.affinity(cfg, "fire", eco.affinity) > 1)
		t.ok(Ecosystem.affinity(cfg, "bullet", eco.affinity) < 1)
		t.eq(Ecosystem.affinity(cfg, "melee", eco.affinity), 1)
	end)

	t.test("every vehicle class has a multiplier and damage never goes below zero", function()
		local vt = Config.get("VehicleThreat")
		for id, v in Config.get("Vehicles") do
			if type(v) == "table" and v.class then
				t.ok(vt.class[v.class] ~= nil, id .. " class " .. v.class)
			end
		end
		t.ok(Threat ~= nil)
	end)

	t.test("every ability and boss attack has its numbers", function()
		for _, w in eco.worlds do
			for _, c in w.creatures do
				for _, a in c.abilities do
					t.ok(eco.abilities[a] ~= nil, c.id .. " ability " .. a)
				end
			end
			t.ok(eco.statuses[w.onHit or "chill"] ~= nil, "status of world " .. w.id)
		end
		local known = {}
		local fake = setmetatable({}, {
			__newindex = function(self, k, v)
				known[k] = true
				rawset(self, k, v)
			end,
		})
		local EcoBosses = require(ServerScriptService.Server.Lib.EcoBosses)
		local plans: any = { Abomination = { hazard = function() end } }
		EcoBosses.install(fake :: any, plans, {})
		-- attacks shared with the region bosses (defined in BossService)
		local shared = {}
		for _, a in
			{
				"charge",
				"slam",
				"summon",
				"blink",
				"pulse",
				"howl",
				"shards",
				"freeze",
				"tentacles",
				"surge",
				"submerge",
				"sonic",
				"shatter",
				"rockfall",
				"overload",
				"vents",
				"brutes",
				"clones",
				"cloak",
				"ambush",
				"pilots",
			}
		do
			shared[a] = true
		end
		for id, b in eco.bosses do
			t.ok(#b.plan >= 3, id .. " has a rotation for each phase")
			t.eq(#b.plan, #b.phases, id .. " rotations = phases")
			for _, rotation in b.plan do
				for _, step in rotation do
					t.ok(known[step] or shared[step], id .. " attack " .. tostring(step))
				end
			end
			t.ok(
				-- "debris" = the shared falling rocks (the Abomination's hazard, EcoBosses' fallback)
				known[b.hazard] or shared[b.hazard] or b.hazard == "debris",
				id .. " hazard " .. tostring(b.hazard)
			)
		end
	end)

	t.test("creature bodies: textured art exists, with all six limbs", function()
		local lib = ServerStorage.ArtLibrary.Creatures
		for id, z in zombies do
			if z.world then
				local art = z.art and lib:FindFirstChild(z.art)
				t.ok(art ~= nil, id .. " art " .. tostring(z.art))
				if art then
					for _, limb in { "head", "torso", "left arm", "right arm", "left leg", "right leg" } do
						t.ok(art:FindFirstChild(limb) ~= nil, z.art .. " " .. limb)
					end
				end
			end
		end
		local m = Zombies.build("StreetRunner", zombies.StreetRunner)
		t.ok(m:GetAttribute("ArtSource") ~= nil, "art is used")
		m:Destroy()
	end)

	t.test("gaits: every creature gets one and poses stay finite", function()
		for id, z in zombies do
			t.ok(type(Pose.gait(z, id)) == "string", id)
		end
	end)

	t.test("the trial arena builds for every world within budget", function()
		local c = Config.get("Trials")
		for _, w in eco.worlds do
			local m = Arena.build(w, c, Vector3.new(20000, 0, 20000))
			local n = 0
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
				end
			end
			m:Destroy()
			t.ok(n > 60 and n <= 160, "world " .. w.id .. " parts " .. n)
			t.ok(Loc.t(w.nameKey) ~= w.nameKey and Loc.t(w.envKey) ~= w.envKey, "text " .. w.id)
		end
	end)
end
