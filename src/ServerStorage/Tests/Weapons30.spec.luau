--!strict
-- Phase E30: attachments change real numbers (the server's shot math), the bars show those changes, sniper-class guns
-- carry a real scope, attachments are drawn on the gun, eight new guns, drop / pick up support data.
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)
local Stats = require(Shared.Logic.Stats)
local Combat = require(Shared.Logic.Combat)
local WeaponStats = require(Shared.Logic.WeaponStats)
local AttachmentModels = require(Shared.Models.AttachmentModels)
local ProfileSchema = require(Shared.Logic.ProfileSchema)

return function(t)
	local weapons, atts = Config.get("Weapons"), Config.get("Attachments")

	t.test(
		"a stabilizer really steadies the gun: less recoil and spread in the server's shot math",
		function()
			local w = weapons.VG7
			local base = Stats.effective(w, nil, atts)
			local stab = Stats.effective(w, { under = "STABILIZER" }, atts)
			t.ok(stab.recoilPitch < base.recoilPitch and stab.recoilYaw < base.recoilYaw, "less recoil")
			t.ok(
				Combat.spread(stab, true, false, false, 0) < Combat.spread(base, true, false, false, 0),
				"tighter aim"
			)
			t.ok(
				Combat.spread(stab, false, true, false, 0.5) < Combat.spread(base, false, true, false, 0.5),
				"tighter hip"
			)
			t.ok(stab.adsTime > base.adsTime, "slower to aim (the trade-off)")
			-- the bars show the same change: control and accuracy up (green), aim speed down (red)
			local by: { [string]: any } = {}
			for _, b in WeaponStats.compare(base, stab) do
				by[b.key] = b
			end
			t.ok(by.control.after > by.control.value, "control bar up")
			t.ok(by.accuracy.after > by.accuracy.value, "accuracy bar up")
			t.ok(by.handling.after < by.handling.value, "aim speed bar down")
			t.eq(by.damage.after, by.damage.value, "damage unchanged")
		end
	)

	t.test("other attachments change what hits the infected: damage, range, magazine, reload", function()
		local w = weapons.VG7
		local base = Stats.effective(w, nil, atts)
		local sup = Stats.effective(w, { muzzle = "SUPPRESSOR" }, atts)
		t.ok(
			Combat.damage(sup, 10, false, 0) < Combat.damage(base, 10, false, 0),
			"suppressor: a bit less damage"
		)
		t.ok(sup.suppressed and not base.suppressed, "suppressor: quiet")
		local ext = Stats.effective(w, { mag = "EXT_MAG" }, atts)
		t.ok(ext.mag > base.mag, "extended magazine")
		local fast = Stats.effective(w, { mag = "FAST_MAG" }, atts)
		t.ok(fast.reload < base.reload and fast.reloadEmpty < base.reloadEmpty, "fast mag reloads faster")
		local brake = Stats.effective(w, { muzzle = "MUZZLE_BRAKE" }, atts)
		t.ok(brake.range > base.range and brake.recoilPitch < base.recoilPitch, "muzzle brake")
	end)

	t.test("every sniper-class gun has a real scope; a fitted optic replaces it", function()
		for id, w in weapons do
			if w.category == "sniper" then
				t.ok(w.builtinOptic ~= nil and atts[w.builtinOptic] ~= nil, id .. " scope")
				local e = Stats.effective(w, nil, atts)
				t.ok(e.adsFov <= 0.5, id .. " zooms through its scope (" .. e.adsFov .. ")")
				t.eq(e.optic, w.builtinOptic, id .. " optic in use")
				local dot = Stats.effective(w, { optic = "RED_DOT" }, atts)
				t.eq(dot.optic, "RED_DOT", id .. " red dot replaces the scope")
			end
		end
		t.eq(weapons.LW2.builtinOptic, "SCOPE8", "bolt rifle: 8x")
		t.eq(weapons.H14.builtinOptic, "SCOPE4", "marksman rifle: 4x")
		t.ok(Stats.effective(weapons.VG7, nil, atts).optic == nil, "rifles have iron sights")
	end)

	t.test("attachments are drawn on the gun at its optic / muzzle / underbarrel points", function()
		local MF = require(ServerStorage.ModelFactory.Weapons)
		local hornet = MF.build("HORNET", weapons.HORNET)
		for id, a in atts do
			t.ok(AttachmentModels.LOOKS[a.look] ~= nil, id .. " has a look")
			local n = AttachmentModels.fit(hornet, { [a.slot] = id }, atts)
			t.ok(n > 0, id .. " drawn (" .. n .. " parts)")
		end
		AttachmentModels.clear(hornet)
		for _, d in hornet:GetDescendants() do
			t.ok(not d:GetAttribute("AttachmentPart"), "cleared")
		end
		hornet:Destroy()
		local sniper = MF.build("LW2", weapons.LW2)
		AttachmentModels.fit(sniper, Stats.fitted(weapons.LW2, nil), atts)
		t.ok(sniper:FindFirstChild("Att_ScopeTube") ~= nil, "the sniper shows its scope")
		local parts = 0
		for _, d in sniper:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
			end
		end
		t.ok(parts < 150, "viewmodel budget " .. parts)
		sniper:Destroy()
	end)

	t.test("eight new guns, sold by world, named in three languages; attachments are saved", function()
		local camp = Config.get("Campaign")
		for _, id in { "WASP", "MAMBA", "RAVAGER", "WARHAMMER", "COBALT", "NOMAD", "LANCER", "DRAGOON" } do
			local w = weapons[id]
			t.ok(w ~= nil, id)
			t.ok(Loc.has(w.nameKey), id .. " name")
			t.ok(camp.weaponWorld[id] ~= nil and camp.weaponWorld[id] <= camp.finalWorld, id .. " world")
		end
		for id in atts do
			t.ok(Loc.has(atts[id].nameKey), id .. " name")
			t.ok(camp.attachmentWorld[id] ~= nil, id .. " world")
		end
		t.ok(type(ProfileSchema.default().attachments) == "table", "profile keeps fitted attachments")
		t.ok(Config.get("Controls").actions.DropWeapon ~= nil, "drop key")
		t.ok(Loc.has("drop.slotsfull") and Loc.has("drop.pickup"), "drop text")
	end)
end
