--!strict
-- Phase E15: tester chat commands, shared by the client (TextChatService TextChatCommands) and the server (Legacy
-- chat: Player.Chatted). Pure. A chat word maps to an Admin command plus an optional fixed first argument; the
-- rest of the line fills the remaining arguments. "test" / "help" open the Test panel (client side).
local T = {}

T.WORDS = {
	car = { "vehicle", "car" },
	tank = { "vehicle", "tank" },
	heli = { "vehicle", "heli" },
	helicopter = { "vehicle", "heli" },
	plane = { "vehicle", "plane" },
	jet = { "vehicle", "plane" },
	jeep = { "vehicle", "jeep" },
	gunship = { "vehicle", "gunship" },
	vehicle = { "vehicle" },
	weapon = { "weapon" },
	gun = { "weapon" },
	allweapons = { "allweapons" },
	money = { "money" },
	xp = { "xp" },
	heal = { "heal" },
	god = { "god" },
	ammo = { "ammo" },
	["goto"] = { "goto" },
	tp = { "goto" },
	mission = { "mission" },
	skip = { "skip" },
	day = { "time", "12" },
	night = { "time", "0" },
	zombies = { "spawn", "Walker" },
	clear = { "clear" },
	boss = { "boss" },
	hurt = { "hurt" },
	-- Phase E16: fun + story test words
	golden = { "golden" },
	drop = { "drop" },
	powerup = { "drop" },
	killnear = { "killnear" },
	cs = { "cs" },
	scene = { "cs" },
	-- Phase E20: /eco 5 shows the infected of world 5, /trial 8 starts its trial, /trial skip, /trial leave
	eco = { "eco" },
	infected = { "eco" },
	trial = { "trial" },
	worlds = { "worlds" },
	siege = { "siege" }, -- Phase E18: start a Fort defense (residents take cover, guards hold the gate)
} :: { [string]: { string } }

T.PANEL = { test = true, admin = true, help = true, commands = true } :: { [string]: boolean }

-- "/tank" -> "vehicle", "tank", nil;  "/weapon KODIAK" -> "weapon", "KODIAK", nil;  "/zombies 10" -> "spawn",
-- "Walker", "10". Returns nil for anything that is not a test command. Arguments are capped at 48 characters.
function T.parse(text: string): (string?, string?, string?)
	local parts = string.split(text, " ")
	local first = string.lower(parts[1] or "")
	if string.sub(first, 1, 1) ~= "/" then
		return nil
	end
	local spec = T.WORDS[string.sub(first, 2)]
	if not spec then
		return nil
	end
	local rest = {}
	for i = 2, #parts do
		if parts[i] ~= "" then
			table.insert(rest, string.sub(parts[i], 1, 48))
		end
	end
	if spec[2] ~= nil then
		return spec[1], spec[2], rest[1]
	end
	return spec[1], rest[1], rest[2]
end

-- "/test" or "/help" -> "test" / "help"; nil otherwise
function T.panelWord(text: string): string?
	local w = string.lower(string.split(text, " ")[1] or "")
	if string.sub(w, 1, 1) == "/" and T.PANEL[string.sub(w, 2)] then
		return string.sub(w, 2)
	end
	return nil
end

return T
