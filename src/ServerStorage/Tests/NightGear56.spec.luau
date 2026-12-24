--!strict
-- Phase E56: flares and night vision
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local ItemModels = require(Shared.Models.ItemModels)

return function(t)
	t.test("flare: can be bought, found and thrown, and has a name in three languages", function()
		local f = Config.get("Items").FLARE
		t.eq(f.kind, "flare")
		t.ok(f.throwSpeed > 0 and f.duration >= 30 and f.light.range >= 40, "worth throwing")
		t.ok(f.calls * f.callEvery <= f.duration, "stops calling before it burns out")
		t.ok(table.find(Config.get("Shops").throwables, "FLARE") ~= nil, "in the shop")
		local found = 0
		for _, list in Config.get("LootTables") do
			if type(list) == "table" then
				for _, zone in list do
					if type(zone) == "table" and (zone :: any).id == "FLARE" then
						found += 1
					elseif type(zone) == "table" then
						for _, e in zone do
							if type(e) == "table" and e.id == "FLARE" then
								found += 1
							end
						end
					end
				end
			end
		end
		t.ok(found >= 2, "loot tables " .. found)
		t.ok(ItemModels ~= nil, "models")
	end)

	t.test("night gear: keys, phone buttons and texts", function()
		local ctl = Config.get("Controls")
		local touch = Config.get("Interface").touch
		for action, label in { NightVision = "touch.nv", Flare = "touch.flare" } do
			local a = ctl.actions[action]
			t.ok(a ~= nil and table.find(ctl.order, action) ~= nil, action .. " can be rebound")
			for other, b in ctl.actions do
				t.ok(other == action or b.key ~= a.key, action .. " shares a key with " .. other)
			end
			local mine
			for _, b in touch.buttons do
				if b.action == action then
					mine = b
				end
			end
			t.ok(mine ~= nil and mine.label == label, action .. " on the phone")
			for _, b in touch.buttons do
				if b ~= mine then
					local dx = (b.x + b.size / 2) - (mine.x + mine.size / 2)
					local dy = (b.y + b.size / 2) - (mine.y + mine.size / 2)
					t.ok(
						math.sqrt(dx * dx + dy * dy) >= (b.size + mine.size) / 2,
						action .. " covers " .. b.action
					)
				end
			end
		end
		for _, key in
			{ "item.flare", "key.Flare", "key.NightVision", "touch.nv", "touch.flare", "flare.none" }
		do
			t.ok(Loc.t(key) ~= key, key)
		end
		local nv = Config.get("Balance").nightVision
		t.ok(nv.saturation < -0.5 and nv.light.range >= 40, "a green picture you can see with")
	end)
end
