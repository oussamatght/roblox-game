--!strict
-- H9: the quick step out of the way (crouch while running, the key L, or a phone button).
return {
	schema = {
		wait = "number",
		speed = "number",
		time = "number",
		safe = "number",
		hurt = "table",
		dip = "number",
	},
	data = {
		wait = 1.4, -- seconds until the next one
		speed = 46, -- studs per second while it lasts; the movement check of AntiExploitService allows this
		time = 0.22, -- seconds of push
		safe = 0.4, -- seconds in which blows miss
		hurt = { zombie = 0, boss = 0.35 }, -- share of a blow that still lands; everything else hurts as always
		dip = 1.1, -- studs the eyes go down
	},
}
