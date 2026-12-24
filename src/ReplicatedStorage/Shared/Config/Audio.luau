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
	gunfire = WEAPON_SFX.fire, -- by category: soldiers, turrets and machines that are no weapon of the player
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
		-- E48 horror places: dread while exploring, chase while fleeing, ritual for the boss. Tracks of Roblox's own
		-- licensed catalogue (APM Music), free to use in Roblox experiences; found with Studio's asset search.
		DreadA = "rbxassetid://1840639475", -- The Dark (a), APM
		DreadB = "rbxassetid://1842402327", -- Voices from the Underworld (d), APM
		DreadC = "rbxassetid://1839944937", -- Lying In Wait b, APM
		DreadD = "rbxassetid://1844251210", -- In The Shadows, APM
		DreadE = "rbxassetid://1847763593", -- Ghostly B, APM
		DreadF = "rbxassetid://9041782131", -- Dark Minds, APM
		DreadG = "rbxassetid://1839621885", -- Ominous, APM
		DreadH = "rbxassetid://1844939831", -- Cold Fear 18, APM
		ChaseA = "rbxassetid://1836485120", -- Kodo Dragon 30, APM
		ChaseB = "rbxassetid://1841122574", -- Close to the Edge (e), APM
		ChaseC = "rbxassetid://1848097665", -- Thunder Troops E, APM
		RitualA = "rbxassetid://1848110242", -- Demonic Ritual, APM
		RitualB = "rbxassetid://1846540035", -- Demonic Ritual A, APM
		RitualC = "rbxassetid://1839491003", -- Temple Of Doom, APM
	},
	-- E48 horror sound effects and place loops (APM Music / Pro Sound Effects, same catalogue)
	horror = {
		heartbeat = "rbxassetid://9043365842", -- HEARTBEAT 02 96BPM, APM
		roar = "rbxassetid://9113987603", -- Creature Vocal Roars 1, Pro Sound Effects
		growl = "rbxassetid://9113980319", -- Creature Mix Roar Growl 1, PSE
		scream = "rbxassetid://9043345728", -- HORROR SCREAM 06, APM
		stinger = "rbxassetid://9047014318", -- Beautiful Horror Stinger 1, APM
		hit = "rbxassetid://9041752524", -- Eyes Scream Horror Hit, APM
		seal = "rbxassetid://9113804436", -- Church Bell Tolling 1, PSE
		collapse = "rbxassetid://9114224675", -- Earthquake Explosion 5, PSE
		rocks = "rbxassetid://9113220485", -- Avalanche Rocky Destruction 1, PSE
		groan = "rbxassetid://9116638811", -- Metal Groans Twisting 6, PSE
		radio = "rbxassetid://9125774208", -- Police Radio Voices Static 1, PSE
		whispers = {
			"rbxassetid://9125440141", -- Vocal Whisper Wind Ghosts, PSE
			"rbxassetid://9114228578", -- Eerie Whispering Demon 4, PSE
			"rbxassetid://9114228524", -- Eerie Whispering Demon 2, PSE
			"rbxassetid://9043347334", -- DISTURBED WHISPERS 07, APM
		},
		ambient = {
			ward = "rbxassetid://9112844294", -- Prison Ambience 1, PSE
			lava = "rbxassetid://9112823197", -- Lava Rumble 1, PSE
			forest = "rbxassetid://9112837857", -- Night Jungle 3, PSE
			ship = "rbxassetid://9119414091", -- Spaceship Interior Constant 1, PSE
			wind = "rbxassetid://9114625552", -- Gods Wind Spooky Eerie 3, PSE
			deep = "rbxassetid://9112889917", -- Underwater Ambience 1, PSE
			machine = "rbxassetid://9112889082", -- Transformer Hum 1, PSE
			war = "rbxassetid://9112892993", -- Warfare Composite 601, PSE
			tunnel = "rbxassetid://9112775624", -- Eerie Presence 3, PSE
			deepcave = "rbxassetid://9112795571", -- Hollow Rumble 2, PSE
			bell = "rbxassetid://9125440130", -- Eerie Vocal Whisper Wind, PSE
			electric = "rbxassetid://9112889325", -- Transformer Hum 3, PSE
			chains = "rbxassetid://9112844294", -- Prison Ambience 1, PSE
		},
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
		gunfire = "table",
		ui = "table",
		zombies = "table",
		vehicles = "table",
		horror = "table",
		ambience = "table",
		radio = "table",
		footsteps = "table",
		world = "table",
		mix = "table",
		mixer = "table",
	},
	data = data,
}
