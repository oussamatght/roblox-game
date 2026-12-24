--!strict
-- E46 (owner: "return the test button for weapons and vehicles so you can play with any weapon and any vehicle
-- without going to the worlds"; chosen: everyone, no limits). Every player gets the TEST button / F8 with the
-- Vehicles and Weapons tabs of the Test panel, on live servers too. Only the commands below are open to them; the
-- rest of the panel (money, XP, god, world tools, missions, bosses) stays for admins (Balance.adminIds) and Studio.
--   commands : AdminService command -> seconds a player waits between two uses (server-checked)
-- E64 (owner: "everything I can buy, free, in the test, category by category ... for all players"): `free` opens the
-- "Free shop" tab for every player. The first thing taken switches the player to TEST MODE: everything buyable is free
-- and nothing is saved until they leave, so real progress and the leaderboards stay honest (FreeTestService).
--   vehicle aliases (car, tank, heli, plane ...) share the "vehicle" cooldown
return {
	schema = {
		enabled = "boolean",
		commands = "table",
		ownerIsAdmin = "boolean",
		free = "table",
	},
	data = {
		enabled = true,
		ownerIsAdmin = true, -- the account that owns the published game gets the whole Test panel
		free = {
			enabled = true,
			level = 70, -- test mode counts as this level, so the real shops are open too
			wallet = { credits = 999999, scrap = 99999, tokens = 999 },
			items = 5, -- how many of an item one tap gives
			gap = 0.25, -- seconds between two taps
			vehicleGap = 6, -- seconds between two free vehicles
		},
		commands = {
			weapon = 1, -- any weapon in your hand (slot by its kind), with a full magazine
			vehicle = 8, -- any vehicle in front of you, you in the driver seat (your previous test vehicle is removed)
			ammo = 15, -- full reserve of every ammo type
		},
	},
}
