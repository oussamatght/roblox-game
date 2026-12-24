--!strict
-- Phase E52 (owner: "fix the movement when I drive anything and the camera"): how a vehicle answers its driver. Keys are
-- on / off, so inputs ease in and out like a wheel and a pedal; the engine pulls hardest from standstill; brakes are
-- stronger than the engine; the faster you go, the wider you turn; the outside camera swings back behind the vehicle and
-- opens up with speed. Pure maths on Config/Vehicles.handling; used by VehicleController.
local H = {}

-- moves a value toward `want`: `rise` per second away from zero, `fall` per second back (or through) zero
function H.ease(cur: number, want: number, rise: number, fall: number, dt: number): number
	local away = want ~= 0 and (cur == 0 or (cur > 0) == (want > 0)) and math.abs(want) > math.abs(cur)
	local step = (if away then rise else fall) * dt
	return cur + math.clamp(want - cur, -step, step)
end

-- engine or brake strength now. throttle -1..1, fwd = speed along the nose
function H.accel(h: any, accel: number, maxSpeed: number, throttle: number, fwd: number): number
	if throttle ~= 0 and math.abs(fwd) > h.brakeFrom and (throttle > 0) ~= (fwd > 0) then
		return accel * h.brake
	end
	local k = math.clamp(math.abs(fwd) / maxSpeed, 0, 1)
	return accel * (h.pull[1] + (h.pull[2] - h.pull[1]) * k)
end

-- turning rate (rad/s, + = left). Wheels must roll to steer; tracks turn on the spot; tyres hold only so much sideways
function H.yawRate(
	h: any,
	class: string,
	turn: number,
	steer: number,
	fwd: number,
	handbrake: boolean
): number
	local speed = math.abs(fwd)
	local roll = if class == "tracked" then 1 else math.clamp(speed / h.rollFrom, 0, 1)
	local hold = (h.sideGrip[class] or h.sideGrip.wheeled) * (if handbrake then h.handbrakeTurn else 1)
	local rate = math.min(turn * (if handbrake then h.handbrakeTurn else 1), hold / math.max(speed, 1))
	return -steer * rate * roll * (if fwd < -1 and class ~= "tracked" then -1 else 1)
end

-- how much deeper than rest a corner wants to sit: the nose lifts under power and dives under braking, the body leans
-- out of a bend. at = corner {x, z} as -1..1 (x + = right, z + = rear); push / side = acceleration as a share of h.leanAt
function H.lean(h: any, class: string, atX: number, atZ: number, push: number, side: number): number
	local s = h.lean[class] or 0
	return s * (math.clamp(push, -1, 1) * atZ - math.clamp(side, -1, 1) * atX)
end

-- a bike balances: how far it leans into the bend (radians, + = right side down) for a sideways pull (studs/s2)
function H.bikeLean(h: any, yawRate: number, fwd: number): number
	return math.clamp(-yawRate * fwd / h.bike.pull, -1, 1) * math.rad(h.bike.max)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
H.wrap = wrap

-- how far the camera turns this frame to come back behind the vehicle. idle = seconds since the player last looked round
function H.follow(cam: any, yaw: number, hullYaw: number, idle: number, fwd: number, dt: number): number
	if idle < cam.followAfter or fwd < cam.followSpeed then
		return 0
	end
	local ramp = math.clamp((idle - cam.followAfter) / 0.6, 0, 1)
		* math.clamp(fwd / (cam.followSpeed * 3), 0.3, 1)
	return wrap(hullYaw - yaw) * (1 - math.exp(-cam.followRate * ramp * dt))
end

-- camera distance: pulled in at once by a wall, let out slowly
function H.boom(cur: number, want: number, blocked: number?, dt: number): number
	if blocked and blocked < cur then
		return blocked
	end
	local goal = if blocked then math.min(blocked, want) else want
	return cur + (goal - cur) * (1 - math.exp(-5 * dt))
end

-- helicopters: how fast it may sink `height` studs above the ground, so a landing is soft without a special key
function H.sink(h: any, vy: number, height: number): number
	return math.max(vy, -(h.touchdown + height * h.flare))
end

return H
