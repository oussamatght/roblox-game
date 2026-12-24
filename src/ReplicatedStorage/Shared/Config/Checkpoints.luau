--!strict
-- Phase E42: one checkpoint flag per campaign world (owner: "add a checkpoint in every world; when I finish, guide me
-- to it on the map and with the beam, save the game, and when I come back I start where I saved, not from zero").
-- A checkpoint stands beside the world's first mission point (`poi`, a Logic/Pois name) + `offset`, dropped onto the
-- ground. Holding its prompt saves the player's spot (profile.checkpoint) at once; on the next join the player starts
-- there if that world is still open to them. After a mission the guide beam points to the world's checkpoint until
-- it is used (`guideAfterMission`). `respawnInWorld`: dying in the same world brings you back at its checkpoint
-- instead of the Fort (when the death rules give no safehouse).
return {
	schema = {
		worlds = "table",
		offset = "table",
		promptRange = "number",
		promptHold = "number",
		groundSearch = "number",
		guideAfterMission = "boolean",
		respawnInWorld = "boolean",
		joinDelay = "number",
		more = "table",
		rest = "table",
		travel = "table",
	},
	data = {
		worlds = {
			[1] = { poi = "RadioStation" },
			[2] = { poi = "OutpostC" },
			[3] = { poi = "OutpostD" },
			[4] = { poi = "Tower" },
			[5] = { poi = "OutpostH" },
			[6] = { poi = "BoatHouse" },
			[7] = { poi = "SecurityGate" },
			[8] = { poi = "OutpostJ" },
			[9] = { poi = "OutpostK" },
			[10] = { poi = "OutpostL" },
			[11] = { poi = "OutpostI" },
			[12] = { poi = "OutpostM" },
			[13] = { poi = "OutpostN" },
			[14] = { poi = "OutpostO" },
			[15] = { poi = "OutpostP" },
			[16] = { poi = "OutpostQ" },
			[17] = { poi = "OutpostR" },
			[18] = { poi = "OutpostS" },
		},
		offset = { 16, 0, 16 }, -- studs from the point, so the flag never stands inside the building
		promptRange = 12,
		promptHold = 1,
		groundSearch = 12, -- rings searched for open ground around the spot (studs)
		guideAfterMission = true,
		respawnInWorld = true,
		-- E65 (owner: "add checkpoints"): three more in every world, in this order after the first ("start"). poi: %d is
		-- the world. Every flag lights up when you come near it (found), saves you when you hold its prompt, lets you
		-- rest there, and takes you to any other flag you have found.
		more = {
			{ id = "wonder", poi = "WN%d", offset = { 13, 0, -19 }, nameKey = "checkpoint.k.wonder" },
			{ id = "haven", poi = "RN%d_5", offset = { 20, 0, -20 }, nameKey = "checkpoint.k.haven" },
			{
				id = "horror",
				poi = "H%dGate",
				offset = { 20, 0, 0 },
				nameKey = "checkpoint.k.horror",
				-- world 4: the gate is beside the first flag (Tower), so this one stands at the surprise
				swap = { [4] = { poi = "SP4", offset = { 0, 0, 32 }, nameKey = "map.kind.surprise" } },
			},
		},
		rest = { every = 60 }, -- seconds between two full heals at a flag
		travel = {
			find = 24, -- studs: a flag this close is found
			cooldown = 8, -- seconds
			calm = 28, -- no infected this close
		},
		joinDelay = 1.5, -- seconds after the first character spawns before moving it (lets the spawn settle)
	},
}
