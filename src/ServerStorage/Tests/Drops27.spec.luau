--!strict
-- Phase E27: kill drops (Config/KillDrops, Logic/KillDrops), crate ammo that fits your gun, new weapon meshes.
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Drops = require(Shared.Logic.KillDrops)
local WeaponArt = require(ServerStorage.ModelFactory.Weapons)

return function(t)
	local cfg = Config.get("KillDrops")

	t.test("kill drops: chance and count per tier, every kind reachable, items exist, text exists", function()
		t.eq(Drops.count(cfg, "normal", 0.99), 0, "normal kill above its chance drops nothing")
		t.eq(Drops.count(cfg, "normal", 0), cfg.count.normal, "normal kill under its chance drops")
		t.eq(Drops.count(cfg, "boss", 0.999), cfg.count.boss, "a boss always drops")
		t.eq(Drops.count(cfg, "unknownTier", 0), cfg.count.normal, "unknown tier counts as normal")
		local seen = {}
		for i = 0, 99 do
			seen[Drops.pickKind(cfg.kinds, i / 100)] = true
		end
		for k in cfg.kinds do
			t.ok(seen[k], "kind reachable: " .. k)
			t.ok(cfg.look[k] ~= nil, "kind has a colour: " .. k)
		end
		local items = Config.get("Items")
		for _, e in cfg.items do
			t.ok(items[e.id] ~= nil, "drop item exists: " .. e.id)
		end
		t.eq(Drops.pickItem(cfg.items, 0), cfg.items[1].id, "first item at roll 0")
		for _, key in { "drop.feed", "drop.full", "money.reason.pickup" } do
			t.ok(Loc.has(key), "text " .. key)
		end
	end)

	t.test("ammo goes to the held gun first, then other carried guns; amounts and cash scale", function()
		local weapons = Config.get("Weapons")
		local slots = { primary = "VG7", secondary = "P9", melee = "KNIFE" }
		local list = Drops.ammoTypes("P9", slots, weapons)
		t.eq(list[1][1], weapons.P9.ammoType, "held pistol's ammo first")
		t.eq(#list, 2, "two gun ammo types, the knife adds none")
		local same = Drops.ammoTypes("KNIFE", { primary = "VG7", secondary = "KR47" }, weapons)
		t.eq(#same, 1, "two guns firing the same ammo count once")
		local lo = Drops.ammoAmount(cfg, weapons.VG7, 0)
		local hi = Drops.ammoAmount(cfg, weapons.VG7, 1)
		t.ok(lo >= cfg.ammo.min and hi > lo, "ammo amount grows with the roll")
		t.ok(hi <= weapons.VG7.mag * 2, "never more than two magazines")
		t.ok(Drops.cash(cfg, 14, 0.5) > Drops.cash(cfg, 1, 0.5), "later worlds pay more cash")
		local s = Drops.scrap(cfg, 0.9999)
		t.ok(s >= cfg.scrap.min and s <= cfg.scrap.max, "scrap in range")
	end)

	t.test("crate ammo of a type you can't fire becomes your gun's ammo (same packs)", function()
		local ammo = Config.get("Ammo")
		local usable = { { "shell", "B12" } }
		local id, n = Drops.fitAmmo(ammo, "light", ammo.light.pack * 2, usable)
		t.eq(id, "shell", "converted to shells")
		t.eq(n, ammo.shell.pack * 2, "two packs stay two packs")
		local id2, n2 = Drops.fitAmmo(ammo, "shell", 7, usable)
		t.eq(id2, "shell", "usable type kept")
		t.eq(n2, 7, "amount kept")
		local id3 = Drops.fitAmmo(ammo, "light", 10, {})
		t.eq(id3, "light", "no gun carried: unchanged")
	end)

	t.test("every weapon's art mesh exists in the library; the E27 meshes are used", function()
		local lib = ServerStorage:FindFirstChild("ArtLibrary")
		local folder = lib and lib:FindFirstChild("Weapons")
		t.ok(folder ~= nil, "ArtLibrary/Weapons present")
		if not folder then
			return
		end
		local used = {}
		for id, w in Config.get("Weapons") do
			local key = WeaponArt.artKey(id, w)
			if key then
				used[key] = true
				local m = folder:FindFirstChild(key)
				t.ok(m ~= nil and m:FindFirstChildWhichIsA("MeshPart") ~= nil, id .. " mesh " .. key)
			end
		end
		for _, key in
			{
				"Revolver",
				"MachinePistol",
				"CoachGun",
				"RiotShotgun",
				"Bullpup",
				"BattleRifle",
				"Carbine",
				"SuppressedSniper",
				"AntiMateriel",
			}
		do
			t.ok(used[key], "new mesh in use: " .. key)
		end
	end)
end
