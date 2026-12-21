--!strict
-- Token bucket. Pure (takes `now` as a parameter) so it is unit-testable.
local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type Limiter = {
	allow: (self: Limiter, now: number) -> boolean,
}

function RateLimiter.new(perSecond: number, burst: number): Limiter
	return (
		setmetatable({ _rate = perSecond, _burst = burst, _tokens = burst, _last = nil }, RateLimiter) :: any
	) :: Limiter
end

function RateLimiter:allow(now: number): boolean
	local s = self :: any
	if s._last then
		s._tokens = math.min(s._burst, s._tokens + (now - s._last) * s._rate)
	end
	s._last = now
	if s._tokens >= 1 then
		s._tokens -= 1
		return true
	end
	return false
end

return RateLimiter
