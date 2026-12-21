--!strict
-- Phase E19: which upper-body pose a seated character takes (pure, unit-tested). Config/SeatPoses.
local S = {}

function S.pick(cfg: any, role: string?, class: string?): string?
	if not role then
		return nil
	end
	if role == "Driver" and class and cfg.pilotClasses[class] then
		return "pilot"
	end
	return cfg.byRole[role]
end

-- joint offset CFrame for a pose entry scaled by weight 0..1
function S.offset(angles: { number }, weight: number): CFrame
	return CFrame.Angles(
		math.rad(angles[1] * weight),
		math.rad(angles[2] * weight),
		math.rad(angles[3] * weight)
	)
end

return S
