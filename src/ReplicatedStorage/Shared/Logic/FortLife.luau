--!strict
-- Phase E18: pure rules for the Fort residents (unit-tested): which routine runs (day / night / siege) and the
-- animation poses. A pose is joint angles in degrees (positive X = limb swings forward), a root drop (studs the
-- body sinks, for sitting / kneeling) and a root pitch (lying down). FortLifeController applies them to the rig.
local L = {}

export type Pose = {
	drop: number,
	pitch: number,
	legL: number,
	legR: number,
	armL: number,
	armR: number,
	armLz: number,
	armRz: number,
	head: number,
}

local function pose(): Pose
	return { drop = 0, pitch = 0, legL = 0, legR = 0, armL = 0, armR = 0, armLz = 0, armRz = 0, head = 0 }
end

-- every act a routine may use; tests check routines only name these
L.ACTS = {
	idle = true,
	walk = true,
	run = true,
	guard = true,
	work = true,
	weld = true,
	stir = true,
	sit = true,
	talk = true,
	kneel = true,
	lie = true,
	carry = true,
	salute = true,
	wave = true,
	vanish = true,
}

function L.isDay(clock: number, day: { from: number, to: number }): boolean
	return clock >= day.from and clock < day.to
end

function L.mode(clock: number, siegeState: string?, day: { from: number, to: number }): string
	if siegeState == "warn" or siegeState == "wave" or siegeState == "breached" then
		return "siege"
	end
	return if L.isDay(clock, day) then "day" else "night"
end

-- the routine for a mode: a list of steps, or the string "wander"
function L.routine(resident: any, mode: string): any
	return resident[mode] or resident.day
end

-- t = seconds (animation clock), phase = walk cycle in radians, carry = holding a crate while moving
function L.pose(act: string, t: number, phase: number, carry: boolean?): Pose
	local p = pose()
	local breathe = math.sin(t * 1.7) * 2
	if act == "walk" or act == "run" then
		local amp = if act == "run" then 55 else 32
		local s = math.sin(phase)
		p.legL, p.legR = s * amp, -s * amp
		if carry then
			p.armL, p.armR = 75, 75
		else
			p.armL, p.armR = -s * amp * 0.75, s * amp * 0.75
		end
		p.head = if act == "run" then 8 else 0
	elseif act == "guard" then
		-- rifle held across the chest, muzzle down
		p.armR, p.armL = 55 + breathe, 70 + breathe
		p.armRz, p.armLz = 10, -25
	elseif act == "work" or act == "carry" then
		p.armL, p.armR = 70 + breathe * 2, 70 - breathe * 2
		p.head = 15
	elseif act == "weld" then
		p.drop = 1
		p.legL, p.legR = 90, 0
		p.armL, p.armR = 80 + math.sin(t * 9) * 3, 75 + math.sin(t * 11) * 4
		p.head = 20
	elseif act == "stir" then
		p.armR = 60 + math.sin(t * 2.4) * 15
		p.armRz = math.cos(t * 2.4) * 15
		p.armL = 40
		p.head = 25
	elseif act == "sit" then
		p.drop = 2
		p.legL, p.legR = 90, 90
		p.armL, p.armR = 20 + breathe, 20 - breathe
	elseif act == "talk" then
		p.armR = 35 + math.sin(t * 2.2) * 25
		p.armRz = 15 + math.sin(t * 1.3) * 10
		p.armL = 10
		p.head = math.sin(t * 0.9) * 6
	elseif act == "kneel" then
		p.drop = 1
		p.legL, p.legR = 90, 0
		p.armL, p.armR = 65 + breathe * 2, 55 + math.sin(t * 3) * 10
		p.head = 30
	elseif act == "lie" then
		p.pitch = 90
		p.armL, p.armR = 5, 5
		p.armLz, p.armRz = -8, 8
		p.head = breathe
	elseif act == "salute" then
		p.armR = 150
		p.armRz = -40
	elseif act == "wave" then
		p.armR = 165
		p.armRz = -20 + math.sin(t * 9) * 25
	else -- idle
		p.armL, p.armR = breathe, -breathe
		p.armLz, p.armRz = -4, 4
		p.head = math.sin(t * 0.5) * 5
	end
	return p
end

-- a seeded pick from a list (stable per resident + counter)
function L.pick<T>(list: { T }, seed: number, n: number): T
	local r = Random.new(seed * 7919 + n * 104729)
	return list[r:NextInteger(1, #list)]
end

return L
