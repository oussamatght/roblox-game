--!strict
--!optimize 2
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
	-- E47 (all optional, 0 / nil = the plain pose)
	seed: number?, -- 0..1, fixed per body: which leg drags, how the arms hang, which way it falls
	lookYaw: number?, -- head turn toward the prey (radians, + = left)
	lookPitch: number?, -- + = down
	turn: number?, -- turning rate -1..1 (+ = left): the body leans into the turn
	hit: number?, -- 1 just shot .. 0 recovered
	hitSide: number?, -- which shoulder took it, -1..1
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

-- roll about the walking direction (+ = leans to its left)
local function ry(a: number): CFrame
	return CFrame.Angles(0, a, 0)
end

local LEG = 2 -- hip to floor in studs at scale 1
-- how far a leg swings at full `swing` (radians), and how much of the hit flinch shows
local HIP: { [string]: number } =
	{ civil = 0.66, soldier = 0.8, shamble = 0.62, sprint = 1.05, hulk = 0.6, crawl = 0.5, beast = 1.1 }
local FLINCH: { [string]: number } = { soldier = 0.55, hulk = 0.3, drift = 0.6, crawl = 0.5 }

-- leg swing 0..1 for a ground speed: slow walkers still lift their feet
function P.swing(speed: number, scale: number): number
	if speed < 0.6 then
		return 0
	end
	return math.clamp(0.4 + speed / (16 * scale), 0.4, 1)
end

-- E47: phase speed (radians/s) at which the feet cover exactly the ground the body moves over, so they do not slide.
-- One full cycle is two steps, each 2 * LEG * sin(hip angle) long.
function P.cadence(gait: string, speed: number, scale: number): number
	local amp = HIP[gait]
	if not amp then
		return 2 + speed * 0.55 -- fliers and drifters do not step
	end
	local stride = 4 * LEG * scale * math.sin(amp * math.max(P.swing(speed, scale), 0.4))
	return math.clamp(speed * 2 * math.pi / stride, 0, 22)
end

local function deadPose(i: Input): Pose
	local k = math.clamp(i.dead / 0.45, 0, 1)
	k = k * k * (3 - 2 * k)
	local style = i.deathStyle
	local seed = i.seed
	local body, lift = rx(math.rad(-90) * k), -2.2 * k
	if seed and not style then
		-- E47: some drop on their back, some pitch forward, all twisted a little to one side
		local forward = if seed > 0.45 then 1 else -1
		body = rx(math.rad(90) * forward * k) * rz((seed * 7 % 1 - 0.5) * 1.1 * k)
	end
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
		rh = rz(if style == "collapse" then -1.1 * k elseif seed then (seed - 0.3) * 0.7 * k else 0),
		lh = rz(if style == "collapse" then 1.1 * k elseif seed then (seed - 0.8) * 0.7 * k else 0),
		neck = rx(math.rad(20) * k) * rz(if seed then (seed - 0.5) * 1.4 * k else 0),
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
	local armR, armL = CFrame.identity, CFrame.identity -- turns an arm inward (about the upright axis)
	local seed = i.seed
	if i.gait == "shamble" and seed then
		-- E47: a limping walk. One leg swings, the other drags stiffly; the hips drop and the shoulders tip over the bad
		-- leg, one arm reaches while the other hangs, and the head lolls and jerks now and then.
		local bad = if seed > 0.5 then 1 else -1 -- +1 = right leg
		local limp = 0.35 + 0.5 * (seed * 13 % 1)
		local hip = HIP.shamble
		local good, drag = -hip * 1.15 * s * swing, -hip * (1 - 0.6 * limp) * s * swing
		rh, lh = if bad > 0 then drag else good, if bad > 0 then good else drag
		local onBad = math.max(0, math.cos(i.phase) * bad) -- weight on the bad leg
		body = rx(
			math.rad(if idle then 7 else 13) + math.sin(i.t * 1.1 + seed * 6) * 0.03 + 0.07 * onBad * swing
		) * ry(-bad * (0.05 + 0.2 * limp * onBad) * swing + math.sin(i.t * 0.8 + seed * 9) * 0.035) * rz(
			s * 0.12 * swing
		)
		lift = -0.22 * limp * onBad * swing
		local reach = 0.75 + 0.25 * math.sin(i.t * 1.7 + seed * 20)
		local hang = 0.35 + 0.35 * (seed * 29 % 1)
		local raiseR = if bad > 0 then a * hang else a * reach
		local raiseL = if bad > 0 then a * reach else a * hang
		if i.lunge > 0 then
			raiseR, raiseL = math.max(raiseR, a), math.max(raiseL, a)
		end
		rs, ls = raiseR + 0.22 * s * swing, -raiseL + 0.22 * s * swing
		local jerk = math.max(0, math.sin(i.t * 0.9 + seed * 40)) ^ 30
		neck = rx(0.1 * math.sin(i.t * 0.7 + seed * 5))
			* ry((seed - 0.5) * 0.5 + jerk * 0.4 * bad + 0.08 * s * swing)
			* rz(math.sin(i.phase * 0.5) * 0.1)
	elseif i.gait == "civil" then
		-- E55 people you escort: an ordinary walk that turns into a hunched, frightened jog with the speed
		local breath = math.sin(i.t * 1.5 + (seed or 0) * 6)
		body = rx(math.rad(3 + 9 * swing) + breath * 0.015)
			* ry(-0.035 * math.cos(i.phase) * swing)
			* rz(s * 0.09 * swing)
		lift = -0.06 * math.abs(s) * swing
		rs, ls = 0.06 + 0.62 * s * swing + 0.02 * breath, -0.06 + 0.62 * s * swing - 0.02 * breath
		rh, lh = -HIP.civil * s * swing, -HIP.civil * s * swing
		-- keeps looking over the shoulder
		neck = rz(math.sin(i.t * 0.55 + (seed or 0) * 9) ^ 3 * 0.8) * rx(-0.05 - 0.1 * swing)
	elseif i.gait == "soldier" then
		-- E51 armed people: both hands on the gun. Low while walking a post, at the shoulder in a fight; the arms kick
		-- with every shot, the left hand works the magazine during a reload, one knee down behind cover.
		local ready = not idle
		local breath = math.sin(i.t * 1.6 + (seed or 0) * 6) * 0.02
		body = rx(math.rad(if ready then 9 else 3)) * ry(if ready then 0.12 else 0) * rz(s * 0.06 * swing)
		rs = (if ready then 1.72 else 0.72) + breath + i.lunge * 0.1 + (if ready then 0 else 0.1 * s * swing)
		ls = -(if ready then 1.66 else 0.98) - breath - i.lunge * 0.1 + (if ready then 0 else 0.1 * s * swing)
		armR, armL = CFrame.Angles(0, 0.14, 0), CFrame.Angles(0, if ready then -0.62 else -0.72, 0)
		if i.lookPitch and ready then
			rs -= math.clamp(i.lookPitch, -0.5, 0.5)
			ls += math.clamp(i.lookPitch, -0.5, 0.5)
		end
		if i.state == "Reload" then
			local k = math.sin(i.t * 5.5)
			rs, ls = 1.05, -0.85 - 0.28 * k
			armL = CFrame.Angles(0, -0.5 - 0.22 * k, 0)
			neck = rx(0.35)
		end
		rh, lh = -HIP.soldier * s * swing, -HIP.soldier * s * swing
		if tele == "crouch" then
			lift, rh, lh = -1.15, -0.35, -1.5
			body = rx(math.rad(12))
			if i.state ~= "Reload" then
				rs, ls = rs + 0.06, ls - 0.06
			end
		end
	elseif i.gait == "sprint" then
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
	-- E47: legs are stiff, so the hips sink as the feet spread (feet stay on the ground instead of floating)
	local walk = if i.gait == "crawl" then nil else HIP[i.gait]
	if walk then
		lift -= LEG * (1 - math.cos(math.min(walk * math.abs(s) * swing, 1.2))) * 0.8
	end
	if i.turn then
		body *= ry(math.clamp(i.turn, -1, 1) * 0.2 * math.max(swing, 0.2))
	end
	if i.lookYaw then
		neck = rz(math.clamp(i.lookYaw, -1, 1)) * rx(math.clamp(i.lookPitch or 0, -0.6, 0.6)) * neck
	end
	local hit = i.hit or 0
	if hit > 0 and not tele then
		-- knocked back by the round: chest snaps away, the struck shoulder turns, arms fling
		local k = hit * hit * (FLINCH[i.gait] or 1)
		local side = i.hitSide or 0
		body *= rx(-0.42 * k) * rz(0.5 * side * k)
		rs, ls = rs + 0.5 * k, ls - 0.5 * k
		neck *= rx(-0.4 * k)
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
		rs = armR * rz(rs),
		ls = armL * rz(ls),
		rh = rz(rh),
		lh = rz(lh),
		neck = neck,
		wing = wing,
	}
end

return P
