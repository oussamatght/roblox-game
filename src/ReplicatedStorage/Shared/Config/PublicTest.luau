--!strict
-- E46 (owner: "return the test button for weapons and vehicles so you can play with any weapon and any vehicle
-- without going to the worlds"; chosen: everyone, no limits). Every player gets the TEST button / F8 with the
-- Vehicles and Weapons tabs of the Test panel, on live servers too. Only the commands below are open to them; the
-- rest of the panel (money, XP, god, world tools, missions, bosses) stays for admins (Balance.adminIds) and Studio.
--   commands : AdminService command -> seconds a player waits between two uses (server-checked)
--   vehicle aliases (car, tank, heli, plane ...) share the "vehicle" cooldown
return {
	schema = {
		enabled = "boolean",
		commands = "table",
	},
	data = {
		enabled = true,
		commands = {
			weapon = 1, -- any weapon in your hand (slot by its kind), with a full magazine
			vehicle = 8, -- any vehicle in front of you, you in the driver seat (your previous test vehicle is removed)
			ammo = 15, -- full reserve of every ammo type
		},
	},
}
