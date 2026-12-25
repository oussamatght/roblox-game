--!strict
-- Phase E71: pure rules of the rideable animals (Config/Animals): who lives where, trust, rewards, and the gait (used by
-- every client to move legs, head and tail).
local A = {}

function A.ofWorld(cfg: any, world: number): string?
	for _, id in cfg.order do
		if cfg.kinds[id].world == world then
			return id
		end
	end
	return nil
end

-- an animal of the profile's story table (only real `true` counts, and only known kinds)
function A.owns(cfg: any, story: any, kind: string): boolean
	return cfg.kinds[kind] ~= nil and story.animals ~= nil and story.animals[kind] == true
end

function A.count(cfg: any, story: any): number
	local n = 0
	for _, id in cfg.order do
		n += if A.owns(cfg, story, id) then 1 else 0
	end
	return n
end

-- does a player this close and this fast scare it?
function A.scares(cfg: any, dist: number, speed: number): boolean
	return dist <= cfg.tame.scare and speed > cfg.tame.calm
end

function A.pay(cfg: any, world: number): { credits: number, xp: number, tokens: number }
	local r = cfg.reward.tamed
	return {
		credits = r.credits + r.perWorld * (world - 1),
		xp = r.xp + r.perWorld * (world - 1),
		tokens = r.tokens,
	}
end

-- damage to an infected it runs into at `speed` (0 = too slow)
function A.ram(cfg: any, kind: string, speed: number): number
	local k = cfg.kinds[kind]
	if speed < cfg.ram.speed then
		return 0
	end
	return k.ram * math.clamp(speed / (k.speed * cfg.ride.gallop), 0.4, 1)
end

-- how far the legs swing etc. at a speed: walk and gallop blended. Returns swing (degrees), steps per stud, bounce, nod,
-- and how much of a gallop it is (0..1)
function A.gait(g: any, speed: number): (number, number, number, number, number)
	local go = math.clamp(speed / 6, 0, 1)
	local k = math.clamp((speed - g.gallop.from * 0.6) / (g.gallop.from * 0.4), 0, 1)
	local function mix(name: string): number
		return g.walk[name] + (g.gallop[name] - g.walk[name]) * k
	end
	return mix("swing") * go, mix("stride"), mix("bounce") * go, mix("nod") * go, k
end

-- phase of each leg (0..1 of a step): a walk moves them crosswise, a gallop front and back in pairs
local WALK = { FL = 0, BR = 0.05, FR = 0.5, BL = 0.55 }
local GALLOP = { FL = 0, FR = 0.12, BL = 0.5, BR = 0.62 }
function A.leg(name: string, phase: number, k: number): number
	local at = WALK[name] + (GALLOP[name] - WALK[name]) * k
	return math.sin((phase + at) * math.pi * 2)
end

return A
