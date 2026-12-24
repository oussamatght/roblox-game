--!strict
--!optimize 2
-- Phase E57: joints in the middle of limbs, as pure maths (Config/Limbs has the numbers; no Instances here).
-- CreaturePose and BossMotion pose stiff arms and legs. This module takes such a pose and
--   * walks the feet on the ground: a foot stands still while the body passes over it, then lifts and swings through,
--     and the hip and the knee are solved from where the foot is (so nothing slides, floats or sinks);
--   * bends elbows and wrists while the hand keeps going where the pose sends it;
--   * lets everything go limp when the body dies.
-- Space: the root part at scale 1 (floor at y = -3, forward = -Z). Angles are in radians.
local Pose = require(script.Parent.CreaturePose)

local L = {}

export type Leg = {
	hip: Vector3, -- in torso space
	upper: number,
	lower: number, -- knee to ankle
	thigh: number, -- how far forward thigh and shin lean in the mesh itself
	shin: number,
	ankle: number, -- height of the ankle above the sole
}
export type Fit = { pivot: Vector3, mid: Vector3, tip: Vector3, far: Vector3, dir: Vector3, len: number }
export type Stride = {
	half: number,
	high: number,
	toe: number,
	duty: number,
	height: number,
	bob: number,
	len: number,
}
export type Input = {
	gait: string,
	state: string?,
	telegraph: string?,
	phase: number,
	swing: number,
	run: number, -- 0 walk .. 1 run
	seed: number,
	hunt: number, -- 0 calm .. 1 reaching for prey
	lunge: number,
	dead: number,
	boss: boolean?,
	stiffArms: boolean?,
	dragging: boolean?, -- E58: broken legs trail behind a crawling body
	move: Vector3?, -- unit walking direction seen from the body (nil = forward)
	groundR: number?, -- height of the real ground under each foot, 0 = level with the body
	groundL: number?,
}
export type Bent = {
	pose: Pose.Pose,
	rk: number,
	lk: number,
	rf: number,
	lf: number,
	re: number,
	le: number,
	rw: number,
	lw: number,
}

local FLOOR = -3
local ROOT = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local RIGHT = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
local LEFT = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
local DOWN = -Vector3.yAxis
local ROOT_INV, RIGHT_INV, LEFT_INV = ROOT:Inverse(), RIGHT:Inverse(), LEFT:Inverse() -- E60: asked for in every pose

local function mix(a: { number }, k: number): number
	return a[1] + (a[2] - a[1]) * k
end
local function smooth(k: number): number
	local c = math.clamp(k, 0, 1)
	return c * c * (3 - 2 * c)
end

-- Finds the joints of a limb from its vertices: `pivot` is the shoulder or hip (same space as the points).
function L.fit(points: { Vector3 }, pivot: Vector3, shape: any, cfg: any): Fit?
	local most = 0
	for _, p in points do
		most = math.max(most, (p - pivot).Magnitude)
	end
	if most < 1e-3 then
		return nil
	end
	local far, n = Vector3.zero, 0
	for _, p in points do
		if (p - pivot).Magnitude > most * (1 - cfg.far) then
			far += p
			n += 1
		end
	end
	far /= n
	local span = far - pivot
	local len = span.Magnitude
	if len < most * 0.4 then
		return nil -- a ball or a robe around the joint: nothing to bend
	end
	local dir = span / len
	-- the joint sits in the middle of the limb's cross-section, not on the straight line
	local function centre(share: number): Vector3
		local lo, hi, any = Vector3.one * math.huge, -Vector3.one * math.huge, false
		for _, p in points do
			if math.abs((p - pivot):Dot(dir) - share * len) < cfg.slice * len then
				lo, hi, any = lo:Min(p), hi:Max(p), true
			end
		end
		local line = pivot + dir * share * len
		if not any then
			return line
		end
		local c = (lo + hi) / 2
		return c - dir * ((c - line):Dot(dir))
	end
	return { pivot = pivot, mid = centre(shape.mid), tip = centre(shape.tip), far = far, dir = dir, len = len }
end

-- How much a vertex belongs to { upper, lower, tip }; the three add up to 1.
function L.weights(p: Vector3, f: Fit, cfg: any): (number, number, number)
	local soft, softTip = cfg.soft * f.len, cfg.softTip * f.len
	local below = smooth(((p - f.mid):Dot(f.dir) + soft) / (2 * soft))
	local ends = smooth(((p - f.tip):Dot(f.dir) + softTip) / (2 * softTip))
	return 1 - below, below * (1 - ends), below * ends
end

-- 0 at a walk .. 1 at a run
function L.run(cfg: any, speed: number, scale: number): number
	return math.clamp((speed / scale - cfg.walkAt) / (cfg.runAt - cfg.walkAt), 0, 1)
end

-- The step of a style for legs `len` long. A foot reaches as far as the leg allows at that hip height.
function L.stride(style: any, run: number, len: number): Stride
	local bend = mix(style.bend, run)
	return {
		half = len * math.sqrt(math.max(0.985 - bend * bend, 0.02)),
		high = style.high * len * (0.6 + 0.4 * run),
		toe = style.toe * len,
		duty = mix(style.duty, run),
		height = bend * len,
		bob = style.bob * len * (1 - 2 * run),
		len = len,
	}
end

-- Phase speed at which a standing foot moves back exactly as fast as the body moves forward.
function L.cadence(cfg: any, s: Stride, speed: number, scale: number): number
	return math.clamp(speed * math.pi * s.duty / (s.half * scale), 0, cfg.maxRate)
end

-- Where in its cycle a foot is: 0 = just put down in front. The right foot lands at phase 3/2 pi, like CreaturePose.
function L.beat(phase: number, right: boolean): number
	return (phase / (2 * math.pi) - (if right then 0.75 else 0.25)) % 1
end

-- distance in front of the hip, height above the ground and pitch (+ = toes up) of a foot
function L.foot(s: Stride, u: number, lift: number): (number, number, number)
	if u < s.duty then
		local v = u / s.duty
		local push = math.max(0, (v - 0.7) / 0.3)
		local strike = math.max(0, 1 - v / 0.18)
		return s.half * (1 - 2 * v), s.toe * lift * push * push, 0.3 * strike * lift - 0.65 * push * lift
	end
	local v = (u - s.duty) / (1 - s.duty)
	return s.half * (2 * smooth(v) - 1),
		(s.toe * (1 - v) ^ 2 + s.high * math.sin(math.pi * v)) * lift,
		(-0.65 + 0.95 * smooth(v)) * lift
end

-- Turns a leg so that its ankle is at `at`. Returns the turn about the hip (torso space), the knee bend and how far the
-- shin leans forward compared with the mesh at rest.
function L.reach(leg: Leg, torso: CFrame, at: Vector3): (CFrame, number, number)
	local v = at - torso * leg.hip
	local side = math.atan2(v.X, math.max(-v.Y, 0.05))
	local down = math.sqrt(v.X * v.X + v.Y * v.Y)
	local a, b = leg.upper, leg.lower
	local d = math.clamp(math.sqrt(down * down + v.Z * v.Z), math.abs(a - b) + 0.05, (a + b) * 0.999)
	local line = math.atan2(-v.Z, down)
	local open = math.acos(math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1))
	local knee = math.pi - math.acos(math.clamp((a * a + b * b - d * d) / (2 * a * b), -1, 1))
	local thigh = line + open - leg.thigh
	local bend = knee - (leg.thigh - leg.shin)
	return torso.Rotation:Inverse() * CFrame.Angles(0, 0, side) * CFrame.Angles(thigh, 0, 0),
		bend,
		thigh - bend
end

-- where the ankle of a solved leg is (specs)
function L.ankle(leg: Leg, torso: CFrame, turn: CFrame, bend: number): Vector3
	local up = CFrame.Angles(leg.thigh, 0, 0) * DOWN * leg.upper
	local low = CFrame.Angles(-bend, 0, 0) * CFrame.Angles(leg.shin, 0, 0) * DOWN * leg.lower
	return torso * (leg.hip + turn * (up + low))
end

function L.torso(body: CFrame, lift: number): CFrame
	return ROOT * body * ROOT_INV + Vector3.new(0, lift, 0)
end

local function frac(x: number): number
	return x % 1
end

-- elbows and wrists: { right, left }
local function arms(cfg: any, i: Input): (any, number, number, number)
	local a = cfg.arms[if i.boss then "boss" else i.gait] or cfg.arms.shamble
	if i.stiffArms then
		return a, 0, 0, 0
	end
	local s = math.sin(i.phase)
	local wind = if i.telegraph and i.telegraph ~= "crouch" then 1 else 0
	local loose = 1 - math.clamp(i.lunge, 0, 1) * 0.9
	local function elbow(forward: number, own: number): number
		local rest = a.rest + a.spread * own + a.reach * i.hunt + a.run * i.run
		-- an arm folds as it swings forward and opens on the way back
		rest += 0.35 * (a.rest + a.run * i.run) * forward * i.swing
		return math.max((rest + (a.wind - rest) * wind) * loose, 0)
	end
	return a, elbow(s, frac(i.seed * 17)), elbow(-s, frac(i.seed * 31)), a.wrist * loose
end

local function limp(cfg: any, p: Pose.Pose, i: Input): Bent
	local d = cfg.dead
	local k = smooth(i.dead / d.time)
	local seed = i.seed
	local onFace = p.body:VectorToWorldSpace(Vector3.zAxis).Y < -0.3 -- root joint space: +Z is up, -Y forward
	local knee = if onFace then d.flat else 1
	return {
		pose = p,
		rk = mix(d.knee, frac(seed * 11)) * k * knee,
		lk = mix(d.knee, frac(seed * 23)) * k * knee,
		rf = d.foot * k,
		lf = d.foot * k,
		re = if i.stiffArms then 0 else mix(d.elbow, frac(seed * 37)) * k,
		le = if i.stiffArms then 0 else mix(d.elbow, frac(seed * 41)) * k,
		rw = if i.stiffArms then 0 else 0.3 * k,
		lw = if i.stiffArms then 0 else 0.3 * k,
	}
end

-- The pose with bent limbs. right / left are this body's legs.
function L.bend(cfg: any, p: Pose.Pose, i: Input, right: Leg, left: Leg): Bent
	if i.state == "Dead" then
		return limp(cfg, p, i)
	end
	local a, re, le, wrist = arms(cfg, i)
	local out: Bent = {
		pose = table.clone(p),
		rk = 0,
		lk = 0,
		rf = 0,
		lf = 0,
		re = re,
		le = le,
		rw = wrist,
		lw = wrist,
	}
	local pose = out.pose
	pose.rs = p.rs * CFrame.Angles(0, 0, -re * a.carry)
	pose.ls = p.ls * CFrame.Angles(0, 0, le * a.carry)
	local style = cfg.styles[i.gait]
	local s = math.sin(i.phase)
	if not style and not i.boss then
		-- crawlers drag their legs, fliers and drifters let them trail
		if i.gait == "crawl" then
			local push = if i.dragging then 0.12 else 1
			out.rk, out.lk = (0.75 + 0.5 * s * i.swing) * push, (0.75 - 0.5 * s * i.swing) * push
		else
			out.rk, out.lk = 0.55 + 0.1 * s, 0.35 - 0.1 * s
			out.rf, out.lf = -0.5, -0.5
		end
		return out
	end
	local gr, gl = i.groundR or 0, i.groundL or 0
	local len = (right.upper + right.lower + left.upper + left.lower) / 2
	local toe = (right.ankle + left.ankle) / 2
	local torso = L.torso(p.body, 0)
	local hips = ((torso * right.hip).Y + (torso * left.hip).Y) / 2
	local fr, fl = Vector3.zero, Vector3.zero -- wanted ankles
	local pr, pl = 0, 0 -- wanted pitch of the feet
	if i.boss then
		-- where the pose put its stiff legs, a little shorter, with the stepping foot lifted
		local dr = torso.Rotation * (RIGHT * p.rh * RIGHT_INV) * DOWN
		local dl = torso.Rotation * (LEFT * p.lh * LEFT_INV) * DOWN
		local reach = cfg.boss.bend * len
		fr, fl = torso * right.hip + dr * reach, torso * left.hip + dl * reach
		-- the pose stands on legs two studs long; how high that is above the floor is how high it jumped
		local stood = math.min(
			(torso * Vector3.new(1, -1, 0) + dr * 2).Y,
			(torso * Vector3.new(-1, -1, 0) + dl * 2).Y
		) + p.lift
		local air = math.max(stood - FLOOR, 0)
		pose.lift = FLOOR + air + toe + math.min(gr, gl) - math.min(fr.Y, fl.Y)
		local up = Vector3.new(0, pose.lift, 0)
		fr, fl = fr + up, fl + up
		local c = math.cos(i.phase)
		local high = cfg.boss.high * len * i.swing
		fr = Vector3.new(fr.X, math.max(fr.Y, FLOOR + toe + gr) + high * math.max(0, -c), fr.Z)
		fl = Vector3.new(fl.X, math.max(fl.Y, FLOOR + toe + gl) + high * math.max(0, c), fl.Z)
		pr, pl = -0.35 * math.max(0, -c) * i.swing, -0.35 * math.max(0, c) * i.swing
	else
		local st = L.stride(style, i.run, len)
		local go = math.clamp(i.swing / 0.4, 0, 1) -- the feet come together when it stops
		local ur, ul = L.beat(i.phase, true), L.beat(i.phase, false)
		local bad = if style.limp then (if i.seed > 0.5 then 1 else -1) else 0
		local drag = 1 - (style.limp or 0) * (1 - 0.6 * i.run)
		local ar, hr, tr = L.foot(st, ur, if bad > 0 then drag else 1)
		local al, hl, tl = L.foot(st, ul, if bad < 0 then drag else 1)
		pr, pl = tr * go, tl * go
		local kneel = i.telegraph and cfg.crouch[i.telegraph]
		local height = st.height + st.bob * math.cos(2 * i.phase) * go
		if style.limp and go > 0 then
			-- the hips drop on the bad leg
			height -= 0.03 * len * math.max(0, math.cos(i.phase) * bad) * go
		end
		height += (0.975 - mix(style.bend, i.run)) * len * (1 - go) * (if i.gait == "beast" then 0 else 1)
		pose.lift = FLOOR + toe + height + math.min(gr, gl) - hips
		if kneel then
			pose.lift = math.min(pose.lift, p.lift)
		end
		local move = i.move or Vector3.new(0, 0, -1)
		local up = Vector3.new(0, pose.lift, 0)
		local function put(leg: Leg, along: number, high: number, ground: number, back: number): Vector3
			local at = torso * leg.hip + up
			-- the feet stay under the middle of the body, not under a leaning hip
			local x = leg.hip.X * (1 - 0.15 * go) + move.X * along * go
			local z = move.Z * along * go + back * len
			return Vector3.new(x, FLOOR + toe + ground + high * go, z + 0.35 * at.Z)
		end
		fr = put(right, ar, hr, gr, if kneel then kneel else 0)
		fl = put(left, al, hl, gl, if kneel then -kneel * 0.6 else 0)
		if kneel and kneel > 0 then
			pr -= 0.7 -- on the toes of the kneeling leg
		end
	end
	local at = torso + Vector3.new(0, pose.lift, 0)
	local tr, kr, sr = L.reach(right, at, fr)
	local tl, kl, sl = L.reach(left, at, fl)
	pose.rh, pose.lh = RIGHT_INV * tr * RIGHT, LEFT_INV * tl * LEFT
	out.rk, out.lk = kr, kl
	out.rf, out.lf = pr - sr, pl - sl
	return out
end

return L
