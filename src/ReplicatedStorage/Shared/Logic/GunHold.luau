--!strict
-- H6: arms that reach for a gun. Two-bone reach and the joint values that put a limb there. Pure CFrame maths.
local H = {}

-- shoulder, wrist goal, the two lengths and the way the elbow points: where the elbow and the wrist really end up
function H.reach(
	from: Vector3,
	goal: Vector3,
	upper: number,
	lower: number,
	pole: Vector3,
	most: number
): (Vector3, Vector3)
	local to = goal - from
	local d = to.Magnitude
	local dir = if d > 1e-4 then to / d else Vector3.new(0, 0, -1)
	local dist = math.clamp(d, math.abs(upper - lower) + 0.02, (upper + lower) * most)
	local along = (upper * upper - lower * lower + dist * dist) / (2 * dist)
	local off = math.sqrt(math.max(0, upper * upper - along * along))
	local side = pole - dir * pole:Dot(dir)
	side = if side.Magnitude > 1e-3 then side.Unit else dir:Cross(Vector3.xAxis).Unit
	return from + dir * along + side * off, from + dir * dist
end

-- a turn whose down axis (-Y, the way an arm's parts are built) follows `down`, its front towards `front`
function H.limb(down: Vector3, front: Vector3): CFrame
	local up = -down.Unit
	local z = -(front - up * front:Dot(up))
	z = if z.Magnitude > 1e-3 then z.Unit else up:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix(Vector3.zero, up:Cross(z), up, z)
end

-- the joint value that puts a part at `want` (a0, a1 = the joint's places in its two parts)
function H.joint(parent: CFrame, a0: CFrame, a1: CFrame, want: CFrame): CFrame
	return (parent * a0):ToObjectSpace(want * a1)
end

-- where the gun sits in a hand whose arm is built along -Y: barrel along the arm, grip in the palm
function H.inHand(grip: Vector3, palm: number): CFrame
	return CFrame.new(0, -palm, 0) * CFrame.Angles(math.rad(-90), 0, 0) * CFrame.new(-grip)
end

return H
