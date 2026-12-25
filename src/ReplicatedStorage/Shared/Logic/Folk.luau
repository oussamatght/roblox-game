--!strict
-- Phase E72: pure rules of the survivors of the second lands (Config/Folk): the steps of their story with one player.
-- profile.story.folk["w<world>"] = { s = step, h = infected put down }
--   (nothing) -> "lost" find the keepsake -> "found" bring it back -> "hunt" -> "hunted" -> "letter" -> "friend"
local F = {}

F.STEPS = { "new", "lost", "found", "hunt", "hunted", "letter", "friend" }

function F.key(world: number): string
	return "w" .. world
end

function F.step(story: any, world: number): string
	local e = story.folk and story.folk[F.key(world)]
	local s = type(e) == "table" and e.s or "new"
	return if table.find(F.STEPS, s) then s else "new"
end

-- who gets the letter of this world's survivor
function F.to(cfg: any, world: number): number
	return (world - 1 + cfg.letter.shift) % #cfg.people + 1
end

-- whose letter this world's survivor waits for
function F.from(cfg: any, world: number): number
	return (world - 1 - cfg.letter.shift) % #cfg.people + 1
end

function F.hunt(cfg: any, world: number): number
	return cfg.hunt.base + math.floor(world * cfg.hunt.perWorld)
end

-- the next step when the player talks to them (nil = nothing changes)
function F.talk(step: string): string?
	return if step == "new"
		then "lost"
		elseif step == "found" then "hunt"
		elseif step == "hunted" then "letter"
		else nil
end

function F.pay(cfg: any, what: string, world: number): { credits: number, xp: number, tokens: number }
	local r = cfg.reward[what]
	return {
		credits = r.credits + cfg.reward.perWorld * (world - 1),
		xp = r.xp + cfg.reward.perWorld * (world - 1),
		tokens = r.tokens or 0,
	}
end

function F.friends(cfg: any, story: any): number
	local n = 0
	for i in cfg.people do
		n += if F.step(story, i) == "friend" then 1 else 0
	end
	return n
end

return F
