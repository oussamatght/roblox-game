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
		downedBleedSeconds = "number",
		respawnCreditPenalty = "number",
		dayLengthMinutes = "number",
		nightLengthMinutes = "number",
		autosaveSeconds = "number",
		dataSoftBytes = "number",
		dataHardBytes = "number",
		adminIds = "table",
		maxRemoteViolations = "number",
		reviveSeconds = "number",
		medicReviveMult = "number",
		reviveHealthFraction = "number",
		downedHitPenalty = "number",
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
		downedBleedSeconds = 45,
		respawnCreditPenalty = 25,
		dayLengthMinutes = 20,
		nightLengthMinutes = 10,
		autosaveSeconds = 90,
		-- Phase E13: profile size guard (Roblox caps one DataStore value at 4,194,304 characters)
		dataSoftBytes = 3000000, -- log a warning above this
		dataHardBytes = 3900000, -- refuse to write above this (the previous save is kept)
		adminIds = {}, -- add your Roblox UserId here to use the admin console outside Studio
		maxRemoteViolations = 25,
		reviveSeconds = 4, -- hold time to revive a downed teammate
		medicReviveMult = 0.6, -- Medic class revive time multiplier
		reviveHealthFraction = 0.35,
		downedHitPenalty = 4, -- seconds of bleed-out removed per hit while downed
		missionAreaRadius = 32, -- reach / restore / defend radius around a mission POI
		missionShareRadius = 220, -- squadmates within this distance share kill credit
		missionWaveSize = 6,
		eventMinGap = 240, -- seconds between world events
		eventMaxGap = 480,
		squadMax = 4,
		pingLifetime = 8,
		inviteTimeout = 30,
		endingVoteSeconds = 30,
		tutorialEnabled = false, -- onboarding tutorial disabled at the owner's request (2026-12-17); code kept, flip to re-enable
		burnRepPenalty = 100,
	},
}
