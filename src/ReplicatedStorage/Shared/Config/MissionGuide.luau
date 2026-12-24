--!strict
-- Phase E62: mission guidance on the screen and in the world (MissionGuideController, rules in Logic/MissionGuide).
return {
	schema = {
		far = "number",
		here = "number",
		stuck = "number",
		title = "table",
		card = "table",
		trail = "table",
		last = "table",
		fighting = "table",
	},
	data = {
		far = 260, -- studs: further away the card advises a vehicle
		here = 45, -- closer than this the card tells what to do on the spot
		stuck = 75, -- seconds without progress before the card offers more help
		title = { seconds = 3.2, repeatGap = 1.5 }, -- big line when a step begins
		card = { width = 310, widthTouch = 230, lines = 7, linesTouch = 3, gap = 10, top = 36 }, -- top: just below the compass
		-- arrows on the ground from your feet to the goal (on foot)
		trail = {
			count = 9,
			spacing = 7, -- studs between two arrows
			first = 7, -- studs in front of your feet
			speed = 7, -- studs per second they run ahead
			hide = 14, -- no arrows this close to the goal
			look = 130, -- a way is searched this far ahead
			every = 2.2, -- seconds between two searches
			moved = 9, -- studs moved before a new search is worth it
			lift = 0.35,
			climb = 30, -- a goal this much higher or lower is another floor: no arrows
		},
		last = { count = 4, range = 260, mark = 4 }, -- the last few infected of a kill step are outlined
		fighting = { "kill", "purge", "rout" }, -- steps whose last enemies are outlined
	},
}
