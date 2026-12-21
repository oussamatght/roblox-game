--!strict
-- Phase E9: co-op rules. Death consequences come in modes; the server uses `death.default` unless the private
-- server owner (or Studio) picks another one in Settings. Squad HUD and world marker tuning.
return {
	schema = { death = "table", hud = "table", downed = "table" },
	data = {
		death = {
			default = "standard",
			order = { "casual", "standard", "hardcore" },
			modes = {
				-- credits = share of carried credits lost (capped by creditsMax); dropItems = consumables are left in
				-- a cache where you died (only you can take them back); weakened = seconds of reduced max health after
				-- respawning; safehouse = respawn at the nearest secured safe house instead of Fort Sentinel
				casual = {
					credits = 0,
					creditsMax = 0,
					dropItems = false,
					weakened = 0,
					respawnDelay = 4,
					safehouse = true,
				},
				standard = {
					credits = 0.05,
					creditsMax = 500,
					dropItems = false,
					weakened = 90,
					respawnDelay = 6,
					safehouse = true,
				},
				hardcore = {
					credits = 0.1,
					creditsMax = 2000,
					dropItems = true,
					weakened = 180,
					respawnDelay = 10,
					safehouse = false,
				},
			},
			weakenedHealth = 0.75, -- max health multiplier while Weakened
			cacheLife = 600, -- seconds a dropped-gear cache stays in the world
			cacheRange = 8,
		},
		-- E40: a downed player never bleeds out. They wait for a revive or give up (die and respawn at base); after
		-- giving up they may rejoin a living teammate once within `rejoinWindow` seconds.
		downed = {
			rejoinWindow = 600,
			rejoinCooldown = 15, -- seconds between rejoin attempts (refused ones too)
			bossRadius = 260, -- a teammate this close to a live boss counts as "in a boss fight" (rejoined first)
			landOffset = 6, -- studs from the teammate where you arrive
			giveUpConfirm = 3, -- seconds to press "Give up" a second time
		},
		hud = {
			markerMaxDistance = 1500, -- teammate markers fade out beyond this (downed teammates are always shown)
			panelRefresh = 0.2, -- seconds between squad panel updates
		},
	},
	validate = function(d: any): { string }
		local errs = {}
		if not d.death.modes[d.death.default] then
			table.insert(errs, "death.default is not a mode")
		end
		for _, id in d.death.order do
			if not d.death.modes[id] then
				table.insert(errs, "death.order: unknown mode " .. id)
			end
		end
		for id, m in d.death.modes do
			if m.credits < 0 or m.credits > 1 then
				table.insert(errs, id .. ": credits must be a share 0..1")
			end
			if m.respawnDelay < 1 then
				table.insert(errs, id .. ": respawnDelay must be >= 1")
			end
		end
		return errs
	end,
}
