--!strict
-- Phase E30a: each world boss's own identity. Owner: "I see the same boss in every world, make every world with a
-- unique boss". The bosses always had their own ids and textured bodies (ArtLibrary/Creatures), but the textures
-- stream in late, so for the first seconds they all showed as the same white statue, and every boss had the same
-- two-shot entrance. Now every boss gets:
--   aura    : outline + glow colour on its body (BossService) and the colour of its entrance effects
--   style   : the camera move of its own entrance film (Config/Story builds reveal_<id>):
--             charge = low push-in at its feet, orbit = sweeping side move, crane = high drop down to it,
--             rise = from the ground up its body
--   fx      : the effects of its entrance shot (CutsceneController kinds; coloured with `aura` when they take a colour)
--   tag     : loc key of its one-line title ("boss.tag.<id>"), shown on its film card and the boss bar
-- Bosses with a hand-made film (Story.bossFilms, The Origin) keep it; they still get the aura.
local looks: { [string]: any } = {
	Abomination = { aura = { 200, 60, 90 }, style = "charge", fx = { "smoke", "flash", "explosion" } },
	IronJuggernaut = { aura = { 255, 150, 50 }, style = "crane", fx = { "sparks", "explosion", "smoke" } },
	TheStalker = { aura = { 120, 220, 120 }, style = "orbit", fx = { "smoke", "flash" } },
	TheScreamer = { aura = { 255, 90, 200 }, style = "rise", fx = { "ring", "flash", "smoke" } },
	FrozenBeast = { aura = { 140, 220, 255 }, style = "crane", fx = { "smoke", "ring", "flash" } },
	Leviathan = { aura = { 40, 200, 170 }, style = "rise", fx = { "smoke", "lightning", "ring" } },
	Prototype = { aura = { 255, 255, 255 }, style = "orbit", fx = { "beam", "flash", "sparks" } },
	GeneralIronclad = { aura = { 200, 170, 90 }, style = "charge", fx = { "explosion", "fire", "flare" } },
	Meltdown = { aura = { 150, 255, 60 }, style = "rise", fx = { "fire", "ring", "flash" } },
	TunnelMaw = { aura = { 180, 120, 70 }, style = "charge", fx = { "smoke", "explosion", "smoke" } },
	QuarryColossus = { aura = { 230, 190, 120 }, style = "crane", fx = { "explosion", "smoke", "ring" } },
	HollowReaper = { aura = { 255, 130, 30 }, style = "orbit", fx = { "fire", "lightning", "smoke" } },
	PatientGenesis = { aura = { 90, 255, 200 }, style = "rise", fx = { "beam", "sparks", "flash" } },
	StormTyrant = { aura = { 120, 160, 255 }, style = "crane", fx = { "lightning", "ring", "flash" } },
	TheDynamo = { aura = { 80, 180, 255 }, style = "orbit", fx = { "sparks", "lightning", "ring" } },
	WardenZero = { aura = { 255, 60, 40 }, style = "charge", fx = { "flare", "flash", "smoke" } },
	AbyssalKing = { aura = { 30, 120, 255 }, style = "rise", fx = { "ring", "smoke", "lightning" } },
	Eclipse = { aura = { 150, 80, 255 }, style = "orbit", fx = { "beam", "ring", "flash" } },
	TheOverseer = { aura = { 255, 220, 80 }, style = "crane", fx = { "beam", "flash", "sparks" } }, -- world 19 (off)
	TheOrigin = { aura = { 255, 30, 60 }, style = "rise", fx = { "beam", "ring", "lightning" } },
}

local data = {
	looks = looks,
	-- Highlight on the boss body (outline in its aura colour, a faint fill so the textures stay readable)
	outline = { fillTransparency = 0.88, outlineTransparency = 0.15 },
	glow = { range = 22, brightness = 2.2 }, -- PointLight in the boss's torso
	preload = true, -- clients load every boss/creature texture in the background so no boss shows up white
}

local schema = {
	looks = "table",
	outline = { fillTransparency = "number", outlineTransparency = "number" },
	glow = { range = "number", brightness = "number" },
	preload = "boolean",
}

return { data = data, schema = schema }
