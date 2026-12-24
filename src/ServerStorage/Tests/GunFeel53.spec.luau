--!strict
-- Phase E53: how a gun is held and moves in first person (Logic/GunFeel, Logic/VMAnim.shells, Logic/Ammo.reloadTime).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GunFeel = require(Shared.Logic.GunFeel)
local VMAnim = require(Shared.Logic.VMAnim)
local Ammo = require(Shared.Logic.Ammo)

return function(t)
	local va = Config.get("ViewmodelAnim")
	local feel = va.feel

	t.test("hold: the gloved 3D arm exists and has a length and a grip", function()
		local art = ServerStorage.ArtLibrary.Props:FindFirstChild("ArmGlove")
		t.ok(art ~= nil and art:FindFirstChildWhichIsA("MeshPart") ~= nil, "mesh")
		local m = Config.get("Viewmodel").arms.mesh
		t.ok(m.length > 0.8 and m.length < 1.5, "size of a human arm on screen")
		t.ok(m.grip[2] > 0 and m.grip[2] < 0.5, "the fingers are at the upper end")
	end)

	t.test("feel: raising the sights starts and ends exactly at rest", function()
		local k0, a = GunFeel.raise(feel, 0)
		local k1, b = GunFeel.raise(feel, 1)
		t.eq(k0, 0, "hip")
		t.eq(k1, 1, "sights")
		t.ok(a.pos.Magnitude < 1e-6 and b.pos.Magnitude < 1e-6, "no offset at either end")
		local half, mid = GunFeel.raise(feel, 0.5)
		t.ok(half > 0.5, "quick start")
		t.ok(mid.pos.Y < 0, "dips on the way")
	end)

	t.test("feel: aiming calms breathing, steps and strafing, so the sights stay on the target", function()
		local function size(o: GunFeel.Offset): number
			return o.pos.Magnitude + o.rot.Magnitude
		end
		for i = 0, 40 do
			local at = i * 0.37
			t.ok(
				size(GunFeel.breath(feel, at, 1)) <= size(GunFeel.breath(feel, at, 0)) * 0.3 + 1e-9,
				"breath"
			)
			t.ok(
				size(GunFeel.walk(feel, at, 1, 1)) <= size(GunFeel.walk(feel, at, 1, 0)) * 0.3 + 1e-9,
				"walk"
			)
			t.ok(GunFeel.breath(feel, at, 1).rot.Magnitude < 0.2, "steady behind the sights")
		end
		t.ok(size(GunFeel.walk(feel, 1, 0, 0)) < 1e-9, "standing still: no steps")
		t.ok(GunFeel.drag(feel, 1, 0, 0, 0).pos.X < 0, "moving right, the gun trails left")
		t.ok(GunFeel.drag(feel, 0, 0, -200, 0).pos.Y <= feel.drag.fallMax + 1e-6, "a long fall is limited")
	end)

	t.test("feel: every beat of a clip is felt once, whatever the frame rate", function()
		for set, c in va.clips do
			for name, clip in c do
				if name ~= "attacks" and clip.beats then
					local want = GunFeel.beats(clip.beats, 0, 1)
					for _, frames in { 7, 31, 240 } do
						local sum = 0
						for i = 1, frames do
							sum += GunFeel.beats(clip.beats, (i - 1) / frames, i / frames)
						end
						t.near(sum, want, 1e-6, set .. "." .. name .. " at " .. frames)
					end
				end
			end
		end
	end)

	t.test("shells: one shell in the hand per missing round, the clip starts and ends at rest", function()
		for _, n in { 1, 3, 8 } do
			for _, pump in { false, true } do
				local keys, beats = VMAnim.shells(va.shells, n, pump)
				local last = -1
				for _, key in keys do
					t.ok(key.t > last and key.t <= 1, "keys in order")
					last = key.t
				end
				local shown, before = 0, false
				for i = 0, 2000 do
					local on = VMAnim.sample(keys, i / 2000).mag > 0.5
					if on and not before then
						shown += 1
					end
					before = on
				end
				t.eq(shown, n, n .. " shells")
				t.eq(#beats, n + (if pump then 2 else 0), "beats")
				t.ok(VMAnim.sample(keys, 0).pos.Magnitude < 1e-6, "start")
				t.ok(VMAnim.sample(keys, 1).pos.Magnitude < 1e-6, "end")
			end
		end
	end)

	t.test("reload time: per shell for tube shotguns, whole magazine for everything else", function()
		local tubes = 0
		for id, w in Config.get("Weapons") do
			if w.kind ~= "melee" then
				local full, n = Ammo.reloadTime(w, 0, 999)
				if w.shellByShell then
					tubes += 1
					t.eq(n, w.mag, id .. " all shells")
					local one = Ammo.reloadTime(w, w.mag - 1, 999)
					t.ok(one < full * 0.6, id .. " topping up is quick")
					t.ok(full >= 1.2 and full <= 4.5, id .. " full tube takes " .. full)
					local _, few = Ammo.reloadTime(w, 0, 2)
					t.eq(few, 2, id .. " only what is left in the bag")
				else
					t.eq(n, 0, id .. " magazine")
					t.eq(full, w.reloadEmpty, id .. " time")
				end
				t.ok(full > 0.6, id .. " can be seen")
			end
		end
		t.ok(tubes >= 5, "tube shotguns")
	end)
end
