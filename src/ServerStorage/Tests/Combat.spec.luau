--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Combat = require(Shared.Logic.Combat)
local Ammo = require(Shared.Logic.Ammo)
local History = require(Shared.Logic.History)
local HitScan = require(Shared.Logic.HitScan)
local Stats = require(Shared.Logic.Stats)
local Recoil = require(Shared.Logic.Recoil)
local Config = require(Shared.Config)

return function(t)
	local vg7 = Config.get("Weapons").VG7
	t.test("damage falls off with distance and headshots multiply", function()
		local near = Combat.damage(vg7, 10, false)
		local far = Combat.damage(vg7, vg7.falloffEnd + 50, false)
		t.near(near, vg7.damage)
		t.near(far, vg7.damage * vg7.falloffMin, 1e-6)
		t.near(Combat.damage(vg7, 10, true), vg7.damage * vg7.headMult)
	end)
	t.test("armor reduces damage unless penetrated", function()
		local lowPen =
			{ damage = 100, headMult = 1, falloffStart = 100, falloffEnd = 200, falloffMin = 1, pen = 0 }
		local fullPen =
			{ damage = 100, headMult = 1, falloffStart = 100, falloffEnd = 200, falloffMin = 1, pen = 1 }
		t.near(Combat.damage(lowPen, 5, false, 0.5), 50)
		t.near(Combat.damage(fullPen, 5, false, 0.5), 100)
	end)
	t.test("fire admission rejects rapid fire, empty and reloading", function()
		local s = { lastShot = 0, ammo = 5, reloadingUntil = 0 }
		t.ok(Combat.admit(s, vg7, 1, 0.9))
		s.lastShot = 1
		local ok, why = Combat.admit(s, vg7, 1.01, 0.9)
		t.ok(not ok and why == "rate")
		s.ammo = 0
		local _, w2 = Combat.admit(s, vg7, 5, 0.9)
		t.eq(w2, "empty")
		s.ammo, s.reloadingUntil = 3, 10
		local _, w3 = Combat.admit(s, vg7, 5, 0.9)
		t.eq(w3, "reloading")
	end)
	t.test("every weapon kills a 100hp target in a sane time (TTK 0.2s-4s at close range)", function()
		for id, w in Config.get("Weapons") do
			if w.kind == "hitscan" and w.category ~= "sniper" then
				local perShot = Combat.damage(w, 15, false, 0) * w.pellets * 0.7 -- assume 70% pellets land
				local shots = math.ceil(100 / perShot)
				local ttk = (shots - 1) * Combat.interval(w.rpm)
				t.ok(ttk <= 4 and shots <= 40, id .. " TTK " .. ttk)
			end
		end
	end)
	t.test("reload arithmetic", function()
		local m, r = Ammo.reload(0, 90, 30, false)
		t.eq({ m, r }, { 30, 60 })
		local m2, r2 = Ammo.reload(10, 15, 30, true)
		t.eq({ m2, r2 }, { 25, 0 })
		local m3, r3 = Ammo.reload(31, 50, 30, true)
		t.eq({ m3, r3 }, { 31, 50 })
		t.ok(not Ammo.canReload(30, 50, 30))
	end)
	t.test("history interpolates and clamps", function()
		local h = History.new(0.5)
		h:push(0, Vector3.new(0, 0, 0))
		h:push(1, Vector3.new(10, 0, 0))
		t.near(h:positionAt(0.5).X, 5)
		t.near(h:positionAt(-5).X, 0)
		t.near(h:positionAt(9).X, 10)
	end)
	t.test("ray vs sphere/capsule", function()
		local o, d = Vector3.new(0, 0, 0), Vector3.new(0, 0, -1)
		t.near(HitScan.raySphere(o, d, Vector3.new(0, 0, -10), 1) :: number, 9)
		t.eq(HitScan.raySphere(o, d, Vector3.new(5, 0, -10), 1), nil)
		t.ok(HitScan.rayCapsule(o, d, Vector3.new(0, -2, -10), Vector3.new(0, 2, -10), 1) ~= nil)
		t.eq(HitScan.rayCapsule(o, d, Vector3.new(3, -2, -10), Vector3.new(3, 2, -10), 1), nil)
	end)
	t.test("cone perturbation stays within angle", function()
		local dir = Vector3.new(0, 0, -1)
		for i = 1, 20 do
			local p = HitScan.conePerturb(dir, math.rad(5), (i * 0.37) % 1, (i * 0.61) % 1)
			t.ok(math.deg(math.acos(math.clamp(p:Dot(dir), -1, 1))) <= 5.001)
		end
	end)
	t.test("attachments apply multipliers without mutating config", function()
		local att = Config.get("Attachments")
		local eff = Stats.effective(vg7, { muzzle = "SUPPRESSOR", mag = "EXT_MAG" }, att)
		t.ok(eff.noise < vg7.noise * 0.3)
		t.eq(eff.mag, 42)
		t.eq(vg7.mag, 30)
		t.ok(eff.suppressed)
	end)
	t.test("recoil pattern cycles and heat is bounded", function()
		local pat = { { 1, 0 }, { 2, 1 } }
		t.eq({ Recoil.kick(pat, 3, 1) }, { 1, 0 })
		local h = 0
		for _ = 1, 100 do
			h = Recoil.heat(h, 0, 0, true, 1)
		end
		t.ok(h <= 3)
	end)
end
