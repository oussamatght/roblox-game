--!strict
-- Phase E53 (owner: "make the weapons and how I hold them like Call of Duty"): the small motions of a held gun as pure
-- maths on Config/ViewmodelAnim.feel. ViewmodelController adds them to the clips: breathing, a walking figure of eight,
-- leaning when strafing, dipping when landing, and an arc on the way up to the sights.
local F = {}

export type Offset = { pos: Vector3, rot: Vector3 } -- studs; degrees (pitch, yaw, roll)

-- raising the sights: quick at first, settling at the end; the gun dips and rolls a little on its way
function F.raise(f: any, aim: number): (number, Offset)
	local k = math.clamp(aim, 0, 1)
	k = 1 - (1 - k) ^ 2.4
	local mid = math.sin(math.pi * k)
	return k,
		{
			pos = Vector3.new(0, -f.raise.dip * mid, f.raise.back * mid),
			rot = Vector3.new(0, 0, f.raise.roll * mid),
		}
end

-- breathing: slow, never quite still; almost gone behind the sights
function F.breath(f: any, t: number, aim: number): Offset
	local w = 1 - aim * (1 - f.breath.aimed)
	local a = math.sin(t * f.breath.rate)
	local b = math.sin(t * f.breath.rate * 0.53 + 1.1)
	return {
		pos = Vector3.new(b * f.breath.side, a * f.breath.rise, 0) * w,
		rot = Vector3.new(a * f.breath.pitch, b * f.breath.pitch, b * f.breath.pitch * 0.6) * w,
	}
end

-- one step per half turn of `phase`: down on each footfall, side to side once per two steps, rolling with the hips
function F.walk(f: any, phase: number, amount: number, aim: number): Offset
	local w = amount * (1 - aim * (1 - f.walk.aimed))
	local s, c = math.sin(phase), math.cos(phase * 2)
	return {
		pos = Vector3.new(s * f.walk.side, c * f.walk.rise - f.walk.rise * 0.4, 0) * w,
		rot = Vector3.new(c * f.walk.pitch, s * f.walk.yaw, -s * f.walk.roll) * w,
	}
end

-- where the body goes the gun follows late: `side` / `ahead` = speed in view space as a share of a run (-1..1)
function F.drag(f: any, side: number, ahead: number, fall: number, aim: number): Offset
	local w = 1 - aim * (1 - f.drag.aimed)
	return {
		pos = Vector3.new(
			-side * f.drag.side,
			math.clamp(-fall * f.drag.fall, -f.drag.fallMax, f.drag.fallMax),
			math.max(ahead, 0) * f.drag.back
		) * w,
		rot = Vector3.new(math.clamp(-fall * f.drag.fallPitch, -6, 6), 0, -side * f.drag.roll) * w,
	}
end

function F.add(a: Offset, b: Offset): Offset
	return { pos = a.pos + b.pos, rot = a.rot + b.rot }
end

function F.cframe(o: Offset): CFrame
	return CFrame.new(o.pos) * CFrame.Angles(math.rad(o.rot.X), math.rad(o.rot.Y), math.rad(o.rot.Z))
end

-- moments of a clip (`beats` = { {t, strength}, ... }) passed between two progress values: a magazine that seats, a bolt
-- that slams shut
function F.beats(list: { any }?, from: number, to: number): number
	local sum = 0
	for _, b in list or {} do
		if b[1] > from and b[1] <= to then
			sum += b[2]
		end
	end
	return sum
end

return F
