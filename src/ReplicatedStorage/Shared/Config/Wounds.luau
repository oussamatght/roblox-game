--!strict
-- Phase E58: shots at a limb count (Logic/Wounds, ZombieService), and bodies that only look dead (FallenService).
return {
	schema = {
		tiers = "table",
		never = "table",
		zones = "table",
		reach = "table",
		leg = "table",
		arm = "table",
		blast = "number",
		low = "table",
		tip = "table",
		fallen = "table",
	},
	data = {
		tiers = { normal = true, special = true }, -- bosses and mini bosses do not fall
		-- kin and gaits without legs to lose
		never = { Crawler = true, Conductor = true, Leaper = true, crawl = true, drift = true, flyer = true },
		-- body at scale 1, seen from its root (3 studs above the ground): below `leg` = legs, outside `arm` = an arm
		-- between `armLow` and `armHigh`
		zones = { leg = -0.75, arm = 0.62, armLow = -1, armHigh = 1.4, width = 2 },
		-- where the arms can be hit outside the body (scale 1): beside it, from the shoulder to the hand
		reach = { x = 1.4, top = 0.7, bottom = -1, radius = 0.5 },
		-- damage a limb takes before it fails, as a share of full health; what the infected keeps after that
		leg = { limp = 0.2, crawl = 0.4, limpSpeed = 0.62, crawlSpeed = 0.34, crawlDamage = 0.7 },
		arm = { breaks = 0.24, damage = 0.75, cooldown = 1.3 },
		blast = 0.4, -- an explosion that takes this share of its health and does not kill it takes the legs
		-- where a crawling or lying body can be hit (scale 1): its line lies this low, from the feet to the chest
		low = { drop = 2.1, back = 2.3, front = 1.7, headDrop = 1.7, headAhead = 2.7 },
		tip = { times = 3, gap = 20 }, -- the hint "it crawls now" is shown this often, seconds apart
		-- bodies on the ground around the wrecked places (Config/Ruins)
		fallen = {
			wake = 150, -- a place gets its bodies when a player is this close
			clear = 260, -- and loses them when everybody is this far away
			count = { 2, 4 },
			ring = { 7, 30 }, -- distance from the middle of the place
			total = 14, -- on the whole server
			rest = 240, -- seconds before a place is stocked again
			alive = 0.4, -- share of the bodies that only pretend
			kinds = { "Walker", "Walker", "Runner", "Walker" },
			-- a pretender gets up when somebody is this close: { standing, crouched, running }
			range = { stand = 6.5, crouch = 2.5, run = 10 },
			runSpeed = 18,
			patience = 0.7, -- seconds somebody has to be that close
			rise = 1.25, -- seconds it needs to get up: time to run or shoot
			grab = 14, -- damage when you had your hands in its pockets
			hold = 1.6, -- seconds to search a body
			loot = { 1, 2 }, -- drops of a body
			stay = 20, -- seconds a searched body stays
			twitch = { 5, 0.35 }, -- a pretender moves a finger every so many seconds (look closely)
		},
	},
}
