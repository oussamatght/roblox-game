--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Survival = require(Shared.Logic.Survival)
local Config = require(Shared.Config)

return function(t)
	local cfg = Config.get("Balance").survival

	t.test("bleed chance grows with damage and is capped", function()
		t.ok(Survival.bleedChance(cfg, 40) > Survival.bleedChance(cfg, 5))
		t.ok(Survival.bleedChance(cfg, 100000) <= 0.9)
		t.ok(Survival.bleedChance(cfg, -5) >= 0)
	end)

	t.test("bleed stacks cap and scale damage", function()
		local s = 0
		for _ = 1, 10 do
			s = Survival.addBleed(cfg, s)
		end
		t.eq(s, cfg.bleedMaxStacks)
		t.near(Survival.bleedDamage(cfg, 2, 1), cfg.bleedDps * 2, 1e-6)
		t.eq(Survival.bleedDamage(cfg, 0, 1), 0)
	end)

	t.test("battery drains only while lit and never below zero", function()
		t.eq(Survival.batteryAfter(cfg, 50, 10, false), 50)
		t.near(Survival.batteryAfter(cfg, 50, 10, true), 50 - cfg.batteryDrain * 10, 1e-6)
		t.eq(Survival.batteryAfter(cfg, 1, 1000, true), 0)
	end)

	t.test("food regen pays out exactly its total", function()
		local item = Config.get("Items").CANNED_FOOD
		local remaining, total = item.duration, 0
		while remaining > 0 do
			local heal
			heal, remaining = Survival.regenTick(item.regen, remaining, 0.7)
			total += heal
		end
		t.near(total, item.regen * item.duration, 1e-6)
	end)

	t.test("giving items checks range, stock, receiver stack and self", function()
		t.eq(select(2, Survival.canGive(cfg, 3, 0, 6, 1, cfg.giveRange + 1, false)), "range")
		t.eq(select(2, Survival.canGive(cfg, 0, 0, 6, 1, 2, false)), "none")
		t.eq(select(2, Survival.canGive(cfg, 3, 6, 6, 1, 2, false)), "full")
		t.eq(select(2, Survival.canGive(cfg, 3, 0, 6, 1, 2, true)), "self")
		t.ok((Survival.canGive(cfg, 3, 5, 6, 1, 2, false)))
	end)

	t.test("recipes with materials reference craftable material items", function()
		local items = Config.get("Items")
		local n = 0
		for _, r in Config.get("Shops").recipes do
			for mat in r.materials or {} do
				t.eq(items[mat].kind, "material")
				n += 1
			end
		end
		t.ok(n >= 4)
		local ok, missing = Survival.hasMaterials({ CLOTH = 1 }, { CLOTH = 2 })
		t.eq(ok, false)
		t.eq(missing, "CLOTH")
		t.ok((Survival.hasMaterials({ CLOTH = 2, PARTS = 9 }, { CLOTH = 2 })))
	end)
end
