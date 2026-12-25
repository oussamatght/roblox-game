--!strict
-- Global tuning knobs. Anything numeric that is not per-item belongs here.
return {
	schema = {
		maxActiveZombies = "number",
		flashlight = "table",
		survival = "table",
		settingsMax = "number",
		zombieTickHz = "number",
		sleepDistance = "number",
		lagCompWindow = "number",
		maxHitDistance = "number",
		respawnCreditPenalty = "number",
		dayLengthMinutes = "number",
		nightLengthMinutes = "number",
		autosaveSeconds = "number",
		saveSoonGap = "number",
		cull = "table",
		sessionLock = "table",
		dataSoftBytes = "number",
		dataHardBytes = "number",
		adminIds = "table",
		maxRemoteViolations = "number",
		reviveSeconds = "number",
		medicReviveMult = "number",
		reviveHealthFraction = "number",
		reviveXp = "number",
		missionAreaRadius = "number",
		missionShareRadius = "number",
		missionWaveSize = "number",
		eventMinGap = "number",
		eventMaxGap = "number",
		squadMax = "number",
		pingLifetime = "number",
		inviteTimeout = "number",
		endingVoteSeconds = "number",
		burnRepPenalty = "number",
		tutorialEnabled = "boolean",
		staminaEnabled = "boolean",
		fireJitterSlack = "number",
		reloadConfirmGrace = "number",
		zombieMotion = "table",
		ease = "table",
		nightVision = "table",
	},
	data = {
		-- E16: a shot may arrive this fraction of a fire interval early (network bunching); the average fire rate is
		-- still capped because each admitted shot moves the schedule a full interval forward (WeaponService)
		fireJitterSlack = 0.5,
		-- E47: the client waits up to this long after its own reload timer for the server's new magazine (Logic/ReloadGate)
		reloadConfirmGrace = 1.5,
		-- E56 night vision goggles (NightVisionController): an invisible lamp at the eyes, a green picture with dark
		-- edges and grain. The infected do not see it, unlike the lamp, but a flare or a lamp close by dazzles you.
		nightVision = {
			light = { range = 60, brightness = 1.7, color = { 190, 255, 200 } },
			tint = { 120, 255, 130 },
			brightness = 0.06,
			contrast = 0.22,
			saturation = -0.92,
			fade = 0.22, -- seconds to come on
			edge = 0.3, -- share of the screen the dark rim takes
			dazzleRange = 26, -- a flare nearer than this in view washes the picture out
			dazzle = 0.5,
		},
		-- StanceService; endless (E48) = no battery drain. lamp (E50) = the lantern in the left hand: warm light all
		-- around (range / brightness); pos = where it hangs in first person (camera space), scale = its size there
		flashlight = {
			range = 60,
			angle = 62,
			brightness = 4,
			endless = true,
			lamp = {
				range = 26,
				brightness = 0.95, -- H6: was 1.3, white faces at arm's length
				color = { 255, 196, 120 },
				pos = { -1.02, -0.22, -1.5 },
				scale = 0.32,
				lowered = -1.1,
			},
		},
		-- bleeding / battery / trading (SurvivalService, Logic.Survival)
		survival = {
			bleedBase = 0.08, -- chance per infected hit ...
			bleedPerDamage = 0.006, -- ... plus this per point of damage
			bleedMaxStacks = 3,
			bleedDps = 1.5, -- per stack
			batteryDrain = 0.28, -- %/s with the light on (full battery = ~6 min)
			giveRange = 10, -- studs between players to hand over an item
		},
		-- E66 (owner: "the zombies are strong and do too much damage, make this less"): one place that softens the whole
		-- game. damage = share of a hit that reaches the player, by cause (Vitals.damage); health = share of the health
		-- in Config/Zombies an infected gets (bosses less soft: they should last). 1 = the old, hard game.
		ease = {
			damage = {
				zombie = 0.4,
				boss = 0.45,
				hazard = 0.5,
				human = 0.5,
				bleed = 0.5,
				dot = 0.5,
				explosion = 0.6,
				surprise = 0.6,
				toxic = 0.6,
				cold = 0.6,
			},
			health = { normal = 0.6, special = 0.65, miniboss = 0.7, boss = 0.7 },
			woundCloses = 7, -- s without a new wound until one bleeding stack stops by itself (a bandage stops all at once)
			-- health comes back slowly when nothing hurt you for `delay` s, up to this share (medkits do the rest)
			recover = { delay = 6, perSecond = 2.5, upTo = 0.6 },
		},
		settingsMax = 80, -- per-profile settings keys (rebinds are stored as key_<Action>)
		maxActiveZombies = 30,
		zombieTickHz = 8,
		sleepDistance = 220,
		lagCompWindow = 0.25,
		maxHitDistance = 600,
		respawnCreditPenalty = 25,
		-- E42 (owner: "the night takes too long, remove the night"): a 3-minute night in a 30-minute cycle (was 10),
		-- and a lighter one (Config/Environment.look); night-only content still happens, briefly
		dayLengthMinutes = 27,
		nightLengthMinutes = 3,
		autosaveSeconds = 90,
		-- E39: big progress (a mission done, a purchase) is saved within this many seconds instead of waiting for the
		-- next autosave; one save per player per gap keeps the DataStore write budget (60 + 10 per player a minute)
		saveSoonGap = 20,
		-- E39 (mission bot): zombies left behind when players travel. Calm ones are removed past `idle` studs from every
		-- player; any state past `any` studs (far zombies sleep in whatever state they had, e.g. Chase, and never calmed
		-- down, so the world filled to the zombie cap and kill missions could not spawn). Bosses/minibosses are kept.
		cull = { idle = 300, any = 450, tiers = { normal = true, special = true } },
		-- E34 session lock: every autosave refreshes the lock, so one older than `staleSeconds` (4 autosaves) belongs
		-- to a server that crashed and is taken over; `retries` waits out a teleporting party's old server releasing it
		sessionLock = { staleSeconds = 360, retries = 8 },
		-- Phase E13: profile size guard (Roblox caps one DataStore value at 4,194,304 characters)
		dataSoftBytes = 3000000, -- log a warning above this
		dataHardBytes = 3900000, -- refuse to write above this (the previous save is kept)
		-- E47 (owner: "fix zombie movement, make it real"). Client look: `ease` = how fast speed / arms / gaze settle,
		-- `blend` = seconds to change from one action to the next, `turnFull` = turning speed (rad/s) of the full lean.
		-- Server walk: each infected keeps its own pace (+- paceSpread), weaves up to `weave` studs off the straight
		-- line until `weaveMin` studs from its prey, and builds up speed (startFrac of it at once, then accel per s).
		zombieMotion = {
			wayHold = 0.35, -- E60: seconds an infected remembers whether the straight way is free...
			wayGoal = 5, -- ...unless its goal moved this far
			turnStep = 5, -- E55: a boss turning on the spot steps as if it walked this fast (studs/s at scale 1)
			ease = 9,
			blend = 0.18,
			turnFull = 4,
			lookRange = 70,
			lookBehind = 1.9,
			lungeTime = 0.45,
			hitTime = 0.32,
			paceSpread = 0.12,
			weave = 3,
			weaveSpeed = 0.8,
			weaveMin = 14,
			startFrac = 0.5,
			accel = 1.6,
		},
		adminIds = {}, -- add your Roblox UserId here to use the admin console outside Studio
		maxRemoteViolations = 25,
		reviveSeconds = 5, -- E40: hold time to revive a downed teammate (Medic class / perks shorten it)
		medicReviveMult = 0.6, -- Medic class revive time multiplier
		reviveHealthFraction = 0.35,
		reviveXp = 75, -- XP for the teammate who revives (E40: was a number in ReviveService)
		missionAreaRadius = 32, -- reach / restore / defend radius around a mission POI
		missionShareRadius = 220, -- squadmates within this distance share kill credit
		missionWaveSize = 6,
		eventMinGap = 240, -- seconds between world events
		eventMaxGap = 480,
		squadMax = 4,
		pingLifetime = 8,
		inviteTimeout = 30,
		endingVoteSeconds = 30,
		-- E31 (owner: "remove the tired bar, the character doesn't get tired, he can run"): sprinting never drains;
		-- flip to true to bring the stamina bar back
		staminaEnabled = false,
		tutorialEnabled = false, -- onboarding tutorial disabled at the owner's request (2026-12-17); code kept, flip to re-enable
		burnRepPenalty = 100,
	},
}
