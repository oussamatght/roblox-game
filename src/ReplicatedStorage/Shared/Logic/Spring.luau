--!strict
-- Critically-damped-ish spring for viewmodel sway/recoil. Works on numbers or Vector3.
local Spring = {}
Spring.__index = Spring

function Spring.new(stiffness: number, damping: number, initial: any)
	return setmetatable(
		{ k = stiffness, d = damping, p = initial, v = initial * 0, target = initial },
		Spring
	)
end

function Spring:impulse(v: any)
	self.v += v
end

function Spring:step(dt: number)
	dt = math.min(dt, 1 / 20)
	local force = (self.target - self.p) * self.k - self.v * self.d
	self.v += force * dt
	self.p += self.v * dt
	return self.p
end

return Spring
