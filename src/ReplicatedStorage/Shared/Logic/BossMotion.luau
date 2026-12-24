--!strict
--!optimize 2
-- Phase E55: boss animation as pure maths (Config/BossMotion has the clips and styles; no Instances here).
-- A pose is a table of channels. The walk of the boss's style gives the base, a clip is laid over it, and `solve` turns
-- the channels into the same joint transforms as Logic/CreaturePose: the body bends at the waist, the legs stay upright
-- over their feet, and the hips sink exactly as far as the legs are spread, so big bosses neither slide nor float.
local Pose = require(script.Parent.CreaturePose)

local L = {}

type Ch = { [string]: any }
type Key = { t: number, ease: string?, rest: boolean?, ch: Ch }
type Seq = { keys: { Key }, length: number, last: Ch, legs: boolean }
export type Clip = { wind: Seq?, hit: Seq?, amp: number, rate: number }
export type Kit = { style: any, clips: { [string]: Clip }, telegraphs: { [string]: string }, cfg: any }
export type Input = {
	t: number,
	phase: number,
	swing: number,
	seed: number,
	state: string?,
	telegraph: string?,
	teleT: number, -- seconds since the warning began
	strike: string?, -- the warning that just ended
	strikeT: number,
	attackT: number, -- seconds since the last blow
	attacks: number, -- how many blows so far (they alternate sides)
	bornT: number, -- seconds since it appeared
	phaseT: number, -- seconds since it changed phase
	exposed: boolean,
	exposedT: number,
	dead: number,
	enraged: boolean,
	lookYaw: number,
	lookPitch: number,
	turn: number,
	hit: number,
	hitSide: number,
}

local LEG = 2
local LINEAR = { lift = true, push = true, plant = true }
local MIRROR = { rs = "ls", ls = "rs", ro = "lo", lo = "ro", ri = "li", li = "ri", rh = "lh", lh = "rh" }
local NEGATE = { yaw = true, roll = true, look = true, tilt = true }
local ANGLES =
	{ "hip", "arm", "sway", "twist", "wide", "lean", "hang", "out", "nod", "tilt", "roll", "inward", "trail" }

local function compileSeq(list: { any }, from: Ch?): Seq
	local keys: { Key } = {}
	local carry: Ch = if from then table.clone(from) else {}
	local legs = false
	if from then
		table.insert(keys, { t = 0, ch = table.clone(from) })
	end
	for _, k in list do
		legs = legs or k.legs == true
		if k.rest then
			table.insert(keys, { t = k.t, rest = true, ch = {} })
			continue
		end
		for name, v in k do
			if name ~= "t" and name ~= "ease" and name ~= "legs" then
				carry[name] = if LINEAR[name] then v else math.rad(v)
			end
		end
		table.insert(keys, { t = k.t, ease = k.ease, ch = table.clone(carry) })
	end
	return { keys = keys, length = keys[#keys].t, last = carry, legs = legs }
end

local cache: { [any]: { [string]: Clip } } = {}
function L.compile(cfg: any): { [string]: Clip }
	local done = cache[cfg]
	if done then
		return done
	end
	local out: { [string]: Clip } = {}
	for name, c in cfg.clips do
		local wind = if c.wind then compileSeq(c.wind) else nil
		local hit = nil
		if c.hit then
			local first = c.hit[1]
			local from = if wind then table.clone(wind.last) else nil
			if from and first.legs then
				from.rh, from.lh = nil, nil -- the running legs take over
			end
			hit = compileSeq(c.hit, from)
		end
		out[name] = {
			wind = wind,
			hit = hit,
			amp = math.rad(c.hold and c.hold.amp or 0),
			rate = c.hold and c.hold.rate or 0,
		}
	end
	cache[cfg] = out
	return out
end

-- the motion of one creature, nil for ordinary infected
function L.kit(cfg: any, id: string, zombie: any?): Kit?
	local own = cfg.bosses[id]
	local base = own and own.style
	if not base then
		if not zombie or (zombie.tier ~= "miniboss" and zombie.tier ~= "boss") then
			return nil
		end
		base = cfg.kin[zombie.kin or id] or "brute"
		if table.find(zombie.abilities or {}, "fly") then
			base = "winged"
		end
	end
	local style = table.clone(cfg.styles[base])
	for k, v in own or {} do
		style[k] = v
	end
	for _, k in ANGLES do
		style[k] = math.rad(style[k] or 0)
	end
	local tele = table.clone(cfg.telegraphs)
	for k, v in (own and own.clips) or {} do
		tele[k] = v
	end
	return { style = style, clips = L.compile(cfg), telegraphs = tele, cfg = cfg }
end

local function ease(k: number, kind: string?): number
	if kind == "in" then
		return k * k
	elseif kind == "out" then
		return 1 - (1 - k) * (1 - k)
	end
	return k * k * (3 - 2 * k)
end

-- lays `seq` at time `t` over the base channels (changes `ch`); a channel a key does not name stays at the base
function L.over(ch: Ch, seq: Seq, t: number, side: number)
	local a: Key? = nil
	local b = seq.keys[#seq.keys]
	for _, k in seq.keys do
		if t < k.t then
			b = k
			break
		end
		a = k
	end
	local k = 1
	if a ~= b then
		local t0 = if a then a.t else 0
		k = ease(math.clamp((t - t0) / math.max(b.t - t0, 1e-3), 0, 1), b.ease)
	end
	local from: Ch = if a then a.ch else {}
	local to = b.ch
	local out: Ch = {}
	local function put(name: string)
		local target, sign = name, 1
		if side < 0 then
			target = MIRROR[name] or name
			sign = if NEGATE[name] then -1 else 1
		end
		if out[target] == nil then
			local rest = ch[target] or 0
			local v0 = if from[name] ~= nil then from[name] * sign else rest
			local v1 = if to[name] ~= nil then to[name] * sign else rest
			out[target] = v0 + (v1 - v0) * k
		end
	end
	for name in from do
		put(name)
	end
	for name in to do
		put(name)
	end
	for name, v in out do
		ch[name] = v
	end
end

-- standing, breathing and walking of a style
function L.walk(style: any, i: Input): Ch
	local s, c = math.sin(i.phase), math.cos(i.phase)
	if style.snap then
		-- stiff bodies hold each step and jerk into the next
		s = math.sign(s) * math.abs(s) ^ style.snap
	end
	local sw = i.swing
	local breath = math.sin(i.t * style.breath[2] * 2 + i.seed * 6)
	local ch: Ch = {
		lean = style.lean + math.rad(style.breath[1]) * breath + math.rad(6) * sw,
		roll = style.roll - style.sway * c * sw,
		yaw = style.twist * s * sw + math.clamp(i.turn, -1, 1) * 0.35,
		lift = -style.bob * math.abs(s) ^ 6 * sw,
		push = 0,
		rs = style.hang + style.arm * s * sw - 0.03 * breath,
		ls = style.hang - style.arm * s * sw - 0.03 * breath,
		ro = style.out + 0.03 * breath,
		lo = style.out + 0.03 * breath,
		ri = style.inward,
		li = style.inward,
		rh = -style.hip * s * sw,
		lh = style.hip * s * sw,
		nod = style.nod,
		look = 0,
		tilt = style.tilt + math.sin(i.t * 0.7 + i.seed * 9) * 0.05,
		wing = 0,
		plant = 1,
		wide = style.wide,
	}
	if style.slither then
		local w = math.rad(style.slither[1])
		ch.roll += math.sin(i.t * style.slither[2] * 2) * w
		ch.yaw += math.cos(i.t * style.slither[2] * 2) * w
		ch.tilt -= math.sin(i.t * style.slither[2] * 2) * w
	end
	if style.hover then
		ch.lift += style.hover + math.sin(i.t * 1.7 + i.seed * 6) * style.hover * 0.3
		ch.rh -= style.trail * (0.4 + 0.6 * sw)
		ch.lh -= style.trail * (0.7 + 0.5 * sw)
	end
	if style.flap then
		local f = style.flap
		ch.wing = math.sin(i.t * (f[3] + (f[1] - f[3]) * sw)) * math.rad(f[4] + (f[2] - f[4]) * sw)
	end
	return ch
end

-- like CreaturePose.cadence: the feet cover exactly the ground the boss moves over
function L.cadence(kit: Kit, speed: number, scale: number): number
	local hip = kit.style.hip
	if hip <= 0 or kit.style.hover then
		return 1.5 + speed * 0.2
	end
	local stride = 4 * LEG * scale * math.sin(hip * math.max(Pose.swing(speed, scale), 0.4))
	return math.clamp(speed * 2 * math.pi / stride, 0, 22)
end

local ROOT = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local RHIP = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
local LHIP = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
local WAIST = Vector3.new(0, 0, -1) -- root joint space: its Z is up, the hips are one stud below the centre

function L.solve(ch: Ch): Pose.Pose
	local rot = CFrame.Angles(0, 0, ch.yaw) * CFrame.Angles(ch.lean, 0, 0) * CFrame.Angles(0, ch.roll, 0)
	local plant = math.clamp(ch.plant, 0, 1)
	local shift = (WAIST - rot * WAIST) + Vector3.new(0, -ch.push, 0)
	-- upright legs under a bent body
	local torso = ROOT * CFrame.new(shift) * rot * ROOT:Inverse()
	local back = torso.Rotation:Inverse()
	local wide = ch.wide or 0
	local low = math.huge
	local function leg(hip: CFrame, forward: number, sign: number): CFrame
		local level = CFrame.new():Lerp(hip:Inverse() * back * hip, plant)
		local turn = level * CFrame.Angles(-wide, 0, 0) * CFrame.Angles(0, 0, forward * sign)
		-- where this foot ends up (hip socket at sign, -1; the foot two studs down the leg)
		local foot = torso
			* (Vector3.new(sign, -1, 0) + hip * turn * hip:Inverse() * Vector3.new(-0.5 * sign, -LEG, 0))
		low = math.min(low, foot.Y)
		return turn
	end
	local rh, lh = leg(RHIP, ch.rh, 1), leg(LHIP, ch.lh, -1)
	return {
		body = CFrame.new(shift) * rot,
		lift = ch.lift - (low + 1 + LEG) * plant, -- the lower foot touches the ground
		rs = CFrame.Angles(0, ch.ri, 0) * CFrame.Angles(-ch.ro, 0, 0) * CFrame.Angles(0, 0, ch.rs),
		ls = CFrame.Angles(0, -ch.li, 0) * CFrame.Angles(-ch.lo, 0, 0) * CFrame.Angles(0, 0, -ch.ls),
		rh = rh,
		lh = lh,
		neck = CFrame.Angles(0, 0, ch.look) * CFrame.Angles(ch.nod, 0, 0) * CFrame.Angles(0, ch.tilt, 0),
		wing = ch.wing,
	}
end

-- what the boss is doing now: clip, part ("wind" | "hit"), time in it, side
function L.pick(kit: Kit, i: Input): (string?, string, number, number)
	local style, cfg = kit.style, kit.cfg
	local function length(name: string?): number
		local clip = name and kit.clips[name]
		return if clip and clip.hit then clip.hit.length else 0
	end
	if i.state == "Dead" then
		return style.death, "wind", i.dead, 1
	elseif i.exposed then
		return "spent", "wind", i.exposedT, 1
	elseif i.phaseT < length("rage") then
		return "rage", "hit", i.phaseT, 1
	end
	local side = if i.attacks % 2 == 0 then 1 else -1
	local warned = i.telegraph and kit.telegraphs[i.telegraph]
	if warned then
		if i.attackT < i.teleT and i.attackT < length(warned) then
			return warned, "hit", i.attackT, side -- several blows in one warning swing from side to side
		end
		return warned, "wind", i.teleT, 1
	end
	local struck = i.strike and kit.telegraphs[i.strike]
	if struck and i.strikeT < length(struck) then
		if i.attackT < i.strikeT + cfg.strikeGap then
			return struck, "hit", i.attackT, side
		end
		return struck, "hit", i.strikeT, 1
	end
	local blow = style.melee[i.attacks % #style.melee + 1]
	if i.attackT < length(blow) then
		return blow, "hit", i.attackT, side
	end
	if i.bornT < length("arrive") then
		return "arrive", "hit", i.bornT, 1
	end
	if i.swing < cfg.restSwing and i.state ~= "Attack" then
		local clock = i.t + i.seed * style.every
		local habit = style.habits[math.floor(clock / style.every) % #style.habits + 1]
		local at = clock % style.every
		if at < length(habit) then
			return habit, "hit", at, 1
		end
	end
	return nil, "", 0, 1
end

-- the pose, and a name for it: when the name changes the controller cross-fades
function L.sample(kit: Kit, i: Input): (Pose.Pose, string)
	local ch = L.walk(kit.style, i)
	local name, part, at, side = L.pick(kit, i)
	local clip = name and kit.clips[name]
	local seq: Seq? = if clip then (if part == "wind" then clip.wind else clip.hit) else nil
	if i.state == "Dead" then
		ch.lift = 0 -- what hovered comes down
	end
	if clip and seq then
		L.over(ch, seq, at, side)
		if part == "wind" and at > seq.length and i.state ~= "Dead" then
			-- held: strain (fast) or panting (slow), growing a little the longer it lasts
			local amp = clip.amp * math.min(0.5 + (at - seq.length), 1.6)
			ch.lean += math.sin(i.t * clip.rate) * amp
			ch.rs += math.sin(i.t * clip.rate * 1.13) * amp
			ch.ls += math.sin(i.t * clip.rate * 0.91) * amp
		end
	end
	if i.state ~= "Dead" then
		-- the head stays level and watches its prey unless the clip moves it a lot
		ch.nod -= math.clamp(ch.lean, 0, 1.2) * kit.cfg.levelHead
		if not clip or part ~= "hit" then
			ch.look += math.clamp(i.lookYaw, -1, 1)
			ch.nod += math.clamp(i.lookPitch, -0.6, 0.6)
		end
		if i.hit > 0 then
			local k = i.hit * i.hit * kit.cfg.flinch
			ch.lean -= 0.42 * k
			ch.yaw += 0.5 * i.hitSide * k
		end
		if i.enraged then
			ch.roll += math.sin(i.t * 30) * 0.015
		end
	end
	return L.solve(ch), (name or "walk") .. part
end

return L
