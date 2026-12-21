--!strict
-- Phase E17: the Audio API mixer. Pure math (Logic/AudioCurve) and the mixer config (Config/Audio.mixer). The
-- instance graph itself is client-only (Shared/Audio/Mix) and is checked in a Studio playtest (docs/PLAYTEST.md).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local AudioCurve = require(Shared.Logic.AudioCurve)
local Loc = require(Shared.Localization)

return function(t)
	t.test("E17 audio: distance curves are full near, fall monotonically and reach silence", function()
		local m = Config.get("Audio").mixer
		for kind, range in m.ranges do
			t.ok(range[1] > 0 and range[2] > range[1], kind .. " range")
			local c = AudioCurve.curve(range, m.rolloff, m.curvePoints)
			t.eq(c[0], 1, kind .. " full at 0")
			t.eq(c[range[1]], 1, kind .. " full at near")
			t.eq(c[range[2]], 0, kind .. " silent at far")
			local ds = {}
			for d in c do
				table.insert(ds, d)
			end
			table.sort(ds)
			t.ok(#ds >= m.curvePoints, kind .. " point count")
			for i = 2, #ds do
				t.ok(c[ds[i]] <= c[ds[i - 1]] + 1e-9, kind .. " falls at " .. math.floor(ds[i]))
			end
		end
		t.ok(m.ranges.gun[2] > m.ranges.step[2] * 5, "gunfire carries much further than footsteps")
		t.ok(m.ranges.explosion[2] >= m.ranges.gun[2], "explosions carry furthest")
	end)

	t.test("E17 audio: air absorption, bus gains, ducking and muffle", function()
		local m = Config.get("Audio").mixer
		local r = m.ranges.gun
		t.eq(AudioCurve.air(r[1] * 0.5, r, m.airCut), 0, "no treble loss close by")
		t.eq(AudioCurve.air(r[2] * 2, r, m.airCut), m.airCut, "full treble loss past the far end")
		local mid = AudioCurve.air((r[1] + r[2]) / 2, r, m.airCut)
		t.ok(mid < 0 and mid > m.airCut, "partial loss half way")
		local vals = { music = 0.5, sfx = 0.25, voice = 1 }
		t.near(
			AudioCurve.gain("music", m.bus, m.sliders, vals, 1, 1),
			m.bus.music * 0.5,
			1e-6,
			"music slider"
		)
		t.near(
			AudioCurve.gain("world", m.bus, m.sliders, vals, 0.5, 1),
			m.bus.world * 0.25 * 0.5,
			1e-6,
			"sfx x master"
		)
		t.near(
			AudioCurve.gain("music", m.bus, m.sliders, vals, 1, m.duck.voice),
			m.bus.music * 0.5 * m.duck.voice,
			1e-6,
			"duck"
		)
		t.near(
			AudioCurve.gain("voice", m.bus, m.sliders, vals, 1, m.duck.voice),
			m.bus.voice,
			1e-6,
			"voices are never ducked"
		)
		t.eq(AudioCurve.gain("ui", m.bus, m.sliders, vals, 0, 1), 0, "master 0 = silence")
		local h, md = AudioCurve.muffle(m, 1, false, 0)
		t.ok(h == 0 and md == 0, "healthy and calm: clear")
		local h2 = AudioCurve.muffle(m, m.hurt.below / 2, false, 0)
		t.ok(h2 < 0 and h2 > m.hurt.high, "hurt: partly muffled")
		t.eq((AudioCurve.muffle(m, 1, true, 0)), m.hurt.downedHigh, "downed: strongest hurt muffle")
		t.eq((AudioCurve.muffle(m, 1, false, 1)), m.shock.high, "fresh blast: shell shock")
		t.ok(m.shock.high <= m.hurt.downedHigh, "shell shock is the deepest muffle")
	end)

	t.test("E17 audio: mixer config, sliders and the voice slider label", function()
		local m = Config.get("Audio").mixer
		for _, bus in { "music", "ambience", "voice", "ui", "world" } do
			t.ok(type(m.bus[bus]) == "number" and m.bus[bus] > 0, "bus " .. bus)
		end
		for slider, buses in m.sliders do
			t.ok(Loc.has("set." .. slider), "slider label " .. slider)
			for _, b in buses do
				t.ok(m.bus[b] ~= nil, slider .. " scales a real bus " .. b)
			end
		end
		t.ok(m.voices >= 8 and m.voices <= 64, "voice pool size")
		t.ok(m.group ~= "", "interaction group")
		t.ok(m.reverb.indoor.wet > m.reverb.outdoor.wet, "rooms are wetter than open air")
		t.ok(m.reverb.indoor.decay < m.reverb.outdoor.decay, "small rooms decay faster")
	end)
end
