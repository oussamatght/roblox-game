--!strict
-- Phase E19: evaluates first-person animation clips (Config/ViewmodelAnim). Pure and unit-tested.
-- sample(keys, k) eases between the keys around k (0..1); fields missing from a key count as zero.
local A = {}

export type Sample = { pos: Vector3, rot: Vector3, arm: Vector3, apos: Vector3, mag: number }

local ZERO = Vector3.zero

local function vec(t: { number }?): Vector3
	return if t then Vector3.new(t[1] or 0, t[2] or 0, t[3] or 0) else ZERO
end

function A.zero(): Sample
	return { pos = ZERO, rot = ZERO, arm = ZERO, apos = ZERO, mag = 0 }
end

local function ease(x: number): number
	return x * x * (3 - 2 * x) -- smoothstep
end

function A.sample(keys: { any }, k: number): Sample
	local n = #keys
	if n == 0 then
		return A.zero()
	end
	k = math.clamp(k, 0, 1)
	local a, b = keys[1], keys[n]
	for i = 1, n - 1 do
		if k >= keys[i].t and k <= keys[i + 1].t then
			a, b = keys[i], keys[i + 1]
			break
		end
	end
	local span = b.t - a.t
	local w = if span > 0 then ease((k - a.t) / span) else 0
	return {
		pos = vec(a.pos):Lerp(vec(b.pos), w),
		rot = vec(a.rot):Lerp(vec(b.rot), w),
		arm = vec(a.arm):Lerp(vec(b.arm), w),
		apos = vec(a.apos):Lerp(vec(b.apos), w),
		-- the magazine appears / disappears at a key, it does not fade
		mag = if w < 0.5 then (a.mag or 0) else (b.mag or 0),
	}
end

-- a + b * weight (layers: reload / fire action / sprint carry)
function A.add(a: Sample, b: Sample, weight: number): Sample
	return {
		pos = a.pos + b.pos * weight,
		rot = a.rot + b.rot * weight,
		arm = a.arm + b.arm * weight,
		apos = a.apos + b.apos * weight,
		mag = math.max(a.mag, if weight > 0.5 then b.mag else 0),
	}
end

-- gun offset CFrame from a sample (degrees -> radians; pitch about X, yaw about Y, roll about Z)
function A.gunCFrame(s: Sample): CFrame
	local r = s.rot
	return CFrame.new(s.pos) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
end

-- support-arm transform in gun space: slide by apos, swing about the shoulder point (arm.X = hand down)
function A.armCFrame(s: Sample, shoulder: Vector3): CFrame
	local a = s.arm
	return CFrame.new(s.apos)
		* CFrame.new(shoulder)
		* CFrame.Angles(math.rad(-a.X), math.rad(a.Y), math.rad(a.Z))
		* CFrame.new(-shoulder)
end

-- E53: a reload of n shells, one after the other, the gun rolled to show the loading port; `pump` = it was empty, so it
-- ends on a stroke of the pump. def = Config/ViewmodelAnim.shells. Returns keys and the beats of the shells going in.
function A.shells(def: any, n: number, pump: boolean): ({ any }, { any })
	n = math.max(n, 1)
	local total = n + if pump then 1 else 0.5
	local lead = math.min(0.35 / total, 0.12)
	local span = (n - 0.15) / total - lead
	local keys: { any } = { { t = 0 }, { t = lead, pos = def.pos, rot = def.rot } }
	local beats: { any } = {}
	local w = span / n
	for i = 0, n - 1 do
		local s = lead + i * w
		table.insert(keys, { t = s + w * 0.42, pos = def.pos, rot = def.rot, arm = def.down, mag = 1 })
		table.insert(keys, { t = s + w * 0.78, pos = def.push, rot = def.pushRot, arm = def.up, mag = 1 })
		table.insert(keys, { t = s + w * 0.95, pos = def.pos, rot = def.rot, arm = def.up })
		table.insert(beats, { s + w * 0.8, def.beat })
	end
	if pump then
		local p = lead + span
		local rest = 1 - p
		table.insert(keys, { t = p + rest * 0.45, pos = def.rack, rot = def.rackRot, apos = def.stroke })
		table.insert(keys, { t = p + rest * 0.7, pos = def.rack, rot = def.rackRot })
		table.insert(beats, { p + rest * 0.47, 0.6 })
		table.insert(beats, { p + rest * 0.72, 0.8 })
	end
	table.insert(keys, { t = 1 })
	return keys, beats
end

-- the clip set for a weapon category
function A.set(sets: { [string]: string }, category: string?): string
	return (category and sets[category]) or "rifle"
end

-- the after-shot action for a gun: "fire" clip for pump shotguns and bolt-action snipers, else nil
function A.action(actions: any, set: string, rpm: number): boolean
	if set == "shotgun" then
		return rpm <= actions.pumpRpm
	elseif set == "sniper" then
		return rpm <= actions.boltRpm
	end
	return false
end

-- melee clip length for a swing interval
function A.meleeLength(m: any, interval: number): number
	return math.clamp(interval * m.fraction, m.min, m.max)
end

return A
