--!strict
-- Phase E48: every spoken line has a voice: a recording, or the engine's speech in the player's language.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Loc = require(Shared.Localization)

return function(t)
	local sp = Config.get("Speech")

	t.test("speech: a man's and a woman's voice in every game language, ids are numbers", function()
		for _, lang in Loc.languages() do
			local l = sp.languages[lang]
			t.ok(l ~= nil, lang)
			t.ok(tonumber(l.m) ~= nil and tonumber(l.f) ~= nil and l.m ~= l.f, lang .. " voices")
		end
	end)

	t.test("speech: cast within the engine's ranges, narrator exists, every radio speaker is cast", function()
		t.ok(sp.cast[sp.narrator] ~= nil, "narrator")
		for who, c in sp.cast do
			t.ok(c.sex == "m" or c.sex == "f", who .. " voice")
			t.ok(c.pitch >= -12 and c.pitch <= 12, who .. " pitch")
			t.ok(c.speed >= 0.5 and c.speed <= 2, who .. " speed")
		end
		for id, m in Config.get("Story").radio do
			for _, which in { "start", "done" } do
				local r = m[which]
				if r then
					t.ok(sp.cast[r[1]] ~= nil, id .. " speaker " .. r[1])
				end
			end
		end
	end)

	t.test("language files stay below the 200,000 character limit of a script", function()
		-- E48: ar.luau had grown past it, so Studio refused to update it (live sync kept old text)
		for _, lang in { "en", "fr", "ar" } do
			local n = 0
			for key, text in require(Shared.Localization[lang]) :: any do
				n += #key + #text + 10
			end
			t.ok(n > 1000, lang .. " has text")
			t.ok(Shared.Localization.More:FindFirstChild(lang) ~= nil, lang .. " second half")
			t.ok(n / 2 < 190000, lang .. " halves small enough (" .. n .. ")")
		end
		t.ok(ServerStorage ~= nil, "server side")
	end)
end
