--!strict
-- E47 (owner: "when I am inside a car or helicopter it starts to move by itself"): the along / sideways force for a
-- ground vehicle. The suspension pushes along the car's own up axis, so a car that sat slightly tilted (crew weight on
-- one side, a gentle slope, a kerb) was pushed forward or sideways for ever and only weakly braked. Without throttle
-- this cancels that push and holds the car still, like tyres and a parking brake do. Pure maths; tested in Fixes47.spec.
local D = {}

export type Tune = {
	inputDead: number, -- stick / key values under this count as no input
	driveGain: number,
	grip: number,
	holdGain: number, -- braking per stud/s once slower than holdSpeed without throttle
	coastGain: number, -- engine braking per stud/s above it
	holdSpeed: number,
	maxHold: number, -- strongest tilt push (fraction of gravity) the tyres can hold; steeper slopes still slide
	handbrakeGrip: number,
	climb: number?, -- E52: share of a slope's pull made up for under throttle
}

function D.input(v: number, dead: number): number
	return if math.abs(v) < dead then 0 else v
end

-- The client sets forces once per frame and the engine keeps them until the next one, so after a slow frame (a phone, a
-- loading hitch) a plain spring or brake overshoots: the car bounced, tipped and slid off by itself. These "implicit"
-- forms use the force that is right at the END of the frame and cannot overshoot, however long the frame is.
local function damped(gain: number, dt: number): number
	return gain / (1 + gain * dt)
end

-- frame time to plan for: remembers recent hitches (they come in bursts)
function D.frame(worst: number, dt: number): number
	return math.clamp(math.max(dt, worst * 0.97), 1 / 240, 0.2)
end

-- one suspension corner: carries `weight` at rest; `off` = how much deeper than rest it is, `v` = its upward speed,
-- `mass` = the share of the car this corner moves
function D.spring(
	k: number,
	damp: number,
	weight: number,
	off: number,
	v: number,
	mass: number,
	dt: number
): number
	local f = (k * off - (damp + k * dt) * v) / (1 + (damp * dt + k * dt * dt) / mass)
	return math.max(0, weight + f)
end

-- push: suspension + gravity force on the car this frame. target: wanted forward speed (nil = no throttle).
function D.force(
	t: Tune,
	mass: number,
	gravity: number,
	push: Vector3,
	look: Vector3,
	right: Vector3,
	vel: Vector3,
	target: number?,
	accel: number,
	handbrake: boolean,
	dt: number
): Vector3
	local limit = mass * gravity * t.maxHold
	local fwd, lat = vel:Dot(look), vel:Dot(right)
	local along
	if target then
		along = math.clamp((target - fwd) * damped(t.driveGain, dt), -accel * 1.5, accel) * mass
			- math.clamp(push:Dot(look), -limit, limit) * (t.climb or 0)
	else
		local gain = if math.abs(fwd) < t.holdSpeed then t.holdGain else t.coastGain
		along = math.clamp(-fwd * damped(gain, dt), -accel * 1.5, accel * 1.5) * mass
			- math.clamp(push:Dot(look), -limit, limit)
	end
	local side = -lat * damped(t.grip * (if handbrake then t.handbrakeGrip else 1), dt) * mass
		- math.clamp(push:Dot(right), -limit, limit)
	return look * along + right * side
end

return D
