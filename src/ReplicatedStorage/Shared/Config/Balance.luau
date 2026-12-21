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
	},
	data = {
		-- E16: a shot may arrive this fraction of a fire interval early (network bunching); the average fire rate is
		-- still capped because each admitted shot moves the schedule a full interval forward (WeaponService)
		fireJitterSlack = 0.5,
		flashlight = { range = 40, angle = 50, brightness = 3 }, -- helmet SpotLight (StanceService)
		-- bleeding / battery / trading (SurvivalService, Logic.Survival)
		survival = {
			bleedBase = 0.12, -- chance per infected hit ...
			bleedPerDamage = 0.006, -- ... plus this per point of damage
			bleedMaxStacks = 3,
			bleedDps = 1.5, -- per stack
			batteryDrain = 0.28, -- %/s with the light on (full battery = ~6 min)
			giveRange = 10, -- studs between players to hand over an item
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
