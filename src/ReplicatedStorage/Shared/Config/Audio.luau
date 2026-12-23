--!strict
-- Sound ids. EMPTY STRING = not yet uploaded (PLACEHOLDER: the game stays silent for that slot). Never invent ids.
-- Phase E15b: every slot has an ORIGINAL synthesized sound made by tools/sfx/gen_sfx.py (no samples, no third-party
-- audio) in assets/audio/<group>/<name>.wav. Upload them (docs/MANUAL_STEPS.md "Upload the original sounds") and
-- paste each "rbxassetid://<id>" below; the file for each slot is named in the trailing comment.
-- Weapons and zombies share sounds by category (WEAPON_SFX / ZOMBIE_SFX), so ~62 uploads cover every slot.
local WEAPON_SFX = {
	fire = {
		pistol = "rbxassetid://131440004576946", -- weapons/fire_pistol.wav
		smg = "rbxassetid://88838533623687", -- weapons/fire_smg.wav
		assault = "rbxassetid://95915627983611", -- weapons/fire_assault.wav
		lmg = "rbxassetid://95040021242107", -- weapons/fire_lmg.wav
		sniper = "rbxassetid://98654299067669", -- weapons/fire_sniper.wav
		shotgun = "rbxassetid://131194446202188", -- weapons/fire_shotgun.wav
		special = "rbxassetid://136801470269927", -- weapons/fire_launcher.wav
		melee = "rbxassetid://84295649410508", -- weapons/melee_swing.wav
	},
	fireSuppressed = "rbxassetid://112408189761178", -- weapons/fire_suppressed.wav
	reload = "rbxassetid://83833267300139", -- weapons/reload.wav
	reloadShell = "rbxassetid://100784126977303", -- weapons/reload_shell.wav (shotguns load shell by shell)
	empty = "rbxassetid://77647566108114", -- weapons/empty.wav
	equip = "rbxassetid://104597027730393", -- weapons/equip.wav
}
local ZOMBIE_SFX = {
	idle = "rbxassetid://70377205314712", -- zombies/idle.wav
	alert = "rbxassetid://128216084481184", -- zombies/alert.wav
	attack = "rbxassetid://92867567785782", -- zombies/attack.wav
	hurt = "rbxassetid://106205123709912", -- zombies/hurt.wav
	death = "rbxassetid://82417616106388", -- zombies/death.wav
	bossRoar = "rbxassetid://131036332767081", -- zombies/boss_roar.wav (bosses use it for alert)
}
local data = {
	weapons = {}, -- weaponId -> { fire, fireSuppressed, reload, empty, equip }
	ui = {
		click = "rbxassetid://111850473658317",
		hover = "rbxassetid://104016875703264",
		notify = "rbxassetid://135622803948907",
		levelup = "rbxassetid://137243736315195",
		hit = "rbxassetid://131621467214386",
		headshot = "rbxassetid://75227946306133",
		kill = "rbxassetid://103946930842814",
	}, -- ui/<name>.wav
	zombies = {}, -- zombieId -> { idle, alert, attack, hurt, death }
	vehicles = { -- vehicles/<name>.wav (engine and rotor loop)
		engine = "rbxassetid://90729304654204",
		horn = "rbxassetid://126107755274021",
		crash = "rbxassetid://99112860905116",
		mg = "rbxassetid://126051749905552",
		cannon = "rbxassetid://111985316466119",
		explode = "rbxassetid://91810476591196",
		rotor = "rbxassetid://79578587957705",
		winch = "rbxassetid://104117761630805",
	},
	ambience = { -- ambience/<name>.wav (quiet loops)
		Safe = "rbxassetid://119961973670366",
		Exploration = "rbxassetid://95978150238851",
		Tension = "rbxassetid://135234240130533",
		Combat = "rbxassetid://90532277725402",
		Boss = "rbxassetid://117455447315545",
		Night = "rbxassetid://113172485483394",
		rain = "rbxassetid://82605180744527",
		wind = "rbxassetid://78696823027990",
	},
	radio = {
		open = "rbxassetid://111627274213577",
		close = "rbxassetid://138003647018952",
		static = "rbxassetid://124576563808232",
	}, -- radio/<name>.wav
	-- Phase E10: footsteps per surface category (Config/Immersion.surfaces) -> footsteps/<name>.wav, and world sounds
	-- (doors, wildlife, wind gusts, buzzing lights) -> world/<name>.wav
	footsteps = {
		hard = "rbxassetid://125897526391274",
		metal = "rbxassetid://129111202253653",
		wood = "rbxassetid://103481720118035",
		dirt = "rbxassetid://104332845588871",
		grass = "rbxassetid://84864378049209",
		sand = "rbxassetid://94351089924191",
		snow = "rbxassetid://81581452942694",
		water = "rbxassetid://113183179126322",
	},
	world = {
		doorOpen = "rbxassetid://72920649908671",
		doorClose = "rbxassetid://137035190211244",
		doorBreak = "rbxassetid://134967009305067",
		crow = "rbxassetid://124745849186973",
		crowFlush = "rbxassetid://117083190622638",
		rat = "rbxassetid://105009387928405",
		windGust = "rbxassetid://88051506764387",
		lightBuzz = "rbxassetid://121789977595018",
	},
	-- volumes and engine-loop pitch (no magic numbers in controllers)
	mix = {
		ui = { default = 0.5, hover = 0.2, click = 0.4, levelup = 0.7 },
		engineVolume = 0.45,
		enginePitchMin = 0.75,
		enginePitchPerStud = 0.012,
		enginePitchMax = 1.8,
		rotorPitchMin = 0.55,
		rotorPitchPerRpm = 0.6,
	},
	-- Phase E17: the mixer on the Audio API (Shared/Audio/Mix + MixController). Buses: music, ambience, voice, ui and
	-- world (everything heard in 3D through the camera listener, plus 2D effects). Gains are linear (1 = unchanged).
	mixer = {
		group = "Echo", -- AudioInteractionGroup shared by our listener and emitters (ignores any default listener)
		voices = 32, -- pooled one-shot voices; the oldest is reused when all are busy
		bus = { music = 0.5, ambience = 0.8, voice = 1, ui = 0.8, world = 1 }, -- bus gain before the player's sliders
		-- slider -> buses it scales (master scales everything)
		sliders = { music = { "music" }, sfx = { "world", "ui", "ambience" }, voice = { "voice" } },
		-- distance rolloff per sound kind: { full volume up to, silent at } in studs
		ranges = {
			default = { 12, 260 },
			gun = { 25, 900 }, -- gunfire carries across the map
			explosion = { 40, 1400 },
			step = { 4, 80 },
			zombie = { 8, 160 },
			engine = { 10, 320 },
			world = { 6, 140 },
		},
		rolloff = 0.9, -- exponent of the inverse-distance curve (1 = physical inverse distance)
		curvePoints = 7, -- points in each emitter's distance curve
		airCut = -16, -- dB of treble lost at the far end of a sound's range (distant shots sound dull)
		duck = { voice = 0.45, cinematic = 0.3, speed = 5 }, -- music/ambience gain while someone speaks / a scene plays
		reverb = {
			outdoor = { wet = -34, decay = 2.2, density = 0.6 }, -- faint open-air tail
			indoor = { wet = -9, decay = 0.85, density = 1 }, -- small room
			speed = 3,
		},
		-- low health: the world goes dull (treble and mids cut); downed is stronger
		hurt = { below = 0.3, high = -18, mid = -5, downedHigh = -28, downedMid = -10 },
		-- a close explosion: near-deafness that fades out
		shock = { radius = 45, seconds = 3, high = -32, mid = -12 },
		limiter = { threshold = -8, ratio = 10, attack = 0.004, release = 0.18 },
	},
}
for id, w in require(script.Parent.Weapons).data do
	local cat = (w :: any).category
	data.weapons[id] = {
		fire = WEAPON_SFX.fire[cat] or WEAPON_SFX.fire.assault,
		fireSuppressed = WEAPON_SFX.fireSuppressed,
		reload = if cat == "shotgun" then WEAPON_SFX.reloadShell else WEAPON_SFX.reload,
		empty = WEAPON_SFX.empty,
		equip = WEAPON_SFX.equip,
	}
end
for id, z in require(script.Parent.Zombies).data do
	local boss = (z :: any).tier == "boss" or (z :: any).tier == "miniboss"
	data.zombies[id] = {
		idle = ZOMBIE_SFX.idle,
		alert = if boss then ZOMBIE_SFX.bossRoar else ZOMBIE_SFX.alert,
		attack = ZOMBIE_SFX.attack,
		hurt = ZOMBIE_SFX.hurt,
		death = ZOMBIE_SFX.death,
	}
end
return {
	schema = {
		weapons = "table",
		ui = "table",
		zombies = "table",
		vehicles = "table",
		ambience = "table",
		radio = "table",
		footsteps = "table",
		world = "table",
		mix = "table",
		mixer = "table",
	},
	data = data,
}
