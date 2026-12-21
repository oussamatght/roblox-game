--!strict
-- Phase E20: creature posing as pure maths (used by ZombieAnimController; no Instances). Each kind of infected moves in
-- its own way: shamble, sprint, hulk, crawl, drift, beast, flyer. Joint axes follow the classic R6 rig: a shoulder or hip
-- swings about its local Z (right: + = forward, left: - = forward); on the root and neck joints +X leans forward and
-- local Z is world up.
local P = {}

export type Input = {
	gait: string,
	state: string?,
	telegraph: string?,
	t: number,
	phase: number,
	swing: number, -- 0 standing .. 1 full speed
	armRaise: number,
	lunge: number,
	dead: number, -- seconds since death
	deathStyle: string?,
	enraged: boolean,
}
export type Pose = {
	body: CFrame,
	lift: number,
	rs: CFrame,
	ls: CFrame,
	rh: CFrame,
	lh: CFrame,
	neck: CFrame,
	wing: number,
}

local BY_KIN: { [string]: string } = {
	Runner = "sprint",
	Brute = "hulk",
	Juggernaut = "hulk",
	Bloater = "hulk",
	Crawler = "crawl",
	Stalker = "beast",
	Leaper = "beast",
	Conductor = "drift",
}

function P.gait(cfg: any?, id: string): string
	if cfg then
		if table.find(cfg.abilities or {}, "fly") then
			return "flyer"
		elseif cfg.tier == "boss" then
			return if cfg.art == "StormTyrant"
				then "flyer"
				elseif cfg.art == "Eclipse" then "drift"
				else "hulk"
		end
	end
	return BY_KIN[cfg and cfg.kin or id] or "shamble"
end

local function rz(a: number): CFrame
	return CFrame.Angles(0, 0, a)
end
local function rx(a: number): CFrame
	return CFrame.Angles(a, 0, 0)
end

local function deadPose(i: Input): Pose
	local k = math.clamp(i.dead / 0.45, 0, 1)
	k = k * k * (3 - 2 * k)
	local style = i.deathStyle
	local body, lift = rx(math.rad(-90) * k), -2.2 * k
	if style == "sink" then
		-- stays upright and goes under
		body, lift = rx(math.rad(20) * k), -math.min(i.dead * 2.2, 8)
	elseif style == "collapse" then
		-- knees first, then face down
		local fall = math.clamp((i.dead - 0.9) / 0.5, 0, 1)
		body, lift = rx(math.rad(80) * fall), -1.4 * k - 0.8 * fall
	elseif style == "burst" then
		local shake = math.clamp(1.2 - i.dead, 0, 1) * 0.12
		local fall = math.clamp((i.dead - 1.2) / 0.4, 0, 1)
		body, lift = rx(math.rad(-90) * fall) * rz(math.sin(i.t * 40) * shake), -2.2 * fall
	elseif style == "fall" then
		body, lift = rx(math.rad(95) * k) * rz(i.dead < 0.6 and i.dead * 4 or 2.4), -2.2 * k
	elseif style == "dissolve" then
		body, lift = rx(math.rad(-25) * k), math.min(i.dead * 1.2, 3)
	end
	return {
		body = body,
		lift = lift,
		rs = rz(0.3 + (if style == "dissolve" then 1.2 * k else 0)),
		ls = rz(-0.3 - (if style == "dissolve" then 1.2 * k else 0)),
		rh = rz(if style == "collapse" then -1.1 * k else 0),
		lh = rz(if style == "collapse" then 1.1 * k else 0),
		neck = rx(math.rad(20) * k),
		wing = if style == "fall" then 0.9 * k else 0,
	}
end

function P.sample(i: Input): Pose
	if i.state == "Dead" then
		return deadPose(i)
	end
	local s, swing, tele = math.sin(i.phase), i.swing, i.telegraph
	local idle = i.state == "Idle" or i.state == "Wander"
	local a = i.armRaise + i.lunge * 0.5
	local body = if idle
		then rx(math.rad(8) + math.sin(i.t * 1.3 + i.phase) * 0.03)
		else rx(math.rad(10)) * rz(s * 0.08 * swing)
	local lift = 0
	local rs, ls = a + 0.15 * s * swing, -a + 0.15 * s * swing
	local rh, lh = -0.9 * s * swing, -0.9 * s * swing
	local neck = rx(if i.state == "Idle" then math.sin(i.t * 0.7 + i.phase) * 0.15 else 0)
		* rz(math.sin(i.phase * 0.5) * 0.12)
	local wing = 0
	if i.gait == "sprint" then
		-- leans in, arms pump
		body = rx(math.rad(if idle then 4 else 22)) * rz(s * 0.1 * swing)
		rs, ls = 0.5 + 1.1 * s * swing + i.lunge * 1.4, -0.5 + 1.1 * s * swing - i.lunge * 1.4
		rh, lh = -1.15 * s * swing, -1.15 * s * swing
	elseif i.gait == "hulk" then
		-- heavy: arms hang and swing, shoulders roll, body bobs with each step
		body = rx(math.rad(9)) * rz(s * 0.13 * swing)
		lift = -math.abs(s) * 0.16 * swing
		rs, ls = 0.25 + 0.45 * s * swing + i.lunge * 1.7, -0.25 + 0.45 * s * swing - i.lunge * 1.7
		rh, lh = -0.6 * s * swing, -0.6 * s * swing
	elseif i.gait == "crawl" then
		body, lift = rx(math.rad(68)), -1.5
		rs, ls = 2.1 + 0.7 * s * swing + i.lunge * 0.6, -2.1 + 0.7 * s * swing - i.lunge * 0.6
		rh, lh = -0.2 - 0.5 * s * swing, 0.2 - 0.5 * s * swing
		neck = rx(math.rad(-50))
	elseif i.gait == "beast" then
		-- low predator run, hands close to the floor
		body = rx(math.rad(if idle then 14 else 38))
		lift = -0.5
		rs, ls = 0.8 + 0.9 * s * swing + i.lunge, -0.8 + 0.9 * math.sin(i.phase + 0.7) * swing - i.lunge
		rh, lh = -1.1 * s * swing, -1.1 * math.sin(i.phase + 0.7) * swing
		neck = rx(math.rad(if idle then -8 else -26)) * rz(math.sin(i.t * 0.9) * 0.1)
	elseif i.gait == "drift" then
		-- floats: legs trail, slow bob
		body = rx(math.rad(6 + 12 * swing))
		lift = 0.5 + math.sin(i.t * 1.8 + i.phase * 0.1) * 0.25
		rs, ls = 0.6 + math.sin(i.t * 1.1) * 0.15 + i.lunge, -0.6 - math.sin(i.t * 1.3) * 0.15 - i.lunge
		rh, lh = -0.35 * swing, 0.35 * swing
	elseif i.gait == "flyer" then
		body = rx(math.rad(15 + 30 * swing))
		rs, ls = 0.4 + i.lunge * 1.5, -0.4 - i.lunge * 1.5
		rh, lh = -0.5 * swing, 0.5 * swing
		wing = math.sin(i.t * (if idle then 3 else 11)) * (if idle then 0.18 else 0.6)
	end
	-- warnings: every wind-up reads at a distance
	if tele == "pounce" or tele == "charge" then
		body, lift = body * rx(math.rad(25)), lift - 0.7
		rs, ls = -0.6, 0.6
	elseif tele == "slam" or tele == "cleave" or tele == "lob" then
		rs, ls = 2.7, if tele == "cleave" then -0.4 else -2.7
		body *= rx(math.rad(-18))
	elseif tele == "scream" or tele == "summon" or tele == "pulse" or tele == "emp" then
		rs, ls = 1.1, -1.1
		body *= rx(math.rad(-16))
		neck = rx(math.rad(-35)) * rz(math.sin(i.t * 40) * 0.05)
	elseif tele == "drag" or tele == "spit" then
		rs = 1.7
		body *= rx(math.rad(10))
	elseif tele == "fuse" then
		body *= rz(math.sin(i.t * 45) * 0.06)
		lift += math.abs(math.sin(i.t * 20)) * 0.15
	end
	if i.enraged then
		body *= rz(math.sin(i.t * 30) * 0.02)
	end
	return {
		body = body,
		lift = lift,
		rs = rz(rs),
		ls = rz(ls),
		rh = rz(rh),
		lh = rz(lh),
		neck = neck,
		wing = wing,
	}
end

return P
