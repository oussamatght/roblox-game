--!strict
-- Phase E33 multiplayer parties (owner brief "FINAL MULTIPLAYER"): Duo (2), Squad (4), Elite Squad (6).
-- Rules live in Logic/Party; PartyService runs them. Scaling: what a party of N faces, between the listed sizes the
-- values are interpolated. Not a straight "x players" multiplier: a boss for 6 has ~3.4x the health of a solo boss,
-- attacks a little more often and hits a little harder, so a full team still has to work together.
return {
	schema = {
		modes = "table",
		order = "table",
		readyCountdown = "number",
		inviteTimeout = "number",
		disconnectGrace = "number",
		matchmaking = "table",
		launch = "table",
		reconnect = "table",
		scaling = "table",
		bossRange = "number",
	},
	data = {
		modes = {
			duo = { size = 2, nameKey = "party.mode.duo", descKey = "party.mode.duo.d" },
			squad = { size = 4, nameKey = "party.mode.squad", descKey = "party.mode.squad.d" },
			elite = { size = 6, nameKey = "party.mode.elite", descKey = "party.mode.elite.d" },
		},
		order = { "duo", "squad", "elite" },
		readyCountdown = 5, -- seconds of "launching in N" once the leader starts with everyone ready
		inviteTimeout = 60, -- an in-server invite expires after this
		disconnectGrace = 180, -- a dropped player's slot (and leadership handoff) waits this long for a rejoin
		-- matchmaking: parties / solo players of the same mode merge in this server; across servers (live only) open
		-- parties are listed in MemoryStore. After `timeout` the player is told and may start with who is there.
		matchmaking = { timeout = 180, pollEvery = 4, listingTtl = 60, mapName = "EchoMatch" },
		-- launch: in the same server, or (live only, when other players share this server) the whole party moves to
		-- a private reserved server; `reserve = false` keeps every launch in this server
		launch = { reserve = true, teleportRetries = 3 },
		-- reconnect (live only): where a dropped player's squad is, kept in MemoryStore for `ttl` seconds
		reconnect = { mapName = "EchoSessions", ttl = 900, heartbeat = 30 },
		-- difficulty by party size (players of the party online and near the fight)
		scaling = {
			[1] = {
				zombieHp = 1,
				zombieDamage = 1,
				bossHp = 1,
				bossDamage = 1,
				bossCooldown = 1,
				bossAdds = 0,
			},
			[2] = {
				zombieHp = 1.1,
				zombieDamage = 1,
				bossHp = 1.6,
				bossDamage = 1.05,
				bossCooldown = 0.95,
				bossAdds = 0,
			},
			[4] = {
				zombieHp = 1.25,
				zombieDamage = 1.1,
				bossHp = 2.5,
				bossDamage = 1.15,
				bossCooldown = 0.85,
				bossAdds = 2,
			},
			[6] = {
				zombieHp = 1.4,
				zombieDamage = 1.2,
				bossHp = 3.4,
				bossDamage = 1.25,
				bossCooldown = 0.75,
				bossAdds = 4,
			},
		},
		bossRange = 260, -- players this close to a boss when it appears count for its scaling
	},
}
